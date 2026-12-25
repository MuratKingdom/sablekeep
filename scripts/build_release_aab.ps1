<#
  Sablekeep — Google Play release AAB build + doğrulama (Windows PowerShell)
  --------------------------------------------------------------------------
  Play'e yüklenecek imzalı App Bundle'ı üretir ve yüklemeden önce doğrular.
  Pilot APK betiğinden (build_pilot_apk.ps1) farkı: hiçbir eksikte "yine de devam" YOK —
  aşağıdakilerden biri tutmazsa build BAŞARISIZ olur:

   1. key.properties yok                     → debug anahtarına / imzasız pakete düşülmez
   2. API / gateway adresi https / wss değil → cleartext reddedilir
   3. Adresler derlenmiş koda GÖMÜLMEMİŞ      → uygulama DEMO moda düşerdi (libapp.so taranır)
   4. Paket debug anahtarıyla imzalı         → Play reddeder, güncelleme zinciri bozulur
   5. Sürüm pubspec'te temiz semver değil    → kullanıcıya "0.4.4-ownerclose" görünmesin

  Ayrıca: --obfuscate + --split-debug-info (Dart sembolleri build/symbols/<sürüm>; Play'e
  YÜKLENMEZ, `flutter symbolize` için SAKLANIR), R8 küçültme (build.gradle.kts), davet
  host'u Dart (TG_INVITE_BASE_URL) ve Gradle (inviteHost) tarafına AYNI değerle geçirilir.

  KULLANIM:
   powershell -ExecutionPolicy Bypass -File scripts/build_release_aab.ps1 `
     -ApiBaseUrl   https://api.sablekeep.com `
     -GatewayWsUrl wss://gw.sablekeep.com/ws
   (isteğe bağlı) -InviteBaseUrl https://join.sablekeep.com -TlsSpkiPins "<pin1>,<pin2>"

  Adresler SIR DEĞİLDİR ama loglarda maskelenir.
#>

[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)][string]$ApiBaseUrl,
  [Parameter(Mandatory=$true)][string]$GatewayWsUrl,
  [string]$InviteBaseUrl = "https://join.sablekeep.com",
  [string]$TlsSpkiPins = ""
)

$ErrorActionPreference = "Stop"
function Fail([string]$msg) { Write-Host "[FAIL] $msg" -ForegroundColor Red; exit 1 }
function Ok([string]$msg) { Write-Host "[ok] $msg" -ForegroundColor Green }

# ── 2. Yalnız TLS ──
if ($ApiBaseUrl -notmatch '^https://[^/\s]+')   { Fail "ApiBaseUrl https:// ile başlamalı." }
if ($GatewayWsUrl -notmatch '^wss://[^/\s]+')   { Fail "GatewayWsUrl wss:// ile başlamalı." }
if ($InviteBaseUrl -notmatch '^https://[^/\s]+') { Fail "InviteBaseUrl https:// ile başlamalı." }

function Mask-Host([string]$url) {
  try { $h = ([uri]$url).Host } catch { return "(invalid)" }
  if ($h.Length -le 4) { return "***" }
  return $h.Substring(0,2) + "***" + $h.Substring($h.Length-2)
}
$apiHost = ([uri]$ApiBaseUrl).Host
$gwHost = ([uri]$GatewayWsUrl).Host
$inviteHost = ([uri]$InviteBaseUrl).Host

$ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot   = Split-Path -Parent $ScriptDir
$MobileDir  = Join-Path $RepoRoot "apps/mobile"
$AndroidDir = Join-Path $MobileDir "android"
$AabPath    = Join-Path $MobileDir "build/app/outputs/bundle/release/app-release.aab"

# ── 1. İmza malzemesi ──
if (-not (Test-Path (Join-Path $AndroidDir "key.properties"))) {
  Fail "android/key.properties yok. Play upload anahtarını kurun (docs/KEYSTORE_SETUP.md)."
}

# ── 5. Sürüm ──
$pubspec = Get-Content (Join-Path $MobileDir "pubspec.yaml") -Raw
if ($pubspec -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$') {
  Fail "pubspec.yaml 'version' temiz semver+build olmalı (ör. 1.0.0+18)."
}
$versionName = $Matches[1]; $versionCode = $Matches[2]
Ok "Sürüm $versionName ($versionCode)"

# ── Java (gradle) ──
if (-not $env:JAVA_HOME) {
  $jbr = "C:\Program Files\Android\Android Studio\jbr"
  if (Test-Path $jbr) { $env:JAVA_HOME = $jbr } else { Fail "JAVA_HOME yok ve Android Studio JBR bulunamadı." }
}

Write-Host "[build] API     : $(Mask-Host $ApiBaseUrl)"
Write-Host "[build] Gateway : $(Mask-Host $GatewayWsUrl)"
Write-Host "[build] Davet   : $inviteHost"

$symbols = Join-Path $MobileDir "build/symbols/$versionName+$versionCode"
$defines = @(
  "--dart-define=TG_API_BASE_URL=$ApiBaseUrl",
  "--dart-define=TG_GATEWAY_WS_URL=$GatewayWsUrl",
  "--dart-define=TG_INVITE_BASE_URL=$InviteBaseUrl",
  "--dart-define=TG_APP_VERSION=$versionName"
)
if ($TlsSpkiPins) { $defines += "--dart-define=TG_TLS_SPKI_PINS=$TlsSpkiPins" }

Push-Location $MobileDir
try {
  & flutter build appbundle --release `
    --obfuscate --split-debug-info=$symbols `
    --android-project-arg=inviteHost=$inviteHost `
    @defines
  if ($LASTEXITCODE -ne 0) { Fail "flutter build appbundle başarısız (exit $LASTEXITCODE)." }
} finally { Pop-Location }

if (-not (Test-Path $AabPath)) { Fail "AAB üretilmedi: $AabPath" }
Ok "AAB: $AabPath"

# ── 3. Adresler derlenmiş koda gömülü mü? (DEMO moda düşme koruması) ──
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead($AabPath)
try {
  $libs = $zip.Entries | Where-Object { $_.FullName -like "base/lib/*/libapp.so" }
  if (-not $libs) { Fail "AAB içinde libapp.so yok." }
  foreach ($lib in $libs) {
    $ms = New-Object System.IO.MemoryStream
    $s = $lib.Open(); $s.CopyTo($ms); $s.Dispose()
    $text = [System.Text.Encoding]::ASCII.GetString($ms.ToArray())
    foreach ($h in @($apiHost, $gwHost, $inviteHost)) {
      if ($text.IndexOf($h, [StringComparison]::Ordinal) -lt 0) {
        Fail "$($lib.FullName) içinde '$(Mask-Host "https://$h")' yok → uygulama DEMO moda düşerdi."
      }
    }
  }
  Ok "Adresler $($libs.Count) ABI'nin derlenmiş koduna gömülü (DEMO değil)."
  $manifest = $zip.Entries | Where-Object { $_.FullName -eq "base/manifest/AndroidManifest.xml" }
  if (-not $manifest) { Fail "AAB manifest'i yok." }
} finally { $zip.Dispose() }

# ── 4. İmza: debug anahtarı değil ──
$keytool = Join-Path $env:JAVA_HOME "bin/keytool.exe"
$cert = & $keytool -printcert -jarfile $AabPath 2>&1 | Out-String
if ($LASTEXITCODE -ne 0 -or $cert -notmatch "SHA256:") { Fail "AAB imzası okunamadı (imzasız olabilir)." }
if ($cert -match "CN=Android Debug") { Fail "AAB DEBUG anahtarıyla imzalı." }
$sha = ([regex]::Match($cert, "SHA256:\s*([0-9A-F:]+)")).Groups[1].Value
Ok "İmza debug değil. Upload anahtarı SHA-256: $sha"

if (-not (Test-Path $symbols)) { Fail "Dart sembolleri üretilmedi: $symbols" }
Ok "Dart sembolleri: $symbols (Play'e yüklenmez; SAKLAYIN — çökme yığınlarını çözmek için)"

Write-Host ""
Write-Host "==================== HAZIR ===================="
Write-Host "Yükle   : $AabPath"
Write-Host "Sürüm   : $versionName ($versionCode)"
Write-Host "Not     : assetlinks.json'a Play Console'daki UYGULAMA İMZALAMA anahtarının"
Write-Host "          SHA-256'sı yazılır (yukarıdaki UPLOAD anahtarı değil)."
Write-Host "Sonraki : docs/DEVICE_TEST.md S22 (R8 release smoke) gerçek cihazda."
Write-Host "==============================================="
