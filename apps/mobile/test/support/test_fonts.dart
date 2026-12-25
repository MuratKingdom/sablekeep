import 'dart:io';

import 'package:flutter/services.dart';

/// Ekran goruntusu / golden testleri icin fontlari DETERMINISTIK yukler.
///
/// ## Neden gerekli
///
/// `flutter test`, `pubspec.yaml`'da bildirilen fontlari otomatik KAYDETMIYOR.
/// Kaydedilmemis her aile, her glifi ayni genislikte olan bir yedek fonta
/// dusuyor. Olculdu (fontSize 12, 'Oda sahibi gozden geciriyor'):
///
///   yukleme yok  -> 324.0 px  (PlexSans dahil TUM aileler ayni)
///   PlexSans     -> 147.5 px  (gercek tipografi)
///
/// Iki somut sonucu var:
///  1. Duzenler testte, gercek cihazda tasmayacagi yerlerde tasiyor.
///  2. Uretilen PNG'ler kutu glifleriyle doluyor; commit'li dokumantasyon
///     ekran goruntuleri urunun tipografisini YANLIS gosteriyor.
///
/// ## Neden asset'ten
///
/// Fontlar uygulamanin KENDI asset'lerinden okunuyor (`assets/fonts/`, SIL
/// Open Font License — bkz. `assets/fonts/OFL.txt`). Boylece ekran
/// goruntuleri urunun gercek tipografisiyle uretiliyor ve cikti her
/// platformda ayni. Onceki hali sabit Windows yollarindan
/// (`C:\Windows\Fonts\segoeui.ttf`) okuyordu: Linux/macOS'ta sessizce
/// atlaniyordu ve Windows'ta bile YANLIS aileyi kaydediyordu — tema
/// 'PlexSans' isterken Segoe UI 'Roboto' adiyla yukleniyordu.
///
/// Idempotent: birden fazla test dosyasi cagirsa da bir kez yukler.
Future<void> loadAppFonts() async {
  if (_loaded) return;
  _loaded = true;

  // Uygulama fontlari — aile adlari pubspec `fonts:` girdileriyle BIREBIR ayni
  // olmali, yoksa tema yine yedek fonta duser.
  const families = <String, List<String>>{
    'PlexSans': ['assets/fonts/IBMPlexSans-Variable.ttf'],
    'PlexCondensed': [
      'assets/fonts/IBMPlexSansCondensed-Medium.ttf',
      'assets/fonts/IBMPlexSansCondensed-SemiBold.ttf',
      'assets/fonts/IBMPlexSansCondensed-Bold.ttf',
    ],
    'PlexMono': [
      'assets/fonts/IBMPlexMono-Regular.ttf',
      'assets/fonts/IBMPlexMono-Medium.ttf',
      'assets/fonts/IBMPlexMono-SemiBold.ttf',
    ],
  };

  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final asset in entry.value) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }

  // Roboto — Material/Android VARSAYILAN ailesi. Tg.theme() global bir
  // fontFamily vermiyor (yalniz appBarTheme.titleTextStyle fontDisplay
  // kullaniyor), dolayisiyla acik stil verilmemis her Text gercek cihazda da
  // platform varsayilanina (Android'de Roboto) dusuyor. Testte de yuklemek
  // sadik davranis: yuklenmezse o metinler kutu glifi olarak cikiyor.
  final sdk = _sdkFontsDir();
  final roboto = FontLoader('Roboto');
  var robotoCount = 0;
  for (final f in sdk.listSync().whereType<File>()) {
    // Yol karışık ayırıcı içerebilir (C:lutterlutter/bin/...) ve SDK sürümüne göre ad
    // 'Roboto-Bold.ttf' veya 'roboto-bold.ttf' olabilir → URI'den al, küçük harfle karşılaştır.
    final name = f.uri.pathSegments.last.toLowerCase();
    if (!name.startsWith('roboto-') || !name.endsWith('.ttf')) continue;
    roboto.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    robotoCount++;
  }
  if (robotoCount == 0) {
    throw StateError('Roboto bulunamadi: ${sdk.path}');
  }
  await roboto.load();

  // Material ikonlari ayni dizinden. Sessizce atlanmiyor: ikonsuz bir ekran
  // goruntusu, kutu glifli metin kadar yanlis.
  final icons = sdk
      .listSync()
      .whereType<File>()
      .where((f) {
        final n = f.uri.pathSegments.last.toLowerCase();
        return n.startsWith('materialicons') && n.endsWith('.otf');
      })
      .firstOrNull;
  if (icons == null) {
    throw StateError('MaterialIcons bulunamadi: ${sdk.path}');
  }
  await (FontLoader('MaterialIcons')
        ..addFont(
            Future.value(ByteData.view(icons.readAsBytesSync().buffer))))
      .load();
}

bool _loaded = false;

/// Flutter SDK'nin paketli font dizinini platformdan BAGIMSIZ cozer.
/// `flutter test` FLUTTER_ROOT'u set eder; etmezse calisan flutter_tester'in
/// yolundan turetilir ($FLUTTER_ROOT/bin/cache/artifacts/engine/<host>/...).
Directory _sdkFontsDir() {
  final roots = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final r?) r,
    File(Platform.resolvedExecutable)
        .parent.parent.parent.parent.parent.parent.path,
  ];
  for (final root in roots) {
    final dir = Directory('$root/bin/cache/artifacts/material_fonts');
    if (dir.existsSync()) return dir;
  }
  throw StateError(
    'Flutter SDK font dizini bulunamadi. Arananlar: '
    '${roots.map((r) => '$r/bin/cache/artifacts/material_fonts').join(', ')}. '
    'FLUTTER_ROOT set degilse `flutter test` ile kosun.',
  );
}
