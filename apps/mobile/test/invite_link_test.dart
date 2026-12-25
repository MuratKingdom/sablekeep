import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/deeplink/deep_link.dart';
import 'package:tokengate_mobile/core/share/share_sheet.dart';

// Paylaşılabilir davet linki. `sablekeep://` şeması WhatsApp/SMS/e-postada tıklanabilir
// görünmez; davet `https://join.<alan>/#t=<kod>` olarak paylaşılır:
//  - Kod URL PARÇASINDA (#): tarayıcı onu sunucuya HİÇ göndermez.
//  - Uygulama kuruluysa Android App Links doğrudan uygulamayı açar.
//  - Değilse statik sayfa "uygulamada aç / indir" ve kodu gösterir.

final _code = 'tg_${'a' * 64}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('buildInviteLink', () {
    test('https + kod URL parçasında', () {
      final link = buildInviteLink(_code, base: 'https://join.sablekeep.com');
      expect(link, 'https://join.sablekeep.com/#t=$_code');
      final uri = Uri.parse(link);
      expect(uri.scheme, 'https');
      expect(uri.query, isEmpty, reason: 'kod sorgu dizesine konursa sunucuya gider');
      expect(uri.path.contains('tg_'), isFalse);
    });

    test('üretilen link yeniden ayrıştırılınca aynı kod çıkar', () {
      final link = buildInviteLink(_code, base: 'https://join.sablekeep.com');
      expect(parseJoinToken(link, inviteHosts: {'join.sablekeep.com'}), _code);
    });

    test('base sonundaki / tekrarlanmaz', () {
      expect(buildInviteLink(_code, base: 'https://join.sablekeep.com/'),
          'https://join.sablekeep.com/#t=$_code');
    });
  });

  group('parseJoinToken — https davet linki', () {
    const hosts = {'join.sablekeep.com'};

    test('izinli host + parça → kod', () {
      expect(parseJoinToken('https://join.sablekeep.com/#t=$_code', inviteHosts: hosts), _code);
      expect(parseJoinToken('https://join.sablekeep.com#t=$_code', inviteHosts: hosts), _code);
    });

    test('bilinmeyen host REDDEDİLİR (oltalama linki uygulamaya kod sokamaz)', () {
      expect(parseJoinToken('https://join.sablekeep.com.evil.io/#t=$_code', inviteHosts: hosts), isNull);
      expect(parseJoinToken('https://evil.com/#t=$_code', inviteHosts: hosts), isNull);
    });

    test('http (şifresiz) reddedilir', () {
      expect(parseJoinToken('http://join.sablekeep.com/#t=$_code', inviteHosts: hosts), isNull);
    });

    test('kod sorgu dizesindeyse kabul edilmez (yalnız parça sözleşmesi)', () {
      expect(parseJoinToken('https://join.sablekeep.com/?t=$_code', inviteHosts: hosts), isNull);
    });

    test('bozuk kod reddedilir', () {
      expect(parseJoinToken('https://join.sablekeep.com/#t=tg_short', inviteHosts: hosts), isNull);
      expect(parseJoinToken('https://join.sablekeep.com/#t=NOPE', inviteHosts: hosts), isNull);
    });

    test('eski sablekeep:// linkleri çalışmaya devam eder', () {
      expect(parseJoinToken('sablekeep://join?t=$_code', inviteHosts: hosts), _code);
    });
  });

  group('ShareSheet', () {
    const channel = MethodChannel('tokengate/share_test');
    late List<MethodCall> calls;

    setUp(() {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
    });

    test('metni native paylaşım sayfasına iletir', () async {
      final ok = await ShareSheet(channel: channel).shareText('davet', subject: 'Sablekeep');
      expect(ok, isTrue);
      expect(calls.single.method, 'shareText');
      expect(calls.single.arguments, {'text': 'davet', 'subject': 'Sablekeep'});
    });

    test('native kanal yoksa false döner (çağıran panoya kopyalamaya düşer)', () async {
      final ok = await ShareSheet(channel: const MethodChannel('tokengate/share_yok'))
          .shareText('davet');
      expect(ok, isFalse);
    });
  });
}
