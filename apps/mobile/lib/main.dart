import 'dart:async';

import 'package:flutter/material.dart';
import 'app.dart';
import 'core/config/app_config.dart';
import 'core/error_capture.dart';
import 'core/orientation.dart';
import 'core/session/app_session_factory.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 4.13 — dikey kilit (gerekçe: core/orientation.dart). runApp'ten önce: ilk kare de dikey.
  unawaited(lockPortrait());
  // 2.8 — içeriksiz hata sayacı: varsayılan KAPALI; demo modda transport yok (gönderim yok).
  final diagnostics = DiagnosticsReporter(
    preference: SecureStorageDiagnosticsPreference(),
    transport: const AppSessionFactory(AppConfig.fromEnvironment).buildDiagnosticsTransport(),
  );
  installErrorCapture(reporter: diagnostics);
  unawaited(diagnostics.load());
  diagnostics.attachToLifecycle(); // süreç ömrü boyunca; sökülmez
  runApp(TokenGateApp(diagnostics: diagnostics));
}
