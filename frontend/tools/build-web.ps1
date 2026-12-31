# Recompile l'interface web, puis met a jour build\web.
# La compilation se fait dans une copie hors du projet : OneDrive peut bloquer un
# dossier que Flutter doit recreer (windows\flutter\ephemeral\.plugin_symlinks).

$ErrorActionPreference = "Stop"

$frontend = Split-Path -Parent $PSScriptRoot
$work = Join-Path $env:TEMP "filahapilot-build-web"

function Find-Tool {
  param(
    [string]$Name,
    [string]$DefaultPath
  )

  $command = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue |
    Select-Object -First 1
  if ($command) {
    return $command.Source
  }
  if (Test-Path $DefaultPath) {
    return $DefaultPath
  }
  throw "$Name introuvable. Ajoutez-le au PATH ou installez-le ici : $DefaultPath"
}

function Copy-Folder {
  param(
    [string]$Source,
    [string]$Destination,
    [switch]$Mirror
  )

  $mode = if ($Mirror) { "/MIR" } else { "/E" }
  & robocopy.exe $Source $Destination $mode /COPY:DT /DCOPY:T /R:2 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
  # Robocopy signale un echec a partir de 8 ; en dessous, la copie a reussi.
  if ($LASTEXITCODE -ge 8) {
    throw "Copie echouee : $Source vers $Destination (code $LASTEXITCODE)."
  }
}

$git = Find-Tool "git.exe" (Join-Path $env:USERPROFILE "Git\cmd\git.exe")
$flutter = Find-Tool "flutter.bat" (Join-Path $env:USERPROFILE "flutter\bin\flutter.bat")
# Flutter cherche Git dans le PATH.
$env:PATH = "$(Split-Path -Parent $git);$env:PATH"

New-Item -ItemType Directory -Force -Path $work | Out-Null
foreach ($folder in "lib", "web", "assets") {
  Copy-Folder (Join-Path $frontend $folder) (Join-Path $work $folder) -Mirror
}
foreach ($file in "pubspec.yaml", "pubspec.lock", "analysis_options.yaml", ".metadata") {
  Copy-Item (Join-Path $frontend $file) $work -Force
}

Push-Location $work
try {
  # --no-web-resources-cdn : le moteur d'affichage est servi avec l'app, pas par Google.
  # --no-wasm-dry-run : pas d'essai de compilation WebAssembly, inutile ici et long.
  & $flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
  if ($LASTEXITCODE -ne 0) {
    throw "Compilation frontend echouee."
  }
} finally {
  Pop-Location
}

# Flutter met ce fichier a jour quand une dependance change dans pubspec.yaml.
$newLock = Join-Path $work "pubspec.lock"
$projectLock = Join-Path $frontend "pubspec.lock"
if ((Get-FileHash $newLock).Hash -ne (Get-FileHash $projectLock).Hash) {
  Copy-Item $newLock $projectLock -Force
  Write-Host "pubspec.lock mis a jour."
}

Copy-Folder (Join-Path $work "build\web") (Join-Path $frontend "build\web")
Write-Host "Interface compilee : $(Join-Path $frontend 'build\web')"
exit 0
