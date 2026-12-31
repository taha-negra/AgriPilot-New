param(
  [string]$OutputPath,
  [string]$DbName = "AgriSense",
  [string]$DbHost = "localhost",
  [int]$DbPort = 5432,
  [string]$DbUser = "postgres"
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$exportsDir = Join-Path $root "exports-superviseur"
New-Item -ItemType Directory -Force -Path $exportsDir | Out-Null

if (-not $OutputPath) {
  $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
  $OutputPath = Join-Path $exportsDir "filahapilot-local-db-$stamp.dump"
}

$pgDump = Get-Command pg_dump.exe -ErrorAction SilentlyContinue
if (-not $pgDump) {
  throw "pg_dump.exe introuvable. Ajoutez PostgreSQL\\bin au PATH ou lancez ce script depuis un terminal PostgreSQL."
}

Write-Host "Export de la base locale '$DbName' vers:"
Write-Host $OutputPath

& $pgDump.Source `
  --host $DbHost `
  --port $DbPort `
  --username $DbUser `
  --dbname $DbName `
  --format custom `
  --no-owner `
  --no-privileges `
  --file $OutputPath

if ($LASTEXITCODE -ne 0) {
  throw "Export PostgreSQL echoue."
}

Write-Host "Export termine."
Write-Host $OutputPath
