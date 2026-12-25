<#
  Sablekeep — production release keystore üretici (ETKİLEŞİMSİZ)
  --------------------------------------------------------------
  create_release_keystore.ps1'in parolayı Read-Host ile sorduğu sürümünün
  otomatik muadili: parolayı KENDİ üretir (openssl, 32 karakter), keystore'u
  kurar, key.properties yazar ve parolayı SADECE belirtilen kayıt dosyasına
  bırakır — konsola ASLA basmaz.

  GÜVENLİK:
   - Parola keytool'a `-storepass:env` ile geçer → process argümanlarında görünmez.
   - Konsol çıktısı yalnız: keystore yolu, alias, subject, SHA-256 fingerprint.
   - key.properties ve *.jks .gitignore ile korunur (repoya girmez).

  KULLANIM:
    powershell -ExecutionPolicy Bypass -File scripts/create_sablekeep_keystore.ps1
#>

[CmdletBinding()]
param(
  [string]$KeystoreName = "sablekeep-release.jks",
  [string]$Alias        = "sablekeep",
  [string]$Dname        = "CN=Sablekeep, OU=Mobile, O=Sablekeep, L=Istanbul, ST=Istanbul, C=TR",
  [int]   $ValidityDays = 10000,
  [string]$RecordPath   = "$env:USERPROFILE\Desktop\SABLEKEEP_KEYSTORE_KAYDI.txt"
)

$ErrorActionPreference = "Stop"

$ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot   = Split-Path -Parent $ScriptDir
$AndroidDir = Join-Path $RepoRoot "apps/mobile/android"
if (-not (Test-Path $AndroidDir)) { throw "android dizini yok: $AndroidDir" }

$KeystorePath = Join-Path $AndroidDir $KeystoreName
$KeyPropsPath = Join-Path $AndroidDir "key.properties"

if (Test-Path $KeystorePath) {
  throw "Keystore ZATEN VAR: $KeystorePath. Uzerine yazmak guncelleme imzasini bozar. Once yedekleyip elle silin."
}

# ── keytool ──
function Find-Keytool {
  $cmd = Get-Command keytool -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  $cands = @()
  if ($env:JAVA_HOME) { $cands += (Join-Path $env:JAVA_HOME "bin/keytool.exe") }
  $cands += @(
    "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe",
    "$env:LOCALAPPDATA\Programs\Android Studio\jbr\bin\keytool.exe"
  )
  foreach ($c in $cands) { if ($c -and (Test-Path $c)) { return $c } }
  return $null
}
$Keytool = Find-Keytool
if (-not $Keytool) { throw "keytool bulunamadi (JAVA_HOME veya Android Studio JBR gerekli)." }

# ── Guclu parola uret (konsola BASILMAZ) ──
$openssl = (Get-Command openssl -ErrorAction SilentlyContinue).Source
if (-not $openssl) { throw "openssl bulunamadi." }
$pass = (& $openssl rand -base64 32) -replace '[^A-Za-z0-9]', ''
if ($pass.Length -lt 24) { throw "Parola uretimi basarisiz (kisa)." }

$env:TG_KS_PASS = $pass
try {
  & $Keytool -genkeypair -v `
    -keystore $KeystorePath `
    -alias    $Alias `
    -keyalg   RSA -keysize 4096 `
    -validity $ValidityDays `
    -dname    $Dname `
    -storepass:env TG_KS_PASS `
    -keypass:env   TG_KS_PASS | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "keytool genkeypair basarisiz (exit $LASTEXITCODE)." }

  $props = @(
    "storePassword=$pass",
    "keyPassword=$pass",
    "keyAlias=$Alias",
    "storeFile=$KeystoreName"
  ) -join "`n"
  [IO.File]::WriteAllText($KeyPropsPath, $props + "`n", (New-Object Text.UTF8Encoding($false)))

  $listOut = & $Keytool -list -v -keystore $KeystorePath -alias $Alias -storepass:env TG_KS_PASS 2>&1
  $owner   = ($listOut | Select-String -Pattern '^Owner:'   | Select-Object -First 1).ToString().Trim()
  $sha256  = ($listOut | Select-String -Pattern 'SHA256:'   | Select-Object -First 1).ToString().Trim()

  # ── Kayit dosyasi: parola BURADA (konsolda degil) ──
  $rec = @"
===============================================================================
 SABLEKEEP RELEASE KEYSTORE - KAYIT
 Uretim: $(Get-Date -Format 'yyyy-MM-dd HH:mm')
===============================================================================

 !!! BU DOSYA UYGULAMANIN IMZA PAROLASINI ICERIR !!!

 Bu keystore KAYBOLURSA veya parola unutulursa, uygulamanin GUNCELLEMESI bir
 daha imzalanamaz. Play Store olmadigi icin kurtarma yolu YOKTUR - kullanicilar
 uygulamayi silip yeniden kurmak zorunda kalir (tum veriler gider).

 YAPILACAKLAR:
  1. Asagidaki parolayi parola yoneticinize kaydedin
  2. Keystore dosyasini ($KeystoreName) sifreli bir yedege kopyalayin
  3. Yedegi ikinci bir yerde daha saklayin (harici disk / guvenli bulut)
  4. Bu dosyayi yedekledikten SONRA silin

-------------------------------------------------------------------------------
 KEYSTORE PAROLASI (store + key ayni):

   $pass

-------------------------------------------------------------------------------
 Keystore dosyasi : $KeystorePath
 Alias            : $Alias
 Anahtar          : RSA 4096, gecerlilik $ValidityDays gun
 Sertifika sahibi : $owner

 APK imza parmak izi (musteriye AYRI kanaldan bildirin - sahte APK'ya karsi
 tek dogrulama yontemi budur):
 $sha256
===============================================================================
"@
  [IO.File]::WriteAllText($RecordPath, $rec, (New-Object Text.UTF8Encoding($false)))
}
finally {
  Remove-Item Env:TG_KS_PASS -ErrorAction SilentlyContinue
  $pass = $null
  [GC]::Collect()
}

Write-Host ""
Write-Host "==================== KEYSTORE HAZIR ====================" -ForegroundColor Green
Write-Host "keystore : $KeystorePath"
Write-Host "alias    : $Alias"
Write-Host "subject  : $owner"
Write-Host "$sha256"
Write-Host "key.properties yazildi (gitignored)"
Write-Host "PAROLA KONSOLA BASILMADI -> $RecordPath"
Write-Host "======================================================="
