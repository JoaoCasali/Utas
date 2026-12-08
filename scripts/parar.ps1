# Fecha o Utas aberto pelo iniciar.ps1: a janela do flutter run, o dart e o utas.exe de debug.
# Nao toca no utas.exe de Release (o que o usuario usa no dia a dia).
# Compativel com Windows PowerShell 5.1. Pode ser chamado de qualquer pasta.
$ErrorActionPreference = 'Stop'

$raiz = Split-Path -Parent $PSScriptRoot
$debugExe = Join-Path $raiz 'build\windows\x64\runner\Debug\utas.exe'

function Encontrar {
    $janelas = @(Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine -like '*utas-dev*' })
    $apps = @(Get-CimInstance Win32_Process -Filter "Name = 'utas.exe'" |
        Where-Object { $_.ExecutablePath -and ($_.ExecutablePath -ieq $debugExe) })
    return , ($janelas + $apps)
}

$alvos = Encontrar
if ($alvos.Count -eq 0) {
    Write-Host 'Nada a derrubar: o Utas de debug nao esta rodando.'
    exit 0
}

# A janela primeiro, com a arvore inteira (cmd -> flutter.bat -> dart -> utas.exe).
# O taskkill pode sair com codigo != 0 se um filho ja tiver terminado; a conferencia abaixo e que vale.
foreach ($p in $alvos) {
    & cmd /c "taskkill /PID $($p.ProcessId) /T /F >nul 2>nul"
}

Start-Sleep -Seconds 1
$sobrou = Encontrar
if ($sobrou.Count -gt 0) {
    Write-Host "ERRO: processos ainda no ar: $(($sobrou | ForEach-Object { "$($_.Name) ($($_.ProcessId))" }) -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host "Utas de debug encerrado ($($alvos.Count) processo(s) raiz)."
exit 0
