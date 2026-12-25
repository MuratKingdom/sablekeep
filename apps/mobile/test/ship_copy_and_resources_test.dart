import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Faz 2–4 kopya/kaynak düzeltmeleri.
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final tr = lookupAppLocalizations(const Locale('tr'));

  // Sunucu: sahibin leave()'i odayı HERKES için kapatır (room.service.ts closeRoom 'ended');
  // son kişi çıkınca da kapanır. Metin yalnız "son kişi" derse yanıltır.
  test('tanıtım ve kişi sayısı yardımı: oda sahibi çıkınca da kapanır (EN/TR)', () {
    for (final s in [en.onboardingIntroBody, en.createRoomMembersHelp]) {
      expect(s.toLowerCase(), contains('owner'), reason: s);
      expect(s.toLowerCase(), contains('last person'), reason: s);
    }
    for (final s in [tr.onboardingIntroBody, tr.createRoomMembersHelp]) {
      expect(s.toLowerCase(), contains('oda sahibi'), reason: s);
      expect(s.toLowerCase(), contains('son kişi'), reason: s);
    }
  });

  test('üst sınır mesajı sunucu sınırını (100) söyler', () {
    expect(en.createRoomMembersMaxError(100), contains('100'));
    expect(tr.createRoomMembersMaxError(100), contains('100'));
  });

  group('Android kaynakları', () {
    const res = 'android/app/src/main/res';

    test('adaptive launcher yorumu marka adını kullanır (TokenGate değil)', () {
      final xml = File('$res/mipmap-anydpi-v26/ic_launcher.xml').readAsStringSync();
      expect(xml.contains('TokenGate'), isFalse);
      expect(xml, contains('Sablekeep'));
    });

    test('tek renkli küçük bildirim ikonu var (beyaz vektör) ve korunuyor', () {
      final icon = File('$res/drawable/ic_stat_sablekeep.xml');
      expect(icon.existsSync(), isTrue);
      final xml = icon.readAsStringSync();
      expect(xml, contains('<vector'));
      expect(xml, contains('#FFFFFFFF'));
      // R8 kaynak budaması (shrinkResources) adla erişilen ikonu silmesin.
      final keep = File('$res/raw/keep.xml').readAsStringSync();
      expect(keep, contains('@drawable/ic_stat_sablekeep'));
    });

    test('ön-plan servisi sistem kilit ikonunu DEĞİL marka ikonunu kullanır', () {
      final kt = File('android/app/src/main/kotlin/com/foxroot/tokengate_mobile/KeepAliveService.kt')
          .readAsStringSync();
      expect(kt.contains('ic_lock_lock'), isFalse);
      expect(kt, contains('R.drawable.ic_stat_sablekeep'));
    });
  });
}
