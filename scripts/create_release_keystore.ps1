<#
  TokenGate — Faz 6.11 temiz release keystore üretici (Windows PowerShell)
  ----------------------------------------------------------------------
  AMAÇ: Müşteriye dağıtılabilir, log'a/CLI geçmişine DÜŞMEMİŞ yeni release
  keystore üretmek. (Faz 6.10 keystore parolası terminal çıktısına girdiği
  için artık gerçek pilotta kullanılmaz.)

  GÜVENLİK GARANTİLERİ:
   - Parola `Read-Host -AsSecureString` ile alınır; ASLA echo edilmez.
   - keytool'a `-storepass:env` / `-keypass:env` ile geçer → parola process
     argümanlarında (Task Manager / `Get-CimInstance Win32_Process`) GÖRÜNMEZ.
   - Parola hiçbir transcript/markdown/rapor dosyasına yazılmaz.
   - Üretilen key.properties parolayı içerir (Gradle için zorunlu) ama
     android/.gitignore ile commitlenmesi engellenir.
   - Script sonunda SADECE: keystore yolu, alias, cert subject, SHA-256
     fingerprint ve "password not printed" yazdırılır.

  KULLANIM:
   pwsh -File scripts/create_release_keystore.ps1
   # veya Windows PowerShell:
   powershell -ExecutionPolicy Bypass -File scripts/create_release_keystore.ps1

  Parametreler (hepsi opsiyonel, secret DEĞİL):
   -KeystoreName  : varsayılan tokengate-customer-pilot.jks
   -Alias         : varsayılan tokengate
   -Dname         : varsayılan "CN=TokenGate, O=FoxRoot, C=TR"
   -ValidityDays  : varsayılan 10000
#>

[CmdletBinding()]
param(
  [string]$KeystoreName = "tokengate-customer-pilot.jks",
  [string]$Alias        = "tokengate",
  [string]$Dname        = "CN=TokenGate, O=FoxRoot, C=TR",
  [int]   $ValidityDays = 10000
)

$ErrorActionPreference = "Stop"

# ── Yol hesabı: script scripts/ içinde; repo kökü onun üstü ──
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot  = Split-Path -Parent $ScriptDir
$AndroidDir = Join-Path $RepoRoot "apps/mobile/android"
if (-not (Test-Path $AndroidDir)) {
  throw "android dizini bulunamadı: $AndroidDir (script'i repo içinden çalıştırın)"
}
$KeystorePath = Join-Path $AndroidDir $KeystoreName
$KeyPropsPath = Join-Path $AndroidDir "key.properties"

# ── keytool'u bul (PATH → JAVA_HOME → Android Studio JBR) ──
function Find-Keytool {
  $cmd = Get-Command keytool -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  $candidates = @()
  if ($env:JAVA_HOME) { $candidates += (Join-Path $env:JAVA_HOME "bin/keytool.exe") }
  $candidates += @(
    "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe",
    "C:\Program Files\Android\Android Studio\jre\bin\keytool.exe",
    "$env:LOCALAPPDATA\Programs\Android Studio\jbr\bin\keytool.exe"
  )
  foreach ($c in $candidates) { if ($c -and (Test-Path $c)) { return $c } }
  return $null
}

$Keytool = Find-Keytool
if (-not $Keytool) {
  Write-Host "[HATA] keytool bulunamadı." -ForegroundColor Red
  Write-Host "       JAVA_HOME ayarlayın veya Android Studio JBR yolunu kontrol edin:"
  Write-Host '       C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
  exit 1
}
Write-Host "[ok] keytool: $Keytool"

# ── Var olan keystore/key.properties üzerine yazma uyarısı ──
if (Test-Path $KeystorePath) {
  Write-Host "[UYARI] Keystore zaten var: $KeystorePath" -ForegroundColor Yellow
  $ans = Read-Host "Üzerine YAZMAK güncelleme imzasını bozar. Devam? (yazmak için 'EVET')"
  if ($ans -ne "EVET") { Write-Host "İptal edildi."; exit 0 }
  Remove-Item $KeystorePath -Force
}

# ── Parolayı güvenli al (echo YOK), iki kez sor, eşleşmeyi doğrula ──
$sec1 = Read-Host "Yeni keystore parolası (min 6 karakter, görünmez)" -AsSecureString
$sec2 = Read-Host "Parolayı tekrar girin" -AsSecureString

function ConvertFrom-Secure([System.Security.SecureString]$s) {
  $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
  try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
  finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

$p1 = ConvertFrom-Secure $sec1
$p2 = ConvertFrom-Secure $sec2
try {
  if ($p1 -ne $p2)      { throw "Parolalar eşleşmedi. Tekrar çalıştırın." }
  if ($p1.Length -lt 6) { throw "Parola en az 6 karakter olmalı (keytool şartı)." }

  # ── keytool'u env ile çağır: parola argümanlarda görünmez ──
  $env:TG_KS_PASS = $p1
  try {
    & $Keytool -genkeypair -v `
      -keystore $KeystorePath `
      -alias    $Alias `
      -keyalg   RSA -keysize 2048 `
      -validity $ValidityDays `
      -dname    $Dname `
      -storepass:env TG_KS_PASS `
      -keypass:env   TG_KS_PASS
    if ($LASTEXITCODE -ne 0) { throw "keytool genkeypair başarısız (exit $LASTEXITCODE)." }

    # ── key.properties yaz (parola içerir; gitignored). UTF8, BOM'suz. ──
    $props = @(
      "storePassword=$p1",
      "keyPassword=$p1",
      "keyAlias=$Alias",
      "storeFile=$KeystoreName"
    ) -join "`n"
    [IO.File]::WriteAllText($KeyPropsPath, $props + "`n", (New-Object Text.UTF8Encoding($false)))

    # ── Doğrulama: cert subject + SHA-256 (parola SIZMAZ) ──
    $listOut = & $Keytool -list -v -keystore $KeystorePath -alias $Alias -storepass:env TG_KS_PASS 2>&1
    $owner   = ($listOut | Select-String -Pattern '^Owner:' | Select-Object -First 1).ToString().Trim()
    $sha256  = ($listOut | Select-String -Pattern 'SHA256:' | Select-Object -First 1).ToString().Trim()
  }
  finally {
    Remove-Item Env:TG_KS_PASS -ErrorAction SilentlyContinue
  }
}
finally {
  # Bellekteki düz parolaları temizle
  $p1 = $null; $p2 = $null
  [GC]::Collect()
}

# ── Özet (SADECE non-secret) ──
Write-Host ""
Write-Host "==================== KEYSTORE HAZIR ====================" -ForegroundColor Green
Write-Host "keystore : $KeystorePath"
Write-Host "alias    : $Alias"
Write-Host "subject  : $owner"
Write-Host "$sha256"
Write-Host "key.properties yazıldı: $KeyPropsPath (gitignored)"
Write-Host "password not printed"
Write-Host "======================================================="
Write-Host ""
Write-Host "Sonraki: git status ile *.jks ve key.properties'in commitlenmediğini doğrulayın:" -ForegroundColor Cyan
Write-Host "  git -C `"$RepoRoot`" status --porcelain | Select-String 'jks|key.properties'"
Write-Host "(çıktı boş olmalı; takip ediliyorsa .gitignore'u kontrol edin.)"
