import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/app.dart' show friendlyError;
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart' show knownServerErrorCodes;
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// G1 — sunucu hata kodu kullanıcının dilinde anlamlı bir mesaja eşlenir.
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final tr = lookupAppLocalizations(const Locale('tr'));

  test('katılım akışının sunucu kodları özgül mesaja eşlenir (genel hata DEĞİL)', () {
    for (final code in [
      'room_closed', 'room_full', 'room_not_found', 'waiting_list_full', 'token_invalid',
      'candidate_expired', 'rate_limited', 'auth_invalid_session', 'media_quota_exceeded',
    ]) {
      expect(friendlyError(en, code), isNot(en.errorGeneric), reason: code);
      expect(friendlyError(tr, code), isNot(tr.errorGeneric), reason: code);
    }
  });

  test('bekleme listesi dolu ↔ oda kapalı ayrımı kullanıcıya yansır', () {
    expect(friendlyError(en, 'waiting_list_full'), en.errorWaitingListFull);
    expect(friendlyError(en, 'room_closed'), en.errorRoomClosed);
    expect(friendlyError(tr, 'room_full'), 'Bu oda dolu.');
  });

  test('her bilinen sunucu kodu için bir mesaj üretilir (çökme yok)', () {
    for (final code in knownServerErrorCodes) {
      expect(friendlyError(en, code), isNotEmpty);
    }
  });

  test('ağ hatası (network) kendi yerelleştirilmiş mesajına eşlenir', () {
    expect(friendlyError(en, 'network'), en.errorNetwork);
    expect(friendlyError(tr, 'network'), tr.errorNetwork);
    expect(en.errorNetwork, isNot(en.errorGeneric));
    expect(en.errorNetwork.toLowerCase(), contains('connection'));
    expect(tr.errorNetwork.toLowerCase(), contains('bağlantı'));
  });

  test('zaman aşımı (timeout) sunucuya ulaşılamadı mesajına eşlenir', () {
    expect(friendlyError(en, 'timeout'), en.errorServer);
    expect(friendlyError(tr, 'timeout'), tr.errorServer);
  });
}
