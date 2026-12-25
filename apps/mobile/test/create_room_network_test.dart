import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/features/rooms/create_room_screen.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Oda oluşturma çevrimdışıyken: buton kilitli KALMAZ (_busy sıfırlanır), dost bir
// hata görünür ve "Tekrar dene" aynı isteği yeniden dener.

/// İlk [failures] createRoom çağrısında [error] fırlatan, sonra başarılı olan sahte API.
class _FlakyApi extends MockTokenGateApi {
  _FlakyApi(this.error);
  final Object error;
  int failures = 1;
  int calls = 0;

  @override
  Future<CreateRoomResult> createRoom({
    required String mode,
    required String ownerPublicKey,
    required int maxMembers,
  }) async {
    calls++;
    if (failures > 0) {
      failures--;
      throw error;
    }
    return super.createRoom(mode: mode, ownerPublicKey: ownerPublicKey, maxMembers: maxMembers);
  }
}

final _en = lookupAppLocalizations(const Locale('en'));

Widget _host(TokenGateApi api, {void Function(CreateRoomResult, RoomPolicySelection)? onCreated}) =>
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: CreateRoomScreen(
        api: api,
        ownerPublicKey: () async => 'pk',
        onCreated: onCreated,
      ),
    );

void main() {
  testWidgets('ağ hatası → busy sıfırlanır, dost mesaj + Tekrar dene görünür', (tester) async {
    final api = _FlakyApi(ApiException(0, 'network'));
    await tester.pumpWidget(_host(api));
    await tester.tap(find.byKey(const Key('create_button')));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing,
        reason: 'hata sonrası yükleniyor durumunda takılı kalmamalı');
    expect(find.byKey(const Key('create_error')), findsOneWidget);
    expect(find.text(_en.errorNetwork), findsOneWidget);
    expect(find.byKey(const Key('create_retry')), findsOneWidget);
    expect(find.byKey(const Key('create_button')), findsOneWidget);
  });

  testWidgets('Tekrar dene → istek yeniden gider ve başarıda onCreated çağrılır',
      (tester) async {
    final api = _FlakyApi(ApiException(0, 'network'));
    CreateRoomResult? created;
    await tester.pumpWidget(_host(api, onCreated: (r, _) => created = r));
    await tester.tap(find.byKey(const Key('create_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_retry')));
    await tester.pumpAndSettle();

    expect(api.calls, 2);
    expect(created, isNotNull);
    expect(find.byKey(const Key('create_error')), findsNothing);
  });

  testWidgets('ApiException olmayan beklenmeyen hata da yakalanır (genel mesaj)', (tester) async {
    final api = _FlakyApi(StateError('boom'));
    await tester.pumpWidget(_host(api));
    await tester.tap(find.byKey(const Key('create_button')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(_en.errorGeneric), findsOneWidget);
  });

  testWidgets('kimlik anahtarı alınamazsa da busy sıfırlanır', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: CreateRoomScreen(
        api: MockTokenGateApi(),
        ownerPublicKey: () async => throw StateError('no key'),
      ),
    ));
    await tester.tap(find.byKey(const Key('create_button')));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const Key('create_error')), findsOneWidget);
  });
}
