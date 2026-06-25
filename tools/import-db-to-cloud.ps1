param(
  [Parameter(Mandatory = $true)]
  [string]$DumpPath,

  [Parameter(Mandatory = $true)]
  [string]$DatabaseUrl,

  [switch]$Clean
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $DumpPath)) {
  throw "Dump introuvable: $DumpPath"
}

$pgRestore = Get-Command pg_restore.exe -ErrorAction SilentlyContinue
if (-not $pgRestore) {
  throw "pg_restore.exe introuvable. Ajoutez PostgreSQL\\bin au PATH ou lancez ce script depuis un terminal PostgreSQL."
}

Write-Host "Import du dump vers la base cloud."
Write-Host "Dump: $DumpPath"

$args = @(
  "--dbname", $DatabaseUrl,
  "--no-owner",
  "--no-privileges",
  "--verbose"
)

if ($Clean) {
  $args += "--clean"
  $args += "--if-exists"
}

$args += $DumpPath

& $pgRestore.Source @args

if ($LASTEXITCODE -ne 0) {
  throw "Import PostgreSQL echoue."
}

Write-Host "Import termine."
