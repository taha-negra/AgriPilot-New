$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$startupFolder = [Environment]::GetFolderPath("Startup")
$shortcutPath = Join-Path $startupFolder "FilahaPilot.lnk"
$oldShortcutPath = Join-Path $startupFolder "AgriSense.lnk"
$script = Join-Path $root "start-agrisense.ps1"
$target = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"

if (-not (Test-Path $script)) {
  throw "Fichier introuvable: $script"
}

if (Test-Path $oldShortcutPath) {
  Remove-Item -LiteralPath $oldShortcutPath -Force
}

$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = $target
$shortcut.Arguments = "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`" -OpenBrowser"
$shortcut.WorkingDirectory = $root
$shortcut.Description = "Demarrer FilahaPilot automatiquement"
$shortcut.Save()

Write-Host "Demarrage automatique active:"
Write-Host $shortcutPath
