# TokenGate — Clean Release Keystore Setup (Faz 6.11)

> ## 🔴 COMPROMISED — `tokengate-pilot.jks` ELE GEÇİRİLMİŞ SAYILIR (C2)
>
> **Durum:** `apps/mobile/android/tokengate-pilot.jks` **ve** onunla eşleşen
> `apps/mobile/android/key.properties` içindeki `storePassword` / `keyPassword`
> değerleri **ele geçirilmiş (compromised)** kabul edilir. Bu materyal dağıtılabilir
> proje ağacında (ve dağıtım zip'inde) düz-metin olarak durdu; `android/.gitignore`
> koruması işlevsizdi (repo git değil, zip ile dağıtıldı). Bu anahtarla imzalanmış
> hiçbir APK bir daha **güvenilir güncelleme** olarak kabul edilemez.
>
> **Bu anahtar ve parolalar geri alınamaz.** Ağaçtan silmek yeterli DEĞİLDİR —
> yeni bir keystore üretilip **rotasyon** yapılmalıdır (aşağıdaki §0).
>
> **Ne yapılmalı (insan/ops eylemi):**
> 1. `tokengate-pilot.jks` ve mevcut `key.properties` içindeki parolaları
>    **HERHANGİ bir yerde bir daha kullanma** (yeniden kullanma = re-use YASAK).
> 2. §0'daki adımlarla **YENİ** keystore + **güçlü, benzersiz, yeniden
>    kullanılmamış** parola üret.
> 3. Yeni keystore + parolayı **yalnız** bir secret manager / CI secret store'da
>    tut (repo'da / markdown'da / log'da **asla**).
> 4. Eski `tokengate-pilot.jks` ve gerçek `key.properties`'i çalışma ağacından
>    (ve varsa git geçmişinden) **kaldır**; yalnız `.example` / `.template` kalsın.
> 5. Uygulamayı yeni keystore ile **yeniden imzala** ve mağaza/pilot dağıtımını
>    yeni imzayla değiştir.
>
> Not: Rotasyon fiziksel bir ops eylemidir (gerçek sır üretimi + eski materyalin
> silinmesi + yeniden imzalama) ve bu repo değişikliğiyle otomatikleştirilemez.

**Neden yeni keystore:** Faz 6.10 sırasında `key.properties` parolası terminal/log
çıktısına girdi. O keystore (`tokengate-pilot.jks`) **gerçek müşteri dağıtımı için
güvenli kabul edilmez** — yukarıdaki nedenle **COMPROMISED** işaretlidir. Bu sprintte
temiz bir keystore üretilir ve parolası **hiçbir loga / rapora / markdown / git'e**
yazılmaz.

---

## 0. Rotasyon — YENİ keystore üret (keytool, exact adımlar)

> Aşağıdaki komutlar parolayı **CLI argümanında GÖSTERMEZ** (`keytool` parolayı
> görünmez prompt ile sorar). Parolayı hiçbir yere yapıştırma/echo etme.

**0.1 — Yeni, benzersiz, güçlü parola seç.** Eski parolayı YENİDEN KULLANMA. En az
20+ karakter, parola yöneticisinden üretilmiş, yalnız bu keystore'a özel.

**0.2 — Yeni keystore üret** (repo kökünden; PowerShell script yolu §2, elle yolu):

```bash
# keytool JDK ile gelir (Android Studio JBR: .../jbr/bin/keytool).
# -storepass/-keypass VERİLMEZ → keytool görünmez prompt ile sorar (log'a düşmez).
keytool -genkeypair \
  -alias tokengate \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -keystore apps/mobile/android/tokengate-customer-pilot.jks \
  -storetype JKS \
  -dname "CN=TokenGate, O=FoxRoot, C=TR"
# İki kez parola sorulur (keystore + key). Aynı güçlü benzersiz parolayı gir.
```

**0.3 — `key.properties`'i parola echo ETMEDEN yaz.** Şablon:
`apps/mobile/android/key.properties.template`. Değerleri elle doldur; dosya
gitignored ve `.dockerignore`'ludur (imaja/arşive girmez). `storeFile` = yeni
`tokengate-customer-pilot.jks`.

**0.4 — Yeni sır materyalini SADECE secret store'a koy.** Keystore dosyasını
(base64) ve parolayı CI/secret manager'a yükle (GitHub Actions encrypted secret,
Vault, vb.). Repo çalışma ağacındaki keystore build makinesinde kalsa da **commit
edilmez / zip'lenmez** (bkz. §3, `.gitignore`, `.dockerignore`).

**0.5 — Eski COMPROMISED materyali kaldır (ops).**

```bash
# İnsan eylemi — bu repo değişikliği tarafından ÇALIŞTIRILMAZ:
rm -f apps/mobile/android/tokengate-pilot.jks
# Mevcut gerçek key.properties'i yalnız YENİ değerlerle değiştir (eski parolalar gitsin).
# Git geçmişinde kaldıysa: git filter-repo / BFG ile geçmişten de temizle.
```

**0.6 — Yeniden imzala.** APK/AAB'yi yeni keystore ile derle (bkz.
`PILOT_APK_BUILD_RUNBOOK.md`) ve §4 ile imzayı doğrula (yeni SHA-256 fingerprint
beklenir; eski fingerprint bir daha kullanılmaz).

> Bu doküman **parola içermez** ve içermeyecek. Parola yalnız sizin local
> PowerShell oturumunuzda, görünmez prompt ile girilir.

---

## 1. Önkoşul: keytool

`keytool` JDK ile gelir. PATH'te yoksa script şu sırayla arar:
`PATH → %JAVA_HOME%\bin → Android Studio JBR`. Tipik yol:

```
C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe
```

Bulunamazsa `JAVA_HOME` ayarlayın veya Android Studio'yu kontrol edin.

## 2. Keystore üret (önerilen — parola log'a düşmez)

Repo kökünden:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/create_release_keystore.ps1
```

Script:
- Parolayı **iki kez, görünmez** sorar ve eşleştiğini doğrular.
- keytool'a `-storepass:env` / `-keypass:env` ile geçer → parola **process
  argümanlarında görünmez**, CLI geçmişine düşmez.
- `apps/mobile/android/tokengate-customer-pilot.jks` üretir (RSA 2048, 10000 gün).
- `apps/mobile/android/key.properties` yazar (parola **echo edilmeden**; dosya
  gitignored).
- Sonunda **yalnız** şunları yazdırır: keystore yolu, alias, cert subject,
  SHA-256 fingerprint, `password not printed`.

Parametreler (opsiyonel, secret değil):

```powershell
... -KeystoreName tokengate-customer-pilot.jks -Alias tokengate `
    -Dname "CN=TokenGate, O=FoxRoot, C=TR" -ValidityDays 10000
```

## 3. Commit güvenliğini doğrula (parola sızmadan)

```powershell
git -C . status --porcelain | Select-String 'jks|key.properties'
```

Çıktı **boş** olmalı. `apps/mobile/android/.gitignore` zaten şunları engeller:
`key.properties`, `**/*.jks`, `**/*.keystore`.

## 4. APK imzasını doğrula (debug DEĞİL kanıtı)

APK build edildikten sonra (bkz. `PILOT_APK_BUILD_RUNBOOK.md`), `apksigner`
Android SDK build-tools içindedir, örn:

```
%LOCALAPPDATA%\Android\Sdk\build-tools\<sürüm>\apksigner.bat
```

Doğrula:

```powershell
$apksigner = "$env:LOCALAPPDATA\Android\Sdk\build-tools\37.0.0\apksigner.bat"
& $apksigner verify --print-certs `
  apps/mobile/build/app/outputs/flutter-apk/app-release.apk
```

Beklenen / raporlanacak (parola **yok**, sadece sertifika kimliği):
- `Signer #1 certificate DN:` → **CN=TokenGate, O=FoxRoot** (Android Debug **DEĞİL**)
- `Signer #1 certificate SHA-256 digest:` → fingerprint
- "Verifies" / "Verified using v2 scheme: true"

**Debug key kontrolü:** DN `CN=Android Debug, O=Android, C=US` ise imza YANLIŞ —
`key.properties` eksik demektir; build debug fallback'a düşmüştür.

## 5. Parola kaybı uyarısı

Keystore parolası kaybolursa aynı `applicationId` (`com.foxroot.tokengate`) ile
güncelleme imzalanamaz. Parolayı bir **parola yöneticisinde** saklayın — düz
metin dosyada veya bu repoda **değil**.

---

## Güvenlik checklist (kapanış)

- [ ] Parola hiçbir terminal çıktısında görünmedi.
- [ ] Parola hiçbir markdown/rapor dosyasında yok.
- [ ] `git status` → `*.jks` ve `key.properties` takip edilmiyor.
- [ ] `apksigner` çıktısı yalnız subject + fingerprint paylaşıldı (parola yok).
- [ ] **COMPROMISED** `tokengate-pilot.jks` çalışma ağacından kaldırıldı (§0.5) ve
      eski parolalar hiçbir yerde yeniden kullanılmıyor.
- [ ] Yeni keystore + parola yalnız secret manager / CI'da; repo/markdown/log'da yok.
- [ ] Uygulama yeni keystore ile yeniden imzalandı; yeni SHA-256 fingerprint kayıtlı.
- [ ] `.gitignore` + kök `.dockerignore` `*.jks` / `key.properties` / `local.properties`
      desenlerini engelliyor (bir daha imaja/arşive girmez).
