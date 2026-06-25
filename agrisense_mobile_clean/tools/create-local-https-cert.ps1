param(
  [switch]$Force,
  [string]$Password = "agrisense-dev"
)

$ErrorActionPreference = "Stop"

$toolsDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$certDir = Join-Path $toolsDir "certs"
$serverPfx = Join-Path $certDir "agrisense-server.pfx"
$serverCer = Join-Path $certDir "agrisense-server.cer"
$caCer = Join-Path $certDir "agrisense-local-ca.cer"

New-Item -ItemType Directory -Force -Path $certDir | Out-Null

$computerName = $env:COMPUTERNAME
$dnsNames = @(
  $computerName,
  "$computerName.local",
  "localhost"
)
$ipAddresses = @("127.0.0.1")
$networkIps = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
  Where-Object {
    $_.IPAddress -notlike "127.*" -and
    $_.IPAddress -notlike "169.254*" -and
    $_.InterfaceAlias -notlike "*vEthernet*"
  } |
  Select-Object -ExpandProperty IPAddress
$ipAddresses += $networkIps
$ipAddresses = $ipAddresses | Sort-Object -Unique

function Test-ServerCertMatchesNetwork {
  if (-not (Test-Path $serverPfx) -or -not (Test-Path $serverCer) -or -not (Test-Path $caCer)) {
    return $false
  }

  $dump = certutil -dump $serverCer 2>$null
  if (-not $dump) {
    return $false
  }

  foreach ($name in $dnsNames) {
    if (-not ($dump -match [regex]::Escape("DNS Name=$name"))) {
      return $false
    }
  }
  foreach ($ip in $ipAddresses) {
    $ipPatternA = [regex]::Escape("IPAddress=$ip")
    $ipPatternB = [regex]::Escape("IP Address=$ip")
    if (-not (($dump -match $ipPatternA) -or ($dump -match $ipPatternB))) {
      return $false
    }
  }
  return $true
}

function Get-ExistingLocalCa {
  if (Test-Path $caCer) {
    try {
      $publicCa = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($caCer)
      $match = Get-ChildItem Cert:\CurrentUser\My |
        Where-Object { $_.Thumbprint -eq $publicCa.Thumbprint -and $_.HasPrivateKey } |
        Select-Object -First 1
      if ($match) {
        return $match
      }
    } catch {}
  }

  return Get-ChildItem Cert:\CurrentUser\My |
    Where-Object {
      ($_.Subject -eq "CN=AgriPilot Local Dev CA" -or $_.Subject -eq "CN=AgriSense Local Dev CA") -and
      $_.HasPrivateKey
    } |
    Sort-Object NotAfter -Descending |
    Select-Object -First 1
}

function Ensure-LocalCaTrusted {
  if (-not (Test-Path $caCer)) {
    return
  }

  $publicCa = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($caCer)
  $trusted = Get-ChildItem Cert:\CurrentUser\Root |
    Where-Object { $_.Thumbprint -eq $publicCa.Thumbprint } |
    Select-Object -First 1

  if ($trusted) {
    Write-Host "Autorite locale AgriPilot deja approuvee par Windows."
    return
  }

  $store = [System.Security.Cryptography.X509Certificates.X509Store]::new(
    [System.Security.Cryptography.X509Certificates.StoreName]::Root,
    [System.Security.Cryptography.X509Certificates.StoreLocation]::CurrentUser
  )
  try {
    $store.Open([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
    $store.Add($publicCa)
  } finally {
    $store.Close()
  }
  Write-Host "Autorite locale AgriPilot approuvee dans Cert:\CurrentUser\Root."
}

if (-not $Force -and (Test-ServerCertMatchesNetwork)) {
  Ensure-LocalCaTrusted
  Write-Host "Certificats HTTPS AgriPilot deja disponibles pour ce reseau."
  Write-Host "Certificat a installer sur telephone: $caCer"
  exit 0
}

Write-Host "Generation du certificat HTTPS local AgriPilot..."

$ca = Get-ExistingLocalCa
if ($ca) {
  Write-Host "Autorite locale AgriPilot existante reutilisee."
} else {
  $ca = New-SelfSignedCertificate `
    -Type Custom `
    -Subject "CN=AgriPilot Local Dev CA" `
    -KeyAlgorithm RSA `
    -KeyLength 2048 `
    -HashAlgorithm SHA256 `
    -KeyExportPolicy Exportable `
    -KeyUsage CertSign, CRLSign, DigitalSignature `
    -TextExtension @("2.5.29.19={critical}{text}ca=TRUE&pathlength=1") `
    -NotAfter (Get-Date).AddYears(5) `
    -CertStoreLocation "Cert:\CurrentUser\My"
}

$sanParts = @()
foreach ($name in $dnsNames) {
  $sanParts += "DNS=$name"
}
foreach ($ip in $ipAddresses) {
  $sanParts += "IPAddress=$ip"
}
$sanText = $sanParts -join "&"

$server = New-SelfSignedCertificate `
  -Type Custom `
  -Subject "CN=$computerName" `
  -Signer $ca `
  -KeyAlgorithm RSA `
  -KeyLength 2048 `
  -HashAlgorithm SHA256 `
  -KeyExportPolicy Exportable `
  -KeyUsage DigitalSignature, KeyEncipherment `
  -TextExtension @("2.5.29.17={text}$sanText", "2.5.29.37={text}1.3.6.1.5.5.7.3.1") `
  -NotAfter (Get-Date).AddYears(3) `
  -CertStoreLocation "Cert:\CurrentUser\My"

$securePassword = ConvertTo-SecureString -String $Password -AsPlainText -Force

Export-PfxCertificate -Cert $server -FilePath $serverPfx -Password $securePassword | Out-Null
Export-Certificate -Cert $server -FilePath $serverCer | Out-Null
Export-Certificate -Cert $ca -FilePath $caCer | Out-Null
Ensure-LocalCaTrusted

Write-Host "Certificat serveur: $serverPfx"
Write-Host "Certificat a installer sur telephone: $caCer"
Write-Host "Noms HTTPS: $($dnsNames -join ', ')"
Write-Host "IP HTTPS: $($ipAddresses -join ', ')"
