# Registra o endereco utas: para o usuario atual (HKCU, sem administrador), para que
# "utas:<caminho em percent-encoding>" abra o painel no Utas (por exemplo, ao clicar
# na notificacao da skill pr-merge-check). Pode ser rodado varias vezes: sobrescreve.
# Compativel com Windows PowerShell 5.1. Pode ser chamado de qualquer pasta.
param(
    [string]$ExePath
)
$ErrorActionPreference = 'Stop'

if (-not $ExePath) {
    $raiz = Split-Path -Parent $PSScriptRoot
    $ExePath = Join-Path $raiz 'build\windows\x64\runner\Release\utas.exe'
}

if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
    Write-Error "utas.exe nao encontrado em: $ExePath. Rode 'flutter build windows --release' ou passe -ExePath com o caminho do executavel."
    exit 1
}
$exe = (Resolve-Path -LiteralPath $ExePath).ProviderPath

$chave = 'HKCU:\Software\Classes\utas'
$comando = "$chave\shell\open\command"

# New-Item -Force nao apaga o que ja existe na chave; so garante que ela exista.
New-Item -Path $chave -Force | Out-Null
Set-ItemProperty -LiteralPath $chave -Name '(default)' -Value 'URL:Utas'
Set-ItemProperty -LiteralPath $chave -Name 'URL Protocol' -Value ''

New-Item -Path $comando -Force | Out-Null
Set-ItemProperty -LiteralPath $comando -Name '(default)' -Value "`"$exe`" `"%1`""

Write-Host "Endereco utas: registrado para o usuario atual."
Write-Host "Executavel: $exe"
