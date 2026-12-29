param(
  [switch]$BuildBackend,
  [switch]$BuildFrontend,
  [switch]$OpenBrowser
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backend = Join-Path $root "agrisense-backend"
$frontend = Join-Path $root "agrisense_mobile_clean"
$logs = Join-Path $root "logs"
$frontendBuild = Join-Path $frontend "build\web\index.html"
$frontendBuildScript = Join-Path $frontend "tools\build-web.ps1"
$backendDist = Join-Path $backend "dist\main.js"
$frontendCertScript = Join-Path $frontend "tools\create-local-https-cert.ps1"
$frontendCaCert = Join-Path $frontend "tools\certs\agrisense-local-ca.cer"

New-Item -ItemType Directory -Force -Path $logs | Out-Null

function Stop-Port {
  param([int]$Port)

  $listeners = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
  foreach ($listener in $listeners) {
    try {
      Stop-Process -Id $listener.OwningProcess -Force -ErrorAction Stop
      Write-Host "Port $Port libere."
    } catch {
      Write-Host "Impossible d'arreter le processus sur le port ${Port}: $($_.Exception.Message)"
    }
  }
}

function Wait-Http {
  param(
    [string]$Url,
    [int]$Seconds = 60
  )

  for ($i = 0; $i -lt $Seconds; $i++) {
    try {
      $status = (Invoke-WebRequest -UseBasicParsing $Url -TimeoutSec 2).StatusCode
      if ($status -ge 200 -and $status -lt 500) {
        return $true
      }
    } catch {}
    Start-Sleep -Seconds 1
  }
  return $false
}

function Wait-Tcp {
  param(
    [string]$HostName,
    [int]$Port,
    [int]$Seconds = 30
  )

  for ($i = 0; $i -lt $Seconds; $i++) {
    $client = [System.Net.Sockets.TcpClient]::new()
    try {
      $task = $client.ConnectAsync($HostName, $Port)
      if ($task.Wait(1000) -and $client.Connected) {
        return $true
      }
    } catch {
    } finally {
      $client.Close()
    }
    Start-Sleep -Seconds 1
  }
  return $false
}

function Ensure-Postgres {
  $postgresPort = Get-NetTCPConnection -LocalPort 5432 -State Listen -ErrorAction SilentlyContinue
  if ($postgresPort) {
    Write-Host "PostgreSQL est deja lance."
    return
  }

  $service = Get-Service | Where-Object {
    $_.Name -like "postgres*" -or $_.DisplayName -like "*PostgreSQL*"
  } | Select-Object -First 1

  if (-not $service) {
    throw "Service PostgreSQL introuvable. Lancez PostgreSQL manuellement ou reinstallez PostgreSQL."
  }

  Write-Host "Demarrage PostgreSQL ($($service.Name))..."
  Start-Service -Name $service.Name
  Start-Sleep -Seconds 3

  $postgresPort = Get-NetTCPConnection -LocalPort 5432 -State Listen -ErrorAction SilentlyContinue
  if (-not $postgresPort) {
    throw "PostgreSQL n'a pas demarre sur le port 5432."
  }
}

function Get-BackendEnvValue {
  param([string]$Key)

  $envFile = Join-Path $backend ".env"
  if (-not (Test-Path $envFile)) {
    return $null
  }

  $line = Get-Content $envFile |
    Where-Object { $_ -match "^$([regex]::Escape($Key))=" } |
    Select-Object -First 1

  if (-not $line) {
    return $null
  }

  return $line.Substring($line.IndexOf("=") + 1).Trim()
}

Write-Host ""
Write-Host "=== Demarrage AgriPilot ==="

$databaseUrl = Get-BackendEnvValue "DATABASE_URL"
if ($databaseUrl) {
  Write-Host "Base de donnees cloud detectee via DATABASE_URL. PostgreSQL local n'est pas demarre."
} else {
  Ensure-Postgres
}

Write-Host "Arret des anciens serveurs AgriPilot..."
Stop-Port 3002
Stop-Port 5556

if ($BuildBackend -or -not (Test-Path $backendDist)) {
  Write-Host "Compilation backend NestJS..."
  Push-Location $backend
  try {
    & npm.cmd run build
    if ($LASTEXITCODE -ne 0) {
      throw "Compilation backend echouee."
    }
  } finally {
    Pop-Location
  }
}

if (-not (Test-Path $frontendCertScript)) {
  throw "Script de certificat HTTPS introuvable: $frontendCertScript"
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $frontendCertScript
if ($LASTEXITCODE -ne 0) {
  throw "Generation du certificat HTTPS echouee."
}

Write-Host "Demarrage backend: http://localhost:3002/api-docs"
$backendOut = Join-Path $logs "backend.out.log"
$backendErr = Join-Path $logs "backend.err.log"
Start-Process `
  -FilePath "npm.cmd" `
  -ArgumentList "run", "start:prod" `
  -WorkingDirectory $backend `
  -RedirectStandardOutput $backendOut `
  -RedirectStandardError $backendErr `
  -WindowStyle Hidden

if (-not (Wait-Http "http://localhost:3002/api-docs" 90)) {
  Write-Host "Le backend n'a pas repondu."
  Write-Host "Logs: $backendOut"
  Write-Host "Logs: $backendErr"
  exit 1
}

if ($BuildFrontend -or -not (Test-Path $frontendBuild)) {
  Write-Host "Compilation frontend Flutter Web..."
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $frontendBuildScript
  if ($LASTEXITCODE -ne 0) {
    throw "Compilation frontend echouee."
  }
}

Write-Host "Demarrage frontend: https://0.0.0.0:5556"
$frontendOut = Join-Path $logs "frontend.out.log"
$frontendErr = Join-Path $logs "frontend.err.log"
Start-Process `
  -FilePath "cmd.exe" `
  -ArgumentList "/c", "set AGRISENSE_HTTPS=1&& set AGRISENSE_HTTPS_PASSPHRASE=agrisense-dev&& node.exe tools\serve-web.mjs" `
  -WorkingDirectory $frontend `
  -RedirectStandardOutput $frontendOut `
  -RedirectStandardError $frontendErr `
  -WindowStyle Hidden

if (-not (Wait-Tcp "127.0.0.1" 5556 30)) {
  Write-Host "Le frontend n'a pas repondu."
  Write-Host "Logs: $frontendOut"
  Write-Host "Logs: $frontendErr"
  exit 1
}

if ($OpenBrowser) {
  Start-Process "https://localhost:5556"
}

Write-Host ""
Write-Host "AgriPilot est lance."
Write-Host "Application locale:    https://localhost:5556"
Write-Host "Application telephone: https://$($env:COMPUTERNAME):5556"
Write-Host "Certificat telephone:  $frontendCaCert"
Write-Host "Telechargement cert.:  https://$($env:COMPUTERNAME):5556/agrisense-local-ca.cer"
$networkIps = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
  Where-Object {
    $_.IPAddress -notlike "127.*" -and
    $_.IPAddress -notlike "169.254*" -and
    $_.InterfaceAlias -notlike "*vEthernet*"
  } |
  Select-Object -ExpandProperty IPAddress
foreach ($ip in $networkIps) {
  Write-Host "Application IP:        https://${ip}:5556"
}
Write-Host "Swagger API:  http://localhost:3002/api-docs"
Write-Host ""
Write-Host "Astuce: utilisez -BuildFrontend apres une modification du frontend."
