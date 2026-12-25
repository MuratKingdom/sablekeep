<#
  TokenGate — Faz 6.11 gerçek-host pilot APK build (Windows PowerShell)
  --------------------------------------------------------------------
  Gerçek backend host'larıyla release APK üretir ve imzayı doğrular.
  Host'lar SECRET DEĞİLDİR ama loglarda MASKELENİR (tam URL sızdırılmaz).

  ÖNKOŞUL: Backend smoke (R-23) PASS olmalı. Ölü host'a build alma.
  ÖNKOŞUL: scripts/create_release_keystore.ps1 ile key.properties hazır olmalı,
           yoksa build DEBUG anahtarına düşer (apksigner ile yakalanır).

  KULLANIM:
   powershell -ExecutionPolicy Bypass -File scripts/build_pilot_apk.ps1 `
     -ApiBaseUrl  https://<REAL_API_HOST> `
     -GatewayWsUrl wss://<REAL_GATEWAY_HOST>/ws

  Parametreler:
   -ApiBaseUrl   (zorunlu) https:// ile başlamalı
   -GatewayWsUrl (zorunlu) wss:// ile başlamalı
   -VersionName  (ops.) pubspec'i geçici override etmez; sadece raporlanır
   -VersionCode  (ops.) aynı şekilde bilgi amaçlı
#>

[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)][string]$ApiBaseUrl,
  [Parameter(Mandatory=$true)][string]$GatewayWsUrl,
  [string]$VersionName = "",
  [string]$VersionCode = ""
)

$ErrorActionPreference = "Stop"

# ── Transport doğrulama: yalnız TLS (cleartext reddedilir) ──
if ($ApiBaseUrl -notmatch '^https://')  { throw "ApiBaseUrl https:// ile başlamalı (cleartext reddedilir)." }
if ($GatewayWsUrl -notmatch '^wss://')  { throw "GatewayWsUrl wss:// ile başlamalı (cleartext reddedilir)." }

# ── Host maskeleme (AppConfig._maskHost ile aynı mantık: ab***yz) ──
function Mask-Host([string]$url) {
  try { $h = ([uri]$url).Host } catch { return "(invalid)" }
  if ([string]::IsNullOrEmpty($h)) { return "(invalid)" }
  if ($h.Length -le 4) { return "***" }
  return $h.Substring(0,2) + "***" + $h.Substring($h.Length-2)
}
$maskedApi = Mask-Host $ApiBaseUrl
$maskedGw  = Mask-Host $GatewayWsUrl

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot  = Split-Path -Parent $ScriptDir
$MobileDir = Join-Path $RepoRoot "apps/mobile"
$AndroidDir = Join-Path $MobileDir "android"
$ApkPath   = Join-Path $MobileDir "build/app/outputs/flutter-apk/app-release.apk"

Write-Host "[build] API host (maskeli)     : $maskedApi"
Write-Host "[build] Gateway host (maskeli) : $maskedGw"

# ── key.properties var mı? (yoksa debug fallback uyarısı) ──
if (-not (Test-Path (Join-Path $AndroidDir "key.properties"))) {
  Write-Host "[UYARI] android/key.properties yok → release DEBUG anahtarıyla imzalanır." -ForegroundColor Yellow
  Write-Host "        Önce scripts/create_release_keystore.ps1 çalıştırın." -ForegroundColor Yellow
  $ans = Read-Host "Yine de devam? ('EVET' ile devam)"
  if ($ans -ne "EVET") { exit 1 }
}

# ── flutter build (dart-define ile; host'lar log'a maskeli, komuta açık) ──
Push-Location $MobileDir
try {
  & flutter build apk --release `
    --dart-define=TG_API_BASE_URL=$ApiBaseUrl `
    --dart-define=TG_GATEWAY_WS_URL=$GatewayWsUrl
  if ($LASTEXITCODE -ne 0) { throw "flutter build apk başarısız (exit $LASTEXITCODE)." }
}
finally { Pop-Location }

if (-not (Test-Path $ApkPath)) { throw "APK üretilmedi: $ApkPath" }
Write-Host "[ok] APK: $ApkPath"

# ── Android SDK araçları (aapt / apksigner) bul ──
function Find-BuildTool([string]$exe) {
  $sdk = $env:ANDROID_SDK_ROOT; if (-not $sdk) { $sdk = $env:ANDROID_HOME }
  if (-not $sdk) { $sdk = Join-Path $env:LOCALAPPDATA "Android\Sdk" }
  $bt = Join-Path $sdk "build-tools"
  if (-not (Test-Path $bt)) { return $null }
  $latest = Get-ChildItem $bt -Directory | Sort-Object Name -Descending | Select-Object -First 1
  if (-not $latest) { return $null }
  $p = Join-Path $latest.FullName $exe
  if (Test-Path $p) { return $p }
  return $null
}

$aapt      = Find-BuildTool "aapt.exe"
$apksigner = Find-BuildTool "apksigner.bat"

Write-Host ""
Write-Host "==================== BUILD ÖZET ===================="
if ($aapt) {
  $badging = & $aapt dump badging $ApkPath
  ($badging | Select-String "^package:")           | ForEach-Object { Write-Host $_ }
  ($badging | Select-String "application-label:")  | ForEach-Object { Write-Host $_ }
  ($badging | Select-String "sdkVersion|targetSdk")| ForEach-Object { Write-Host $_ }
} else {
  Write-Host "[uyarı] aapt bulunamadı — badging atlandı."
}
if ($apksigner) {
  $certs = & $apksigner verify --print-certs $ApkPath
  ($certs | Select-String "certificate DN:")       | ForEach-Object { Write-Host $_ }
  ($certs | Select-String "SHA-256 digest:")       | ForEach-Object { Write-Host $_ }
  # Debug key tespiti
  if ($certs -match "CN=Android Debug") {
    Write-Host "[HATA] DEBUG anahtarı tespit edildi — key.properties eksik!" -ForegroundColor Red
  } else {
    Write-Host "[ok] Debug anahtarı DEĞİL." -ForegroundColor Green
  }
} else {
  Write-Host "[uyarı] apksigner bulunamadı — imza doğrulaması atlandı."
}
if ($VersionName) { Write-Host "versionName (beklenen): $VersionName" }
if ($VersionCode) { Write-Host "versionCode (beklenen): $VersionCode" }
Write-Host "API host  : $maskedApi"
Write-Host "GW  host  : $maskedGw"
Write-Host "===================================================="
Write-Host "Rapora yalnız MASKELİ host yazın. Tam URL'yi rapora koymayın."
