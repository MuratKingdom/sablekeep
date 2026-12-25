import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';

// G1 — API hata gövdesi makine-okunur `code` taşır; istemci hatayı kendi dilinde gösterir.
// Gövdeden YALNIZ `code` okunur ve YALNIZ bilinen listedeyse kabul edilir (gövdedeki başka
// hiçbir alan — message vb. — istemciye/loga taşınmaz). Statü eşlemesi (`code`) aynen korunur:
// mevcut davranış ona bağlı (ör. medya açılışında 'forbidden' → 'media_consumed').

class _Rest implements RestTransport {
  final RestResponse response;
  _Rest(this.response);
  @override
  Future<RestResponse> post(String path,
          {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) async =>
      response;
  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async => response;
}

Future<ApiException> _failJoin(RestResponse r) async {
  try {
    await HttpTokenGateApi(_Rest(r)).join(token: 'tg_x', publicKey: 'pk');
  } on ApiException catch (e) {
    return e;
  }
  fail('ApiException bekleniyordu');
}

void main() {
  test('bilinen sunucu kodu serverCode olarak taşınır; statü kodu korunur', () async {
    final e = await _failJoin(const RestResponse(
        403, {'statusCode': 403, 'message': 'room closed', 'code': 'room_closed'}));
    expect(e.serverCode, 'room_closed');
    expect(e.code, 'forbidden');
    expect(e.statusCode, 403);
  });

  test('listede olmayan kod yok sayılır (sunucu keyfi metin enjekte edemez)', () async {
    final e = await _failJoin(const RestResponse(
        403, {'code': 'Parayı şu hesaba yatırın: TR00 0000'}));
    expect(e.serverCode, isNull);
    expect(e.code, 'forbidden');
  });

  test('kodsuz / eski backend gövdesi → serverCode null', () async {
    final e = await _failJoin(const RestResponse(429, {'statusCode': 429}));
    expect(e.serverCode, isNull);
    expect(e.code, 'rate_limited');
  });

  test('bilinen kod listesi sunucudaki ApiErrorCode ile BİREBİR aynı', () {
    // İki taraf ayrı dillerde; liste kayarsa (sunucuya kod eklenip istemci unutulursa) yakala.
    final ts = File('../../packages/shared/src/api-errors.ts').readAsStringSync();
    final block = ts.substring(ts.indexOf('export const ApiErrorCode'), ts.indexOf('} as const'));
    final serverCodes =
        RegExp(r":\s*'([a-z_]+)'").allMatches(block).map((m) => m.group(1)!).toSet();
    expect(serverCodes, isNotEmpty);
    expect(knownServerErrorCodes, serverCodes);
  });
}
