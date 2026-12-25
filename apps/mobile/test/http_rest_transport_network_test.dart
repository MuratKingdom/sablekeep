import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tokengate_mobile/core/api/http_rest_transport.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';

// Ağ katmanı hataları (çevrimdışı, DNS, TLS, istemci) içeriksiz ApiException'a
// çevrilir: çağıranlar tek bir hata tipini ele alır, ham istisna UI'ya sızmaz.
void main() {
  HttpRestTransport transportThrowing(Object error) => HttpRestTransport(
        'https://api.example.test',
        client: MockClient((_) async => throw error),
      );

  Future<ApiException> expectApiError(Future<Object?> f) async {
    try {
      await f;
    } on ApiException catch (e) {
      return e;
    }
    fail('ApiException bekleniyordu');
  }

  group('ağ hataları → ApiException(0, network)', () {
    final cases = <String, Object>{
      'SocketException (çevrimdışı)': const SocketException('offline'),
      'ClientException': http.ClientException('connection closed'),
      'HandshakeException (TLS/pin)': const HandshakeException('bad cert'),
      'HttpException': const HttpException('broken'),
    };
    cases.forEach((name, error) {
      test('POST: $name', () async {
        final e = await expectApiError(transportThrowing(error).post('/rooms'));
        expect(e.statusCode, 0);
        expect(e.code, 'network');
      });
      test('GET: $name', () async {
        final e = await expectApiError(transportThrowing(error).get('/rooms/x/waiting'));
        expect(e.statusCode, 0);
        expect(e.code, 'network');
      });
    });
  });

  test('zaman aşımı → ApiException(0, timeout) (tüm çağıranlarda tek tip)', () async {
    final t = HttpRestTransport(
      'https://api.example.test',
      client: MockClient((_) => Completer<http.Response>().future),
      timeout: const Duration(milliseconds: 10),
    );
    final e = await expectApiError(t.post('/rooms'));
    expect(e.statusCode, 0);
    expect(e.code, 'timeout');
  });

  test('HttpTokenGateApi üzerinden de network kodu korunur (createRoom)', () async {
    final api = HttpTokenGateApi(transportThrowing(const SocketException('offline')));
    final e = await expectApiError(
        api.createRoom(mode: 'zero_trace', ownerPublicKey: 'pk', maxMembers: 2));
    expect(e.code, 'network');
  });

  test('normal yanıt etkilenmez', () async {
    final t = HttpRestTransport(
      'https://api.example.test',
      client: MockClient((_) async => http.Response('{"ok":true}', 200)),
    );
    final r = await t.get('/x');
    expect(r.statusCode, 200);
    expect(r.body['ok'], true);
  });
}
