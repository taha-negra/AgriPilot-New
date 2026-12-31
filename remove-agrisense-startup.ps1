$ErrorActionPreference = "Stop"

$startupFolder = [Environment]::GetFolderPath("Startup")
$shortcutPath = Join-Path $startupFolder "FilahaPilot.lnk"
$oldShortcutPath = Join-Path $startupFolder "AgriSense.lnk"
$removed = $false

if (Test-Path $shortcutPath) {
  Remove-Item -LiteralPath $shortcutPath -Force
  Write-Host "Demarrage automatique desactive:"
  Write-Host $shortcutPath
  $removed = $true
}

if (Test-Path $oldShortcutPath) {
  Remove-Item -LiteralPath $oldShortcutPath -Force
  Write-Host "Ancien raccourci supprime:"
  Write-Host $oldShortcutPath
  $removed = $true
}

if (-not $removed) {
  Write-Host "Aucun raccourci FilahaPilot trouve dans le dossier de demarrage."
} else {
  Write-Host "Suppression terminee."
}
