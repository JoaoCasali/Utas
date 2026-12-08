# Prepara a branch de uma spec: cria a partir da base atualizada ou retoma a que
# ja existe. Usado pela skill branch do /implementar.
# Compativel com Windows PowerShell 5.1. Pode ser chamado de qualquer pasta.
#
# A branch vem da secao "## Branch" do plan.md da spec:
#
#   ## Branch
#
#   - Nome: `feat/painel-pr-merge-check`
#   - Base: `main`
#
# Sem a secao, a branch e feat/<pasta>; sem a linha Base, a base e a main.
# Se o plan.md nao estiver no disco (retomada a partir de outra branch), ele e
# procurado nas branches locais e no origin.
#
# Uso: scripts\preparar-branch.ps1 <pasta-da-spec>
# Saida: linhas BRANCH:, BASE:, ORIGEM:, RESULTADO:, AVISO:, ATUAL:, PENDENTE: e ERRO:.
# Codigos: 0 = pronto, 1 = erro, 2 = mudancas pendentes fora da spec (nada foi feito).
param([string]$Pasta)

$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

function Falha($mensagem) {
    Write-Host "ERRO: $mensagem" -ForegroundColor Red
    if ($script:copia -and (Test-Path $script:copia)) {
        Write-Host "AVISO: a copia da pasta da spec ficou em $($script:copia)." -ForegroundColor Yellow
        if ($script:guardou) { Write-Host "AVISO: as mudancas da pasta da spec estao no git stash (preparar-branch-$Pasta)." -ForegroundColor Yellow }
    }
    exit 1
}

# Roda o git via cmd para o stderr dele nao virar erro fatal no PowerShell 5.1.
function Git-Roda {
    $linha = 'git ' + ($args -join ' ') + ' 2>&1'
    $saida = & cmd /c $linha
    if ($LASTEXITCODE -ne 0) { Falha ("git " + ($args -join ' ') + " falhou:`n" + ($saida -join "`n")) }
    return $saida
}

function Git-Existe($ref) {
    & cmd /c "git show-ref --verify --quiet $ref"
    return ($LASTEXITCODE -eq 0)
}

# Le a secao "## Branch" de um plan.md. Devolve @{ Nome; Base } (vazios se nao houver).
function Le-SecaoBranch([string[]]$linhas) {
    $nome = ''; $base = ''; $dentro = $false
    foreach ($l in $linhas) {
        if ($l -match '^##\s+') { $dentro = ($l -match '^##\s+Branch\s*$'); continue }
        if (-not $dentro) { continue }
        if ($l -match '^\s*[-*]\s*Nome:\s*`?([^`\s]+)`?') { $nome = $Matches[1] }
        elseif ($l -match '^\s*[-*]\s*Base:\s*`?([^`\s]+)`?') { $base = $Matches[1] }
    }
    return @{ Nome = $nome; Base = $base }
}

function Ref-Valida($nome) {
    & cmd /c "git check-ref-format --branch $nome >nul 2>nul"
    return ($LASTEXITCODE -eq 0)
}

if (-not $Pasta) { Falha 'informe a pasta da spec. Ex.: scripts\preparar-branch.ps1 painel-pr-merge-check' }
if ($Pasta -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$') { Falha "nome de pasta invalido: '$Pasta' (use kebab-case, sem acentos)." }

$padrao = "feat/$Pasta"
$caminhoPlano = "specs/$Pasta/plan.md"

# 1. Onde esta o plan.md e qual branch ele declara.
$secao = $null
$origem = ''
$arquivoPlano = Join-Path $raiz "specs\$Pasta\plan.md"
if (Test-Path $arquivoPlano) {
    $secao = Le-SecaoBranch (Get-Content -Encoding UTF8 $arquivoPlano)
    $origem = 'disco'
} else {
    # Procura o plan.md nas branches: primeiro a padrao, depois todas as outras.
    $refs = @("refs/heads/$padrao", "refs/remotes/origin/$padrao") +
        @(& cmd /c 'git for-each-ref --format=%(refname) refs/heads refs/remotes/origin 2>nul')
    $achados = @{}
    foreach ($ref in ($refs | Select-Object -Unique)) {
        if (-not $ref -or $ref -like '*/HEAD') { continue }
        $conteudo = & cmd /c "git show ${ref}:$caminhoPlano 2>nul"
        if ($LASTEXITCODE -ne 0) { continue }
        $s = Le-SecaoBranch $conteudo
        $declarada = if ($s.Nome) { $s.Nome } else { $padrao }
        if (-not $achados.ContainsKey($declarada)) { $achados[$declarada] = @{ Secao = $s; Ref = $ref } }
    }
    if ($achados.Count -eq 0) { Falha "$caminhoPlano nao encontrado no disco nem em nenhuma branch." }
    if ($achados.Count -gt 1) {
        Falha ("o $caminhoPlano declara branches diferentes conforme a branch lida: " + (($achados.Keys | Sort-Object) -join ', ') + '. Faca checkout da certa e rode de novo.')
    }
    $unico = @($achados.Values)[0]
    $secao = $unico.Secao
    $origem = $unico.Ref -replace '^refs/(heads|remotes)/', ''
}

$branch = if ($secao.Nome) { $secao.Nome } else { $padrao }
$base = if ($secao.Base) { $secao.Base } else { 'main' }
if (-not (Ref-Valida $branch)) { Falha "nome de branch invalido na secao Branch do plano: '$branch'." }
if (-not (Ref-Valida $base)) { Falha "nome de base invalido na secao Branch do plano: '$base'." }
if ($branch -eq 'main' -or $branch -eq $base) { Falha "a branch da spec nao pode ser a '$branch' (a base e '$base'). Ajuste a secao Branch do plano." }

Write-Host "BRANCH: $branch"
Write-Host "BASE: $base"
Write-Host ("ORIGEM: " + $(if ($secao.Nome) { "secao Branch do plano ($origem)" } else { "padrao feat/<pasta> (plano sem secao Branch)" }))

# 2. Estado do repositorio antes de trocar de branch.
$gitDir = (Git-Roda rev-parse --git-dir) -join ''
foreach ($marca in 'MERGE_HEAD', 'rebase-merge', 'rebase-apply', 'CHERRY_PICK_HEAD', 'REVERT_HEAD') {
    if (Test-Path (Join-Path $gitDir $marca)) { Falha "ha um merge, rebase, cherry-pick ou revert em andamento ($marca). Termine ou aborte antes." }
}

$atual = (Git-Roda rev-parse --abbrev-ref HEAD) -join ''

# Mudancas fora da pasta da spec impedem trocar de branch com seguranca.
# As da pasta da spec vem junto para a branch e sao commitadas na ultima etapa.
# O stderr fica de fora: avisos de fim de linha (LF/CRLF) nao sao mudancas.
$status = & cmd /c 'git status --porcelain -uall 2>nul'
if ($LASTEXITCODE -ne 0) { Falha 'git status falhou.' }
$pendentes = @($status | Where-Object {
    if (-not $_) { return $false }
    $caminho = $_.Substring(3)
    if ($caminho -match ' -> ') { $caminho = ($caminho -split ' -> ')[-1] }
    $caminho.Trim('"') -notlike "specs/$Pasta/*"
})
if ($pendentes.Count -gt 0) {
    Write-Host "ATUAL: $atual"
    foreach ($p in $pendentes) { Write-Host "PENDENTE: $p" }
    Write-Host "Ha mudancas pendentes fora da pasta da spec. Nada foi feito." -ForegroundColor Yellow
    exit 2
}

# 3. Atualiza as referencias remotas.
Git-Roda fetch origin --prune | Out-Null

# 4. A pasta da spec precisa chegar na branch de destino. Se o destino nao tem o
# plan.md (branch de outra spec, ou base sem a spec), a pasta e copiada do disco
# e restaurada depois da troca. Se o destino tem outra versao da pasta e ha
# mudancas nela no disco, uma sobrescreveria a outra: para.
function Arvore($ref) {
    $h = & cmd /c "git rev-parse --verify --quiet ${ref}:specs/$Pasta 2>nul"
    if ($LASTEXITCODE -ne 0) { return '' }
    return ($h -join '')
}
if (Git-Existe "refs/heads/$branch") { $destino = $branch }
elseif (Git-Existe "refs/remotes/origin/$branch") { $destino = "origin/$branch" }
elseif (Git-Existe "refs/remotes/origin/$base") { $destino = "origin/$base" }
else { $destino = $base }

$pastaSpec = Join-Path $raiz "specs\$Pasta"
$pendentesSpec = @(& cmd /c "git status --porcelain -uall -- specs/$Pasta 2>nul" | Where-Object { $_ })
$levar = $false
if ((Arvore 'HEAD') -ne (Arvore $destino)) {
    & cmd /c "git cat-file -e ${destino}:specs/$Pasta/plan.md 2>nul"
    $destinoTemPlano = ($LASTEXITCODE -eq 0)
    if (-not $destinoTemPlano) { $levar = (Test-Path $pastaSpec) }
    elseif ($pendentesSpec.Count -gt 0) {
        Falha "a $destino tem outra versao de specs/$Pasta e ha mudancas nela no disco. Commite ou descarte as mudancas da pasta da spec antes."
    }
}
$copia = ''
$guardou = $false
if ($levar) {
    $copia = Join-Path $env:TEMP ("preparar-branch-$Pasta-" + [DateTime]::Now.Ticks)
    Copy-Item -Recurse $pastaSpec $copia
    if ($pendentesSpec.Count -gt 0) {
        Git-Roda stash push -q -u -m "preparar-branch-$Pasta" -- "specs/$Pasta" | Out-Null
        $guardou = $true
    }
}

# 5. Cria ou retoma a branch.
if (Git-Existe "refs/heads/$branch") {
    if ($atual -ne $branch) { Git-Roda checkout -q $branch | Out-Null }
    Write-Host "RESULTADO: retomada da branch $branch"
} elseif (Git-Existe "refs/remotes/origin/$branch") {
    Git-Roda checkout -q -b $branch --track "origin/$branch" | Out-Null
    Write-Host "RESULTADO: branch $branch baixada do origin"
} else {
    $baseLocal = Git-Existe "refs/heads/$base"
    $baseRemota = Git-Existe "refs/remotes/origin/$base"
    if (-not $baseLocal -and -not $baseRemota) { Falha "a base '$base' nao existe nem local nem no origin." }
    if ($atual -ne $base) { Git-Roda checkout -q $base | Out-Null }
    if ($baseRemota) { Git-Roda pull -q --ff-only origin $base | Out-Null }
    Git-Roda checkout -q -b $branch | Out-Null
    Write-Host "RESULTADO: branch $branch criada a partir da $base atualizada"
}

if ($levar) {
    New-Item -ItemType Directory -Force $pastaSpec | Out-Null
    Copy-Item -Recurse -Force (Join-Path $copia '*') $pastaSpec
    Remove-Item -Recurse -Force $copia
    if ($guardou) { Git-Roda stash drop -q | Out-Null }
    Write-Host "AVISO: a $destino nao tinha specs/$Pasta; a pasta veio junto do disco e sera commitada na ultima etapa." -ForegroundColor Yellow
}

# 6. Situacao da branch em relacao a base e ao proprio origin.
$refBase = if (Git-Existe "refs/remotes/origin/$base") { "origin/$base" } else { $base }
$aFrente = (Git-Roda rev-list --count "$refBase..$branch") -join ''
$atras = (Git-Roda rev-list --count "$branch..$refBase") -join ''
Write-Host "Commits da branch em relacao a ${refBase}: $aFrente"
if ([int]$atras -gt 0) {
    Write-Host "AVISO: a $refBase tem $atras commit(s) que a branch nao tem." -ForegroundColor Yellow
}
if (Git-Existe "refs/remotes/origin/$branch") {
    $atrasOrigin = (Git-Roda rev-list --count "$branch..origin/$branch") -join ''
    if ([int]$atrasOrigin -gt 0) {
        Write-Host "AVISO: o origin/$branch tem $atrasOrigin commit(s) que a branch local nao tem." -ForegroundColor Yellow
    }
}
exit 0
