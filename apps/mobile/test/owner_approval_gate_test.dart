import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ONAY KAPISI (CONTRACT-APPROVAL-GATE)
//
// Davet token'ı BİLEREK tek başına yeterli değildir: "Token sadece WAITING ROOM bileti;
// chat erişimi vermez (approval ayrı)" (api/token.service.ts). Onay ikinci kapıdır.
//
// Bir dönem owner tarafı bekleyen HERKESİ otomatik onaylıyordu. Bu, iki kapıyı tek kapıya
// indiriyordu: sızmış bir davet (iletilen link, QR ekran görüntüsü) hiçbir insan kontrolü
// olmadan E2EE odaya düşüyordu. Üstelik lobi ekranı owner'a "siz onayladığınızda" diyordu —
// UI gerçeği yansıtmıyordu.
//
// Bu dosya o davranışın GERİ GELMEMESİNİ çivller.
// ─────────────────────────────────────────────────────────────────────────────

/// Yalnız lobi uçlarını gerçekleyen fake; gerisi bu testte kullanılmaz.
class _LobbyApi implements TokenGateApi {
  _LobbyApi({this.candidates = const [WaitingCandidate('cand-1', 'Z3Vlc3RQaw==')]});

  List<WaitingCandidate> candidates;
  int approveCalls = 0;
  int rejectCalls = 0;
  final List<String> approvedIds = [];
  final List<String> rejectedIds = [];

  @override
  Future<List<WaitingCandidate>> listWaiting({
    required String roomId,
    required String memberJwt,
  }) async =>
      candidates;

  @override
  Future<ApproveResult> approve({
    required String roomId,
    required String candidateId,
    required String memberJwt,
  }) async {
    approveCalls++;
    approvedIds.add(candidateId);
    candidates = candidates.where((c) => c.candidateId != candidateId).toList();
    return const ApproveResult(
      memberId: 'm1',
      roomId: 'room-1',
      role: 'participant',
      memberJwt: 'guest.jwt',
      roomState: 'active',
    );
  }

  @override
  Future<void> reject({
    required String roomId,
    required String candidateId,
    required String memberJwt,
  }) async {
    rejectCalls++;
    rejectedIds.add(candidateId);
    candidates = candidates.where((c) => c.candidateId != candidateId).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Hiçbir şey yapmayan WS taşıması — bu testte bağlantı davranışı ölçülmüyor.
class _SilentWs implements WsTransport {
  final _ctrl = StreamController<String>.broadcast();
  @override
  Stream<String> get incoming => _ctrl.stream;
  @override
  void send(String frame) {}
  @override
  Future<void> close() async => _ctrl.close();
}

SessionController _owner(_LobbyApi api, SelfKeys self) => SessionController(
      api: api,
      self: self,
      role: 'owner',
      socketFactory: () => RealTokenGateSocket(_SilentWs()),
      pollInterval: const Duration(milliseconds: 10),
      now: () => 1700,
    );

Future<void> _pump([int turns = 8]) async {
  for (var i = 0; i < turns; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 12));
  }
}

void main() {
  // SessionController.connect → CaptureGuard native kanalını bağlar; binding şart.
  TestWidgetsFlutterBinding.ensureInitialized();

  late SelfKeys self;

  setUpAll(() async {
    self = await SelfKeys.generate();
  });

  test('OTOMATİK ONAY YOK: aday lobide bekler, approve KENDİLİĞİNDEN çağrılmaz', () async {
    final api = _LobbyApi();
    final owner = _owner(api, self);

    await owner.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
    await _pump();

    expect(api.approveCalls, 0, reason: 'owner kullanıcı onaylamadan approve çağrıldı');
    expect(owner.pendingCandidates.map((c) => c.candidateId), ['cand-1']);

    owner.dispose();
  });

  test('owner onaylayınca approve TAM OLARAK bir kez ve doğru aday için çağrılır', () async {
    final api = _LobbyApi();
    final owner = _owner(api, self);

    await owner.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
    await _pump();

    final ok = await owner.approveCandidate('cand-1');

    expect(ok, isTrue);
    expect(api.approveCalls, 1);
    expect(api.approvedIds, ['cand-1']);
    // Karar verilen aday listeden düşer — owner'a tekrar sorulmaz.
    expect(owner.pendingCandidates, isEmpty);

    await _pump();
    expect(api.approveCalls, 1, reason: 'poll turu kararı tekrar uyguladı');

    owner.dispose();
  });

  test('owner reddedince reject çağrılır ve aday listeden düşer', () async {
    final api = _LobbyApi();
    final owner = _owner(api, self);

    await owner.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
    await _pump();

    final ok = await owner.rejectCandidate('cand-1');

    expect(ok, isTrue);
    expect(api.rejectCalls, 1);
    expect(api.rejectedIds, ['cand-1']);
    expect(api.approveCalls, 0, reason: 'reddedilen aday onaylanmış olamaz');
    expect(owner.pendingCandidates, isEmpty);

    await _pump();
    expect(owner.pendingCandidates, isEmpty, reason: 'reddedilen aday geri geldi');

    owner.dispose();
  });

  test('birden çok aday: yalnız seçilen onaylanır, diğeri lobide kalır', () async {
    final api = _LobbyApi(candidates: const [
      WaitingCandidate('cand-1', 'Z3Vlc3RQaw=='),
      WaitingCandidate('cand-2', 'b3RoZXJQaw=='),
    ]);
    final owner = _owner(api, self);

    await owner.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
    await _pump();
    expect(owner.pendingCandidates.length, 2);

    await owner.approveCandidate('cand-2');

    expect(api.approvedIds, ['cand-2']);
    expect(owner.pendingCandidates.map((c) => c.candidateId), ['cand-1']);

    owner.dispose();
  });
}
