# mobile (Flutter) — ayrı tooling
Capture guard'ın native kısmı burada (platform channel):
- Android: FLAG_SECURE, HIDE_OVERLAY_WINDOWS, recents preview gizleme
- iOS: UIScreen.isCaptured + capturedDidChangeNotification, black overlay, switcher blur
Detay: docs/MOBILE_SECURITY_GUARD.md. pnpm workspace dışıdır.
