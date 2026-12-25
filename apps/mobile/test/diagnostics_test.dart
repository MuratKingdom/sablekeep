import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/app_version.dart';
import 'package:tokengate_mobile/core/error_capture.dart';

// 2.8 — OPSİYONEL, varsayılan KAPALI içeriksiz hata sayacı. Sunucu sözleşmesi:
// apps/api/src/modules/diagnostics/dto.ts → {appVersion, platform:'android', counts}
// (forbidNonWhitelisted: başka alan 400). counts: 1..20 anahtar, ^[A-Za-z_][A-Za-z0-9_]{0,63}$,
// değerler 1..1000.

class _RecordingTransport implements RestTransport {
  final posts = <(String, Map<String, dynamic>)>[];
  int status = 204;
  Object? throwOnPost;

  @override
  Future<RestResponse> post(String path,
      {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) async {
    final t = throwOnPost;
    if (t != null) throw t;
    posts.add((path, body));
    return RestResponse(status, const {});
  }

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async =>
      throw UnimplementedError();
}

class _FormatError implements Exception {}

void main() {
  group('buildDiagnosticsPayload', () {
    test('yalnız appVersion / platform / counts — başka alan YOK', () {
      final p = buildDiagnosticsPayload(appVersion: '1.0.0+18', counts: {'StateError': 2})!;
      expect(p.keys.toSet(), {'appVersion', 'platform', 'counts'});
      expect(p['appVersion'], '1.0.0+18');
      expect(p['platform'], 'android');
      expect(p['counts'], {'StateError': 2});
    });

    test('sayılar 1..1000 aralığına kırpılır; 0/negatif düşer', () {
      final p = buildDiagnosticsPayload(
          appVersion: '1.0.0', counts: {'A': 5000, 'B': 0, 'C': -3, 'D': 7})!;
      expect(p['counts'], {'A': 1000, 'D': 7});
    });

    test('en çok 20 tür (en sık olanlar kalır)', () {
      final counts = {for (var i = 0; i < 30; i++) 'E$i': i + 1};
      final c = buildDiagnosticsPayload(appVersion: '1.0.0', counts: counts)!['counts']
          as Map<String, int>;
      expect(c.length, 20);
      expect(c.containsKey('E29'), isTrue);
      expect(c.containsKey('E0'), isFalse);
    });

    test('desene uymayan tür adı temizlenir, temizlenemeyen düşer', () {
      expect(sanitizeErrorType('List<int>'), 'List');
      expect(sanitizeErrorType('_TypeError'), '_TypeError');
      expect(sanitizeErrorType('9Lives'), '_9Lives');
      expect(sanitizeErrorType('a.b c'), 'a_b_c');
      expect(sanitizeErrorType('X' * 100)!.length, 64);
      expect(sanitizeErrorType('<>'), isNull);
      for (final s in ['List<int>', '_TypeError', '9Lives', 'a.b c', 'X' * 100]) {
        expect(RegExp(r'^[A-Za-z_][A-Za-z0-9_]{0,63}$').hasMatch(sanitizeErrorType(s)!), isTrue);
      }
    });

    test('boş sayaç ya da geçersiz sürüm → gönderilecek bir şey yok', () {
      expect(buildDiagnosticsPayload(appVersion: '1.0.0', counts: {}), isNull);
      expect(buildDiagnosticsPayload(appVersion: 'dev build', counts: {'A': 1}), isNull);
    });

    test('kAppVersion sunucu desenine uyar', () {
      expect(kAppVersion, '1.0.0');
      expect(buildDiagnosticsPayload(appVersion: kAppVersion, counts: {'A': 1}), isNotNull);
    });
  });

  group('DiagnosticsReporter', () {
    late _RecordingTransport transport;
    late InMemoryDiagnosticsPreference pref;
    var now = DateTime.utc(2026, 10, 6, 12);

    DiagnosticsReporter make({bool withTransport = true}) => DiagnosticsReporter(
          preference: pref,
          transport: withTransport ? transport : null,
          appVersion: '1.0.0',
          now: () => now,
        );

    setUp(() {
      transport = _RecordingTransport();
      pref = InMemoryDiagnosticsPreference();
      now = DateTime.utc(2026, 10, 6, 12);
    });

    test('varsayılan KAPALI: hata sayılmaz, hiçbir şey gönderilmez', () async {
      final r = make();
      await r.load();
      expect(r.enabled, isFalse);
      r.record(StateError('token=tg_secret'));
      expect(r.pendingCounts, isEmpty);
      expect(await r.flush(), isFalse);
      expect(transport.posts, isEmpty);
    });

    test('AÇIK: yalnız tür adı sayılır ve /diagnostics/errors\'a gider', () async {
      final r = make();
      await r.setEnabled(true);
      expect(await pref.read(), isTrue);
      r.record(StateError('token=tg_secret'));
      r.record(StateError('room=r-1'));
      r.record(_FormatError());
      expect(r.pendingCounts, {'StateError': 2, '_FormatError': 1});
      expect(await r.flush(), isTrue);
      final (path, body) = transport.posts.single;
      expect(path, '/diagnostics/errors');
      expect(body, {
        'appVersion': '1.0.0',
        'platform': 'android',
        'counts': {'StateError': 2, '_FormatError': 1},
      });
      expect(body.toString().contains('tg_secret'), isFalse);
      expect(r.pendingCounts, isEmpty);
    });

    test('saatte en fazla bir gönderim', () async {
      final r = make();
      await r.setEnabled(true);
      r.record(StateError('x'));
      expect(await r.flush(), isTrue);
      r.record(StateError('y'));
      now = now.add(const Duration(minutes: 59));
      expect(await r.flush(), isFalse);
      now = now.add(const Duration(minutes: 2));
      expect(await r.flush(), isTrue);
      expect(transport.posts.length, 2);
    });

    test('kapatmak bekleyen sayaçları siler ve kaydeder', () async {
      final r = make();
      await r.setEnabled(true);
      r.record(StateError('x'));
      await r.setEnabled(false);
      expect(r.pendingCounts, isEmpty);
      expect(await pref.read(), isFalse);
      expect(await r.flush(), isFalse);
      expect(transport.posts, isEmpty);
    });

    test('demo modda (transport yok) gönderim YOK', () async {
      final r = make(withTransport: false);
      await r.setEnabled(true);
      r.record(StateError('x'));
      expect(await r.flush(), isFalse);
    });

    test('ağ hatası: sayaçlar korunur, sonraki saatte yeniden denenir', () async {
      final r = make();
      await r.setEnabled(true);
      r.record(StateError('x'));
      transport.throwOnPost = ApiException(0, 'network');
      expect(await r.flush(), isFalse);
      expect(r.pendingCounts, {'StateError': 1});
      transport.throwOnPost = null;
      now = now.add(const Duration(hours: 1, minutes: 1));
      expect(await r.flush(), isTrue);
    });

    test('sunucu 400 (sözleşme reddi) → sayaçlar atılır, döngü yok', () async {
      final r = make();
      await r.setEnabled(true);
      r.record(StateError('x'));
      transport.status = 400;
      expect(await r.flush(), isFalse);
      expect(r.pendingCounts, isEmpty);
    });

    test('kayıtlı tercih yüklenir', () async {
      await pref.write(true);
      final r = make();
      await r.load();
      expect(r.enabled, isTrue);
    });
  });
}
