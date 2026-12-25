#!/usr/bin/env node
/**
 * YAYIN ÖNCESİ APK DOĞRULAYICI
 * ============================
 * Bir APK'yı dağıtmadan ÖNCE üç şeyi zorunlu kılar. Biri bile tutmazsa exit 1.
 *
 *   1. ÜRETİM ADRESLERİ GÖMÜLÜ MÜ  (--dart-define unutulmuşsa uygulama DEMO moduna düşer)
 *   2. RELEASE ANAHTARIYLA MI İMZALI (key.properties yoksa derleme DEBUG anahtarına düşer)
 *   3. SÜRÜM BEKLENEN Mİ            (yanlış artefaktın yayınlanmasını engeller)
 *
 * NEDEN VAR — 2026-09-01 cihaz testi bulgusu:
 * 0.4.2-identity, `scripts/build_pilot_apk.ps1` yerine düz `flutter build apk` ile
 * derlenmişti. `--dart-define=TG_API_BASE_URL` verilmediği için `app_config.dart`
 * boş adres gördü, `isConfigured=false` oldu ve uygulama sessizce DEMO moduna düştü.
 * Derleme yeşil geçti, imza doğruydu, 823 test yeşildi, APK indirme sayfasına çıktı —
 * ve indiren herkes backend'e HİÇ bağlanamayan bir uygulama aldı. Hiçbir kapı uyarmadı.
 *
 * Aynı sessizlik ikinci bir yerde daha var: `android/app/build.gradle.kts` içinde
 * key.properties yoksa release DEBUG anahtarıyla imzalanır. O APK kurulur, çalışır,
 * ama mevcut kullanıcılar imza uyuşmazlığı yüzünden güncelleme ALAMAZ.
 *
 * Ortak nokta: ikisi de "derleme başarılı" der ve bozuk bir çıktı üretir. Testler
 * bunu göremez, çünkü hata kodda değil DERLEME KOMUTUNDADIR. Tek savunma, üretilen
 * artefaktın kendisini denetlemektir.
 *
 * KULLANIM:
 *   node scripts/verify-release-apk.mjs <apk-yolu> \
 *     --api api.sablekeep.com \
 *     --gw  gw.sablekeep.com \
 *     --fingerprint 076d4c9c...ad72 \
 *     --version 0.4.4-ownerclose
 *
 * `--fingerprint` ve `--version` opsiyoneldir; verilmezse o kontrol ATLANMAZ,
 * UYARI olarak raporlanır (sessizce geçilmez).
 *
 * apksigner PATH'te değilse ANDROID_SDK_ROOT / ANDROID_HOME altından aranır.
 * Bulunamazsa imza kontrolü BAŞARISIZ sayılır — "kontrol edemedim" ile
 * "kontrol ettim, temiz" birbirine karıştırılmaz.
 */

import { readFileSync, existsSync, readdirSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';

const KIRMIZI = '\x1b[31m';
const YESIL = '\x1b[32m';
const SARI = '\x1b[33m';
const SIFIRLA = '\x1b[0m';

const hatalar = [];
const uyarilar = [];
const gecenler = [];

function arg(ad) {
  const i = process.argv.indexOf(`--${ad}`);
  return i > -1 && process.argv[i + 1] && !process.argv[i + 1].startsWith('--')
    ? process.argv[i + 1]
    : null;
}

const apkYolu = process.argv[2];
if (!apkYolu || apkYolu.startsWith('--')) {
  console.error('KULLANIM: node scripts/verify-release-apk.mjs <apk-yolu> [--api HOST] [--gw HOST] [--fingerprint SHA256] [--version SÜRÜM]');
  process.exit(2);
}
if (!existsSync(apkYolu)) {
  console.error(`${KIRMIZI}APK bulunamadı: ${apkYolu}${SIFIRLA}`);
  process.exit(2);
}

const apk = readFileSync(apkYolu);

// ── 1. Üretim adresleri gömülü mü ────────────────────────────────────────────
// dart-define değerleri Dart snapshot'ına düz metin olarak gömülür; APK içinde
// ham bayt araması yeterlidir (zip girdisi açmaya gerek yok, snapshot sıkıştırılmaz).
function apkIceriyorMu(metin) {
  return apk.includes(Buffer.from(metin, 'utf8'));
}

const apiHost = arg('api');
const gwHost = arg('gw');

if (!apiHost && !gwHost) {
  uyarilar.push('--api / --gw verilmedi → DEMO MODU kontrolü yapılamadı (asıl koruma budur, atlamayın)');
} else {
  for (const [etiket, host] of [['API', apiHost], ['Gateway', gwHost]]) {
    if (!host) continue;
    if (apkIceriyorMu(host)) {
      gecenler.push(`${etiket} adresi gömülü: ${host}`);
    } else {
      hatalar.push(
        `${etiket} adresi (${host}) APK'da YOK → uygulama DEMO MODUNA düşer, backend'e hiç bağlanmaz.\n` +
        `      Sebep: --dart-define verilmeden derlenmiş. Çözüm: scripts/build_pilot_apk.ps1 ile derleyin.`
      );
    }
  }
}

// ── 2. İmza: release anahtarı mı, debug mı ───────────────────────────────────
const isWin = process.platform === 'win32';

/** build-tools altında (en yüksek sürümden başlayarak) bir aracı arar. */
function sdkAraciBul(temelAd) {
  const kokler = [process.env.ANDROID_SDK_ROOT, process.env.ANDROID_HOME].filter(Boolean);
  const adi = isWin ? `${temelAd}.bat` : temelAd;
  const adiExe = isWin ? `${temelAd}.exe` : temelAd;
  for (const kok of kokler) {
    const btDir = join(kok, 'build-tools');
    if (!existsSync(btDir)) continue;
    const surumler = readdirSync(btDir).sort().reverse();
    for (const s of surumler) {
      for (const dosya of [adi, adiExe]) {
        const aday = join(btDir, s, dosya);
        if (existsSync(aday)) return aday;
      }
    }
  }
  return null;
}

/**
 * Windows'ta .bat dosyaları execFileSync ile DOĞRUDAN çalıştırılamaz (EINVAL);
 * cmd üzerinden kabuk gerekir. Unix'te kabuk kullanmayız (argüman enjeksiyonu riski).
 */
function aracCalistir(yol, argumanlar) {
  if (isWin && yol.toLowerCase().endsWith('.bat')) {
    return execFileSync('cmd', ['/c', yol, ...argumanlar], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'pipe'],
    });
  }
  return execFileSync(yol, argumanlar, {
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'pipe'],
  });
}

function apksignerBul() {
  return sdkAraciBul('apksigner');
}

const apksigner = apksignerBul();
if (!apksigner) {
  hatalar.push(
    'apksigner bulunamadı → İMZA DOĞRULANAMADI.\n' +
    '      "Kontrol edemedim" ile "temiz" aynı şey değildir; bu yüzden BAŞARISIZ sayılıyor.\n' +
    '      ANDROID_SDK_ROOT veya ANDROID_HOME ayarlayın.'
  );
} else {
  try {
    // apksigner JAVA_HOME ister; yoksa hata mesajı zaten açıklayıcı gelir.
    const cikti = aracCalistir(apksigner, ['verify', '--print-certs', apkYolu]);

    const dnSatiri = cikti.match(/Signer #1 certificate DN:\s*(.+)/);
    const dn = dnSatiri ? dnSatiri[1].trim() : '';
    if (/CN=Android Debug/i.test(dn)) {
      hatalar.push(
        `APK DEBUG anahtarıyla imzalanmış (${dn}).\n` +
        `      Sebep: android/key.properties yok → build.gradle.kts debug'a düşmüş.\n` +
        `      Bu APK dağıtılırsa mevcut kullanıcılar imza uyuşmazlığından GÜNCELLEME ALAMAZ.`
      );
    } else {
      gecenler.push(`İmza release anahtarı (debug DEĞİL)${dn ? ` — ${dn}` : ''}`);
    }

    const fpSatiri = cikti.match(/certificate SHA-256 digest:\s*([0-9a-f]{64})/i);
    const gercekFp = fpSatiri ? fpSatiri[1].toLowerCase() : null;
    const beklenenFp = (arg('fingerprint') || '').replace(/[:\s]/g, '').toLowerCase();

    if (!beklenenFp) {
      uyarilar.push(
        `--fingerprint verilmedi → yayınlanan parmak iziyle eşleştiği DOĞRULANMADI` +
        (gercekFp ? ` (bu APK: ${gercekFp})` : '')
      );
    } else if (!gercekFp) {
      hatalar.push('İmza parmak izi apksigner çıktısından okunamadı.');
    } else if (gercekFp !== beklenenFp) {
      hatalar.push(
        `İmza parmak izi BEKLENENDEN FARKLI.\n` +
        `      beklenen: ${beklenenFp}\n` +
        `      bu APK  : ${gercekFp}\n` +
        `      Farklı anahtarla imzalanmış → kullanıcılar güncelleme alamaz.`
      );
    } else {
      gecenler.push(`İmza parmak izi beklenenle aynı: ${gercekFp}`);
    }
  } catch (e) {
    const ayrinti = (e.stderr || e.stdout || e.message || '').toString().trim().split('\n')[0];
    hatalar.push(`apksigner çalıştırılamadı veya imza doğrulanamadı: ${ayrinti}`);
  }
}

// ── 3. Sürüm beklenen mi ─────────────────────────────────────────────────────
// versionName AndroidManifest.xml'de İKİLİ (AXML) kodludur — ham metin araması
// güvenilmez. Doğru kaynak aapt2'dir; yoksa kontrol atlanır ama SESSİZCE değil.
const beklenenSurum = arg('version');
if (!beklenenSurum) {
  uyarilar.push('--version verilmedi → yanlış artefakt yayınlama riski kontrol edilmedi');
} else {
  const aapt2 = sdkAraciBul('aapt2');
  if (!aapt2) {
    uyarilar.push(`aapt2 bulunamadı → sürüm (${beklenenSurum}) DOĞRULANAMADI`);
  } else {
    try {
      const badging = aracCalistir(aapt2, ['dump', 'badging', apkYolu]);
      const m = badging.match(/versionName='([^']*)'/);
      const gercek = m ? m[1] : null;
      if (!gercek) {
        uyarilar.push('aapt2 çıktısında versionName okunamadı → sürüm doğrulanamadı');
      } else if (gercek === beklenenSurum) {
        gecenler.push(`Sürüm beklenenle aynı: ${gercek}`);
      } else {
        hatalar.push(
          `Sürüm BEKLENENDEN FARKLI → yanlış/eski artefakt yayınlanıyor olabilir.\n` +
          `      beklenen: ${beklenenSurum}\n` +
          `      bu APK  : ${gercek}`
        );
      }
    } catch (e) {
      const ayrinti = (e.stderr || e.stdout || e.message || '').toString().trim().split('\n')[0];
      uyarilar.push(`aapt2 çalıştırılamadı → sürüm doğrulanamadı: ${ayrinti}`);
    }
  }
}

// ── Rapor ────────────────────────────────────────────────────────────────────
console.log(`\nAPK: ${apkYolu}  (${(apk.length / 1048576).toFixed(1)} MB)\n`);
for (const g of gecenler) console.log(`  ${YESIL}[GEÇTİ]${SIFIRLA} ${g}`);
for (const u of uyarilar) console.log(`  ${SARI}[UYARI]${SIFIRLA} ${u}`);
for (const h of hatalar) console.log(`  ${KIRMIZI}[HATA] ${SIFIRLA} ${h}`);

if (hatalar.length) {
  console.log(`\n${KIRMIZI}YAYINLAMAYIN — ${hatalar.length} bloklayıcı bulgu.${SIFIRLA}\n`);
  process.exit(1);
}
console.log(
  `\n${YESIL}Doğrulandı — yayına uygun.${SIFIRLA}` +
  (uyarilar.length ? ` ${SARI}(${uyarilar.length} kontrol atlandı)${SIFIRLA}` : '') +
  '\n'
);
process.exit(0);
