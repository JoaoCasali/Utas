# Sobe o Utas em modo debug (flutter run -d windows) numa janela do PowerShell propria.
# Uso: iniciar.ps1 [caminho\apresentacao.json ...]   (padrao: examples\demo.json)
# Compativel com Windows PowerShell 5.1. Pode ser chamado de qualquer pasta.
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Json)
$ErrorActionPreference = 'Stop'

$raiz = Split-Path -Parent $PSScriptRoot

function Falha($mensagem) {
    Write-Host "ERRO: $mensagem" -ForegroundColor Red
    exit 1
}

# 1. Flutter
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Falha 'flutter nao encontrado no PATH.'
}

# 2. Ja esta no ar?
$janela = Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" |
    Where-Object { $_.CommandLine -and $_.CommandLine -like '*utas-dev*' }
if ($janela) {
    Write-Host "O Utas ja esta rodando (janela PID $($janela.ProcessId -join ', ')). Rode parar.ps1 antes para reiniciar." -ForegroundColor Yellow
    exit 2
}

# 3. JSONs: resolvidos a partir da pasta de quem chamou, antes de trocar de pasta.
if (-not $Json -or $Json.Count -eq 0) { $Json = @(Join-Path $raiz 'examples\demo.json') }
$flutterArgs = @()
foreach ($j in $Json) {
    if (-not (Test-Path -LiteralPath $j)) { Falha "JSON nao encontrado: $j" }
    $abs = (Resolve-Path -LiteralPath $j).Path
    $flutterArgs += "-a '$abs'"
}

# 4. Janela. O comentario <# utas-dev #> marca a janela para o parar.ps1 encontra-la.
$cmd = "<# utas-dev #> `$host.UI.RawUI.WindowTitle = 'Utas (flutter run)'; Set-Location -LiteralPath '$raiz'; flutter run -d windows $($flutterArgs -join ' ')"
Start-Process powershell -ArgumentList '-NoExit', '-Command', $cmd
Write-Host "Utas abrindo em modo debug com: $($Json -join ', ')"
Write-Host 'A primeira compilacao leva cerca de 1 minuto. Na janela do flutter: r = hot reload, R = hot restart, q = encerrar.'
