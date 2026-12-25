import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/links/external_links.dart';

// Harici köprü: https sayfaları + (Play UGC raporu için) e-posta taslağı. Native taraf
// YALNIZ izin verilen şemayı açar; Dart tarafı da aynı kuralı önceden uygular.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('tokengate/links');
  late List<MethodCall> calls;
  Object? reply;

  setUp(() {
    calls = [];
    reply = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final r = reply;
      if (r is PlatformException) throw r;
      return r;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('composeEmail: mailto URI native\'e aynen gider', () async {
    final uri = Uri.parse('mailto:abuse@sablekeep.com?subject=a%20b&body=c%0D%0Ad');
    expect(await ExternalLinks().composeEmail(uri), isTrue);
    expect(calls.single.method, 'composeEmail');
    expect(calls.single.arguments, {'uri': uri.toString()});
  });

  test('composeEmail: mailto dışı şema native\'e HİÇ gitmez', () async {
    expect(await ExternalLinks().composeEmail(Uri.parse('https://evil.example')), isFalse);
    expect(await ExternalLinks().composeEmail(Uri.parse('intent://x')), isFalse);
    expect(calls, isEmpty);
  });

  test('composeEmail: e-posta uygulaması yok (false) / kanal hatası → false', () async {
    reply = false;
    expect(await ExternalLinks().composeEmail(Uri.parse('mailto:a@b.c')), isFalse);
    reply = PlatformException(code: 'x');
    expect(await ExternalLinks().composeEmail(Uri.parse('mailto:a@b.c')), isFalse);
  });

  test('open: yalnız https', () async {
    expect(await ExternalLinks().open('http://x.example'), isFalse);
    expect(calls, isEmpty);
    expect(await ExternalLinks().open('https://sablekeep.com/terms'), isTrue);
    expect(calls.single.method, 'openUrl');
  });
}
