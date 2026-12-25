import 'dart:convert';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/self_key_store.dart';

/// Bellekte tutan sahte güvenli depo.
class FakeSelfKeyPersistence implements SelfKeyPersistence {
  String? blob;
  int writes = 0;
  @override
  Future<String?> read() async => blob;
  @override
  Future<void> write(String value) async {
    blob = value;
    writes++;
  }
}

/// Okuma/yazma hatası veren sahte depo (Keystore bozulması, kilitli cihaz vb.).
class ThrowingSelfKeyPersistence implements SelfKeyPersistence {
  ThrowingSelfKeyPersistence(this.readError, {this.writeError});
  final Object? readError;
  final Object? writeError;
  int writes = 0;
  @override
  Future<String?> read() async {
    final e = readError;
    if (e != null) throw e;
    return null;
  }

  @override
  Future<void> write(String value) async {
    writes++;
    final e = writeError;
    if (e != null) throw e;
  }
}

void main() {
  test('ikinci açılışta AYNI kimlik döner — oturumlar arası süreklilik', () async {
    final p = FakeSelfKeyPersistence();
    final first = await SelfKeyStore(p).loadOrCreate();
    final second = await SelfKeyStore(p).loadOrCreate();

    expect(second.identitySignPub, first.identitySignPub);
    expect(second.identityPub, first.identityPub);
    expect(p.writes, 1, reason: 'ikinci açılışta yeniden yazılmamalı');
  });

  test('ephemeral anahtar her açılışta YENİ — ileri gizlilik korunur', () async {
    final p = FakeSelfKeyPersistence();
    final first = await SelfKeyStore(p).loadOrCreate();
    final second = await SelfKeyStore(p).loadOrCreate();

    expect(second.eph.publicKey, isNot(first.eph.publicKey));
  });

  test('boş depoda üretir ve BİR KEZ yazar', () async {
    final p = FakeSelfKeyPersistence();
    expect(p.blob, isNull);
    final keys = await SelfKeyStore(p).loadOrCreate();
    expect(p.writes, 1);
    expect(keys.identitySignPub, isNotEmpty);
  });

  test('bozuk kayıt İLK KURULUM SAYILMAZ: hata fırlatır, ÜZERİNE YAZMAZ', () async {
    for (final garbage in [
      'bu json degil',
      '{"v":1,"idSeed":"kisa","signSeed":"kisa"}',
      '{"v":99,"idSeed":"x","signSeed":"y"}',
      '[1,2,3]',
    ]) {
      final p = FakeSelfKeyPersistence()..blob = garbage;
      await expectLater(
        SelfKeyStore(p).loadOrCreate(),
        throwsA(isA<SelfKeyStoreException>()
            .having((e) => e.kind, 'kind', SelfKeyFailure.corrupt)),
        reason: garbage,
      );
      expect(p.writes, 0, reason: 'mevcut (bozuk) kimlik kendiliğinden değiştirilmemeli');
      expect(p.blob, garbage);
    }
  });

  test('depo OKUMA hatası (PlatformException vb.) → hata; yeni kimlik YAZILMAZ', () async {
    final p = ThrowingSelfKeyPersistence(PlatformException(code: 'keystore'));
    await expectLater(
      SelfKeyStore(p).loadOrCreate(),
      throwsA(isA<SelfKeyStoreException>()
          .having((e) => e.kind, 'kind', SelfKeyFailure.readFailed)),
    );
    expect(p.writes, 0);
  });

  test('ilk kurulumda YAZMA hatası → hata (kalıcı olmayan kimlikle sessizce devam edilmez)',
      () async {
    final p = ThrowingSelfKeyPersistence(null, writeError: Exception('disk'));
    await expectLater(
      SelfKeyStore(p).loadOrCreate(),
      throwsA(isA<SelfKeyStoreException>()
          .having((e) => e.kind, 'kind', SelfKeyFailure.writeFailed)),
    );
  });

  test('hata mesajı içerik sızdırmaz (kayıt/tohum toString içinde yok)', () async {
    final p = FakeSelfKeyPersistence()..blob = 'GIZLI-KAYIT-ICERIGI';
    try {
      await SelfKeyStore(p).loadOrCreate();
      fail('hata bekleniyordu');
    } on SelfKeyStoreException catch (e) {
      expect(e.toString(), isNot(contains('GIZLI')));
    }
  });

  test('AÇIK sıfırlama: yeni kimlik üretilir ve yazılır (bozuk kaydın yerine)', () async {
    final p = FakeSelfKeyPersistence()..blob = 'bozuk';
    final keys = await SelfKeyStore(p).resetWithNewIdentity();
    expect(p.writes, 1);
    expect(keys.identitySignPub, isNotEmpty);
    // Artık normal açılış aynı yeni kimliği döner.
    final again = await SelfKeyStore(p).loadOrCreate();
    expect(again.identitySignPub, keys.identitySignPub);
  });

  test('AÇIK sıfırlama mevcut SAĞLAM kimliği de değiştirir (yalnız kullanıcı isterse)',
      () async {
    final p = FakeSelfKeyPersistence();
    final first = await SelfKeyStore(p).loadOrCreate();
    final reset = await SelfKeyStore(p).resetWithNewIdentity();
    expect(reset.identitySignPub, isNot(first.identitySignPub));
  });

  test('depoya yalnız tohumlar yazılır; ephemeral private ASLA', () async {
    final p = FakeSelfKeyPersistence();
    final keys = await SelfKeyStore(p).loadOrCreate();
    final decoded = jsonDecode(p.blob!) as Map<String, dynamic>;
    expect(decoded.keys.toSet(), {'v', 'idSeed', 'signSeed'});
    expect(p.blob, isNot(contains(keys.eph.publicKey)));
  });

  test('iki ayrı cihaz (ayrı depo) FARKLI kimlik üretir', () async {
    final a = await SelfKeyStore(FakeSelfKeyPersistence()).loadOrCreate();
    final b = await SelfKeyStore(FakeSelfKeyPersistence()).loadOrCreate();
    expect(a.identitySignPub, isNot(b.identitySignPub));
  });
}
