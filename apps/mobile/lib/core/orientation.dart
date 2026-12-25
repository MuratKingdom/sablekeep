import 'package:flutter/services.dart';

/// 4.13 — dikey yön kilidi.
///
/// SEÇİM: manifest'te `android:screenOrientation="portrait"` yerine SystemChrome. Tek
/// doğruluk kaynağı Dart'tadır (ileride bir ekran — ör. görüntülü çağrı — yatayı
/// açmak isterse aynı API ile yerel olarak gevşetebilir); manifest kilidi bunu
/// imkânsızlaştırırdı. Aktivite `configChanges="orientation|…"` ile zaten yeniden
/// başlatılmıyor. Not: Android 16+ büyük ekranlarda (≥600dp) sistem yön kısıtını yok
/// sayar — düzenler bu yüzden genişliğe dayanıklı kalmalı.
Future<void> lockPortrait() =>
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
