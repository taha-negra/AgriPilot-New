<#
.SYNOPSIS
    Applique toutes les migrations SQL d'AgriSense dans l'ordre chronologique.

.DESCRIPTION
    Parcourt le dossier `migrations/` du backend, trie les fichiers par nom (les
    noms commencent tous par une date AAAA-MM-JJ, donc le tri alphabetique est
    l'ordre chronologique), et execute chaque fichier via psql.

    Chaque migration est ecrite avec `CREATE ... IF NOT EXISTS` ou
    `ALTER TABLE ... ADD COLUMN IF NOT EXISTS` pour etre idempotente, donc le
    script peut etre relance sans risque.

.PARAMETER Database
    Nom de la base de donnees PostgreSQL. Defaut: AgriSense.

.PARAMETER Username
    Utilisateur PostgreSQL. Defaut: postgres.

.PARAMETER Password
    Mot de passe PostgreSQL. Si omis, utilise la variable d'env $env:PGPASSWORD.

.PARAMETER Host
    Hote PostgreSQL. Defaut: localhost.

.PARAMETER Port
    Port PostgreSQL. Defaut: 5432.

.PARAMETER PsqlPath
    Chemin vers psql.exe si non present dans le PATH.
    Defaut: 'C:\Program Files\PostgreSQL\18\bin\psql.exe'.

.EXAMPLE
    .\scripts\apply-migrations.ps1
    Applique toutes les migrations avec les valeurs par defaut.

.EXAMPLE
    .\scripts\apply-migrations.ps1 -Password "monMotDePasse"
    Applique avec un mot de passe explicite.
#>
param(
  [string]$Database = 'AgriSense',
  [string]$Username = 'postgres',
  [string]$Password = $env:PGPASSWORD,
  [string]$PgHost = 'localhost',
  [int]$Port = 5432,
  [string]$PsqlPath = 'C:\Program Files\PostgreSQL\18\bin\psql.exe'
)

# Sur PowerShell 5.1, le moindre message sur stderr d'un exe natif est
# interprete comme une erreur. psql ecrit ses NOTICES (info non-fatales) sur
# stderr, ce qui bloquerait le script meme quand la migration reussit. On
# bascule ErrorActionPreference a Continue et on s'appuie uniquement sur
# $LASTEXITCODE pour decider du succes.
$ErrorActionPreference = 'Continue'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$backendDir = Split-Path -Parent $scriptDir
$migrationsDir = Join-Path $backendDir 'migrations'

if (-not (Test-Path $migrationsDir)) {
  Write-Host "Dossier de migrations introuvable: $migrationsDir" -ForegroundColor Red
  exit 1
}

if (-not (Test-Path $PsqlPath)) {
  Write-Host "psql.exe introuvable a $PsqlPath" -ForegroundColor Red
  Write-Host "Reinstaller PostgreSQL ou fournir -PsqlPath" -ForegroundColor Yellow
  exit 1
}

if (-not $Password) {
  Write-Host "Aucun mot de passe fourni. Definir `$env:PGPASSWORD ou utiliser -Password" -ForegroundColor Red
  exit 1
}

$env:PGPASSWORD = $Password

$migrations = Get-ChildItem -Path $migrationsDir -Filter '*.sql' | Sort-Object Name

if ($migrations.Count -eq 0) {
  Write-Host "Aucune migration trouvee dans $migrationsDir" -ForegroundColor Yellow
  exit 0
}

Write-Host ''
Write-Host "=== AgriSense - Application des migrations ===" -ForegroundColor Cyan
Write-Host "Cible: $Username@${PgHost}:$Port/$Database"
Write-Host "Nombre de migrations: $($migrations.Count)"
Write-Host ''

$applied = 0
$failed = 0

foreach ($migration in $migrations) {
  Write-Host "-> $($migration.Name) ... " -ForegroundColor White -NoNewline

  # Capture stdout et stderr combines pour les afficher en cas d'echec uniquement.
  $output = & $PsqlPath `
    -h $PgHost -p $Port -U $Username -d $Database `
    -v ON_ERROR_STOP=1 `
    --quiet `
    -f $migration.FullName 2>&1 | Out-String

  if ($LASTEXITCODE -eq 0) {
    Write-Host "OK" -ForegroundColor Green
    $applied++
  }
  else {
    Write-Host "ECHEC (exit $LASTEXITCODE)" -ForegroundColor Red
    if ($output) { Write-Host $output -ForegroundColor DarkRed }
    $failed++
    Write-Host "Arret du script. Corriger la migration $($migration.Name) puis relancer." -ForegroundColor Yellow
    exit 1
  }
}

Write-Host ''
Write-Host "=== Termine: $applied appliquees, $failed echouees ===" -ForegroundColor Cyan
