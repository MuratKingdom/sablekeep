// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTagline => 'Özel, uçtan uca şifreli odalar';

  @override
  String get homeSectionSession => 'Güvenli oturum';

  @override
  String get homeCreateTitle => 'Özel oda oluştur';

  @override
  String get homeCreateSubtitle =>
      'Uçtan uca şifreli bir oda açın. Kaç kişinin katılacağını siz seçersiniz; paylaşmanız için bir davet kodu oluşturulur.';

  @override
  String get homeJoinTitle => 'Davet koduyla katıl';

  @override
  String get homeJoinSubtitle =>
      'Oda sahibinin sizinle paylaştığı davet kodunu girin.';

  @override
  String get homeHonestyNote =>
      'Sunucu içerik göremez: mesajlar cihazda şifrelenir, oda kapanınca uygulamanın kontrol ettiği veriler temizlenir.';

  @override
  String get commonCancel => 'Vazgeç';

  @override
  String get commonBackHome => 'Ana sayfaya dön';

  @override
  String get commonSafetyNumber => 'Güvenlik numarası';

  @override
  String get commonPendingApprovals => 'Onay bekleyenler';

  @override
  String get commonRoomCreated => 'Oda oluşturuldu';

  @override
  String commonMemberLabel(String id) {
    return 'Üye $id';
  }

  @override
  String get badgeLocalPilot => 'LOCAL PILOT · production değil';

  @override
  String badgeLive(String host) {
    return 'CANLI · $host';
  }

  @override
  String get badgeDemo => 'DEMO MODU · backend bağlı değil';

  @override
  String get closeRoomTitle => 'Oda kapatılsın mı?';

  @override
  String get closeRoomBody =>
      'Oda herkes için kapanır ve odaya ait veriler sunucudan silinir. Bu işlem geri alınamaz.';

  @override
  String get closeRoomButton => 'Odayı kapat';

  @override
  String get sessionTitle => 'Oturum';

  @override
  String get sessionErrorNote =>
      'Özel odalarda oturumlar kalıcı değildir; içerik saklanmaz.';

  @override
  String get errorInvalidToken =>
      'Bu davet kodu geçersiz, kullanılmış veya iptal edilmiş. Oda sahibinden yeni bir davet isteyin.';

  @override
  String get errorAuthFailed => 'Oturum doğrulanamadı. Lütfen tekrar deneyin.';

  @override
  String get errorRateLimited =>
      'Çok fazla deneme. Kısa bir süre sonra tekrar deneyin.';

  @override
  String get errorServer => 'Sunucuya ulaşılamadı. Bağlantınızı kontrol edin.';

  @override
  String get errorConnectionLost =>
      'Bağlantı koptu. Özel odalar mesajları sonraya saklamaz; yeni bir oturum başlatın.';

  @override
  String get errorPeerOffline =>
      'Karşı taraf çevrimdışı. Mesaj saklanmaz; tekrar deneyin.';

  @override
  String get errorKeyExchangeFailed =>
      'Güvenli bağlantı kurulamadı. Yeni bir oturum başlatın.';

  @override
  String get errorRoomClosed => 'Oda kapatıldı.';

  @override
  String get errorGeneric => 'Bir sorun oluştu. Lütfen tekrar deneyin.';

  @override
  String get errorWidgetMessage =>
      'Bu ekran gösterilemedi. Geri dönüp tekrar deneyin.';

  @override
  String get errorWaitingListFull =>
      'Bu odanın bekleme listesi dolu. Daha sonra deneyin veya oda sahibine haber verin.';

  @override
  String get errorRoomFull => 'Bu oda dolu.';

  @override
  String get errorRoomNotFound => 'Bu oda artık yok.';

  @override
  String get errorMediaQuota =>
      'Bu oda medya sınırına ulaştı. Eski medyaların süresinin dolmasını bekleyin.';

  @override
  String get notifyCallChannelName => 'Gelen çağrı';

  @override
  String get notifyCallChannelDescription =>
      'Uygulama arka plandayken gelen çağrı uyarısı';

  @override
  String get notifyMessageChannelName => 'Yeni mesaj';

  @override
  String get notifyMessageChannelDescription =>
      'Uygulama arka plandayken yeni mesaj uyarısı';

  @override
  String get notifyNewMessage => 'Yeni bir mesaj var';

  @override
  String get notifyKeepAlive => 'Güvenli oturum açık';

  @override
  String get notifyKeepAliveChannel => 'Oturum';

  @override
  String get lobbyTitleOwner => 'Odanız hazır';

  @override
  String get lobbyTitleGuest => 'Bekleme odası';

  @override
  String get lobbyInviteHeading => 'Misafirinizi davet edin';

  @override
  String get lobbyInviteSingleUse =>
      'Bu davet kodunu misafirinizle paylaşın. Tek kullanımlıktır; yalnız bir kişi katılabilir.';

  @override
  String lobbyInviteGroup(int maxMembers) {
    return 'Bu davet kodunu misafirlerinizle paylaşın. Oda $maxMembers kişiliktir; oda dolunca davet kapanır.';
  }

  @override
  String get lobbyHintOwner =>
      'Misafiriniz kodu girip siz onayladığınızda güvenli oturum başlar.';

  @override
  String get lobbyHintGuest =>
      'Oda sahibi sizi onayladığında güvenli oturum otomatik başlar.';

  @override
  String get lobbyStatusWaitingGuest => 'Misafir bekleniyor…';

  @override
  String get lobbyStatusJoining => 'Odaya katılınıyor…';

  @override
  String get lobbyStatusWaitingOwner => 'Oda sahibinin onayı bekleniyor…';

  @override
  String get lobbyStatusConnecting => 'Güvenli bağlantı kuruluyor…';

  @override
  String get lobbyStatusExchangingKeys => 'Bağlantı güvenli hale getiriliyor…';

  @override
  String get lobbyStatusPreparing => 'Hazırlanıyor…';

  @override
  String get lobbyStepTokenReady => 'Davet kodu hazır';

  @override
  String get lobbyStepWaitingGuest => 'Misafir bekleniyor';

  @override
  String get lobbyStepWaitingGuestDetail =>
      'Kodu giren kişiyi siz onaylarsınız';

  @override
  String get lobbyStepSecureSession => 'Güvenli oturum';

  @override
  String get lobbyStepKeyExchange => 'Uçtan uca şifreleme başlar';

  @override
  String get lobbyStepTokenVerified => 'Davet kodu kabul edildi';

  @override
  String get lobbyStepApiApproved => 'Kodunuz geçerli';

  @override
  String get lobbyStepAwaitingApproval => 'Onay bekleniyor';

  @override
  String get lobbyStepOwnerReviewing => 'Oda sahibi gözden geçiriyor';

  @override
  String get lobbyTokenLabel => 'Davet kodu';

  @override
  String get lobbyCopy => 'Kopyala';

  @override
  String get lobbyTokenCopied => 'Davet kodu kopyalandı';

  @override
  String get lobbyTokenNote =>
      'Yalnızca sizin onayladığınız kişiler katılabilir.';

  @override
  String get lobbyShare => 'Daveti paylaş';

  @override
  String lobbyShareMessage(String link, String code) {
    return 'Sablekeep\'teki özel odama katıl:\n$link\n\nLink açılmazsa bu davet kodunu uygulamaya gir: $code';
  }

  @override
  String get lobbyShareSubject => 'Sablekeep daveti';

  @override
  String get waitingApprovalPending => 'Onay bekleniyor…';

  @override
  String get waitingApproved => 'Onaylandı';

  @override
  String get waitingRejected => 'Reddedildi';

  @override
  String get createRoomTitle => 'Özel oda';

  @override
  String get createRoomIntro =>
      'Hassas görüşmeler için uçtan uca şifreli bir oda; geride mümkün olduğunca az şey bırakacak şekilde tasarlandı. Sunucu gönderdiklerinizi okuyamaz.';

  @override
  String get createRoomFeatureE2eeTitle => 'Uçtan uca şifreleme';

  @override
  String get createRoomFeatureE2eeDetail =>
      'Anahtarlar yalnızca cihazlarınızda kalır; sunucu okuyamadığı mesajları yalnızca iletir.';

  @override
  String get createRoomFeatureEphemeralTitle => 'Geçici mesajlar';

  @override
  String get createRoomFeatureEphemeralDetail =>
      'Mesajlar sonraya saklanmaz; son kişi çıkınca temizlenir.';

  @override
  String get createRoomFeatureApprovalTitle => 'Onaylı davet';

  @override
  String get createRoomFeatureApprovalDetail =>
      'Katılan herkes sizin onayınızdan geçer; oda dolunca davet kapanır.';

  @override
  String get createRoomSectionMembers => 'Kişi sayısı';

  @override
  String get createRoomMembersQuestion => 'Odaya kaç kişi girecek?';

  @override
  String get createRoomMembersHelp =>
      'Siz dahil toplam kişi sayısı, en fazla 100. Oda dolunca davet kapanır. Siz (oda sahibi) çıkınca ya da son kişi çıkınca oda kapanır ve veriler temizlenir.';

  @override
  String get createRoomMembersHint => 'örn. 2';

  @override
  String createRoomMembersError(int min) {
    return 'En az $min kişi girin (siz dahil).';
  }

  @override
  String get createRoomSectionMessages => 'Mesajlar';

  @override
  String get createRoomTimedMessages => 'Süreli mesajlar';

  @override
  String get createRoomTimedMessagesDetail =>
      'Mesajlar bu süre sonunda iki cihazdan da silinir.';

  @override
  String get createRoomTtlOff => 'Kapalı';

  @override
  String createRoomTtlSeconds(int seconds) {
    return '$seconds sn';
  }

  @override
  String createRoomTtlMinutes(int minutes) {
    return '$minutes dk';
  }

  @override
  String get createRoomCaptureNote =>
      'Ekran görüntüsü koruması desteklenen cihazlarda çekimi engeller veya karartır. Birinin ekranı başka bir cihazla çekmesini engelleyemez.';

  @override
  String get createRoomButton => 'Oda oluştur';

  @override
  String get createRoomTokenShownOnce =>
      'Davet kodu yalnızca bir kez gösterilir.';

  @override
  String get createRoomTokenLabel => 'Davet kodu (bir kez gösterilir)';

  @override
  String get createRoomTokenNote =>
      'Davet kodu yalnızca kişileri bu odaya almak için kullanılır.';

  @override
  String get chatRoomTitle => 'Özel oda';

  @override
  String get chatE2eeSubtitle => 'uçtan uca şifreli';

  @override
  String get chatVoiceCall => 'Sesli çağrı';

  @override
  String get chatVideoCall => 'Görüntülü çağrı';

  @override
  String get chatBannerBlocked =>
      'Göndermeden önce güvenlik numarasını yeniden karşılaştırın.';

  @override
  String get chatBannerActive =>
      'Uçtan uca şifreleme aktif • desteklenen cihazlarda ekran görüntüsü korumalı';

  @override
  String get chatSendBlocked =>
      'Güvenlik anahtarını yeniden doğrulayana kadar gönderim durduruldu.';

  @override
  String get chatTrustUnverified => 'Doğrulanmamış güvenli oturum';

  @override
  String get chatTrustVerified => 'Doğrulanmış güvenli oturum';

  @override
  String get chatTrustChanged => 'Güvenlik anahtarı değişti';

  @override
  String get chatTrustVerifiedShort => 'Doğrulandı';

  @override
  String get chatViewSafetyNumber => 'Güvenlik numarasını gör';

  @override
  String get chatMediaEncrypted => 'şifreli';

  @override
  String chatMediaViewOnceMeta(String mimeType) {
    return '$mimeType • tek görüntüleme';
  }

  @override
  String get chatMediaOpen => 'Aç';

  @override
  String get chatMediaSending => 'Gönderiliyor…';

  @override
  String get chatMediaSent => 'Gönderildi • tek görüntüleme';

  @override
  String get chatMediaOpened => 'Görüntülendi';

  @override
  String get chatMediaFailed => 'Gönderilemedi';

  @override
  String get chatMsgSending => 'Gönderiliyor…';

  @override
  String get chatMsgDelivered => 'İletildi';

  @override
  String chatMsgDeliveredTo(int count) {
    return '$count cihaza iletildi';
  }

  @override
  String get chatMsgNotDelivered => 'İletilmedi';

  @override
  String get chatMsgNotDeliveredRetry =>
      'İletilmedi · Yeniden denemek için dokun';

  @override
  String get chatMsgFailedOffline =>
      'İletilmedi — şu an başka kimse çevrimiçi değil. Mesajlar saklanmaz; geri geldiklerinde yeniden dene.';

  @override
  String get chatMsgTapToRetry => 'Yeniden denemek için dokun';

  @override
  String get chatMsgRetryHint => 'yeniden göndermeyi dene';

  @override
  String get chatSendNotConnected =>
      'Şu an bağlı değilsin, bu yüzden gönderilmedi. Metnin kutuda duruyor.';

  @override
  String get chatEmptyTitle => 'Güvenli oda hazır';

  @override
  String get chatEmptyBody =>
      'Bu odadaki mesajlar uçtan uca şifrelidir ve sunucuda saklanmaz. İlk mesajı yazarak başlayın.';

  @override
  String get composerAttach => 'Tek görüntülemelik medya gönder';

  @override
  String get composerHint => 'Güvenli mesaj yazın…';

  @override
  String get composerHonesty =>
      'Mesajlar yalnızca bu cihazlarda görüntülenir; desteklenen cihazlarda ekran görüntüsü engellenir veya karartılır.';

  @override
  String get mediaViewOnce => 'Tek görüntülemelik medya';

  @override
  String get mediaProtectedStamp => 'Korundu';

  @override
  String get mediaProtectedTitle => 'İçerik korundu';

  @override
  String get mediaProtectedBody =>
      'Tek görüntüleme hakkı kullanıldı veya kayıt girişimi algılandı.';

  @override
  String get mediaPlaceholder => 'tek görüntülemelik medya';

  @override
  String get mediaRemainingOne => 'KALAN 1';

  @override
  String get mediaDecodeFailed => 'Görüntü çözülemedi';

  @override
  String get callPeerFallback => 'Katılımcı';

  @override
  String get callTheOtherPerson => 'Karşı taraf';

  @override
  String get callUnverifiedEnded =>
      'Çağrı güvenlik doğrulamasından geçemedi ve kapatıldı. Karşı tarafla güvenlik numaranızı karşılaştırın.';

  @override
  String get callDeclined => 'Çağrı reddedildi';

  @override
  String get callTurnRequired =>
      'Çağrı için TURN sunucusu gerekli (yapılandırılmamış)';

  @override
  String get callConnectFailed => 'Çağrı bağlantısı kurulamadı';

  @override
  String callBusy(int limit) {
    return 'Çağrı dolu — $limit kişilik sınıra ulaşıldı';
  }

  @override
  String get callEnded => 'Çağrı sonlandı';

  @override
  String callRoomOverLimitVoice(int count, int limit) {
    return 'Odada $count kişi var; sesli çağrıya en fazla $limit kişi katılabilir. Sonradan gelenler \"meşgul\" yanıtı alır.';
  }

  @override
  String callRoomOverLimitVideo(int count, int limit) {
    return 'Odada $count kişi var; görüntülü çağrıya en fazla $limit kişi katılabilir. Sonradan gelenler \"meşgul\" yanıtı alır.';
  }

  @override
  String callCapacityVoice(int count, int limit) {
    return 'Sesli çağrı $count/$limit';
  }

  @override
  String callCapacityVideo(int count, int limit) {
    return 'Görüntülü çağrı $count/$limit';
  }

  @override
  String callCapacityRoomSuffix(int count) {
    return '  ·  Oda $count kişi';
  }

  @override
  String get callTileConnecting => 'bağlanıyor…';

  @override
  String get callStateIncoming => 'Gelen çağrı…';

  @override
  String get callStateRinging => 'Çalıyor…';

  @override
  String get callStateConnecting => 'Bağlanıyor…';

  @override
  String get callStateConnected => 'Bağlı';

  @override
  String get callUnmute => 'Mikrofonu aç';

  @override
  String get callMute => 'Mikrofonu kapat';

  @override
  String get callSpeakerOff => 'Hoparlörü kapat (kulaklığa al)';

  @override
  String get callSpeakerOn => 'Hoparlörü aç';

  @override
  String get callHangup => 'Çağrıyı sonlandır';

  @override
  String get callCameraOff => 'Kamerayı kapat (ses devam eder)';

  @override
  String get callCameraOn => 'Kamerayı aç';

  @override
  String get callFlipCamera => 'Ön/arka kamera değiştir';

  @override
  String get callIncomingVoice => 'Gelen sesli çağrı';

  @override
  String get callIncomingVideo => 'Gelen görüntülü çağrı';

  @override
  String get callAccept => 'Kabul et';

  @override
  String get callDecline => 'Reddet';

  @override
  String get callRecordableNotice => 'Bu çağrı karşı tarafça kaydedilebilir';

  @override
  String get callAudioCaveat =>
      'Ekran koruması görüntüyü engeller, SESİ engellemez';

  @override
  String get wipeScreenTitle => 'Oturum sonu';

  @override
  String get wipeStamp => 'DOSYA KAPANDI';

  @override
  String get wipeTitleClosed => 'Oda kapatıldı';

  @override
  String get wipeDetailEnded =>
      'Görüşme bitti; uygulamanın kontrol ettiği veriler temizlendi.';

  @override
  String get wipeDetailServerClosed =>
      'Oda sunucu tarafından kapatıldı; veriler temizlendi.';

  @override
  String get wipeTitleWiped => 'Oda silindi';

  @override
  String get wipeDetailWiped => 'Oda ve geçici verileri silindi.';

  @override
  String get wipeTitleDefault => 'Oda kapandı';

  @override
  String get wipeDetailDefault => 'Veriler temizlendi.';

  @override
  String get wipeSectionSummary => 'Temizlik özeti';

  @override
  String get wipeRowMessages => 'Mesajlar';

  @override
  String get wipeRowMessagesDetail => 'Bu cihazdan silindi';

  @override
  String get wipeRowKeys => 'Anahtarlar';

  @override
  String get wipeRowKeysDetail => 'İmha edildi';

  @override
  String get wipeRowMedia => 'Tek görüntülemelik fotoğraflar';

  @override
  String get wipeRowMediaDetail => 'Sunucudan silindi';

  @override
  String get wipeBannerLabel => 'Hiçbir şey sonraya saklanmaz';

  @override
  String get wipeBannerSub =>
      'Bağlantı kapandıktan sonra mesajlar saklanmaz. Yeniden konuşmak için yeni bir oda oluşturun.';

  @override
  String get wipeHonestyNote =>
      'Uygulamanın kontrol ettiği veriler temizlendi. Kapsam dışı: cihaz yedekleri, karşı tarafın başka bir cihazla çektiği görüntüler ve fiziksel adli inceleme.';

  @override
  String get safetyTitle => 'Güvenlik doğrulaması';

  @override
  String get safetyBannerLabel => 'Kimlikleri doğrulayın';

  @override
  String get safetyBannerSub =>
      'Oturum şifreli. Doğrulama, sizinle karşı taraf arasına kimsenin girmediğini teyit eder.';

  @override
  String get safetyInstructions =>
      'Bu kodu karşı tarafla bağımsız bir kanaldan karşılaştırın (yüz yüze, telefon veya başka bir uygulama).';

  @override
  String get safetySameOnBoth => 'Her iki cihazda aynı numara görünmelidir.';

  @override
  String get safetyHonestyNote =>
      'Doğrulamayı atlarsanız oturum yine şifrelidir; ancak araya birinin girmediğinden emin olamazsınız (ortadaki adam saldırısı).';

  @override
  String get safetyMarkVerified => 'Eşleşiyor, doğrulandı olarak işaretle';

  @override
  String get joinTitle => 'Odaya katıl';

  @override
  String get joinHeading => 'Güvenli odaya katıl';

  @override
  String get joinIntro =>
      'Oda sahibinin sizinle paylaştığı davet kodunu girin.';

  @override
  String get joinSectionToken => 'Davet kodu';

  @override
  String get joinPaste => 'Yapıştır';

  @override
  String get joinErrorEmpty => 'Davet kodunu girin.';

  @override
  String get joinErrorPrefix =>
      'Davet kodları “tg_” ile başlar. Kodu kontrol edip tekrar deneyin.';

  @override
  String get joinGatewayTitle => 'Kodunuz nasıl kullanılır';

  @override
  String get joinGatewayBody =>
      'Davet kodunuz yalnızca sizi bu odaya almak için kullanılır.';

  @override
  String get joinHonestyNote => 'Kod saklanmaz, kaydedilmez, paylaşılmaz.';

  @override
  String get joinButton => 'Güvenli odaya gir';

  @override
  String get approvalWantsToJoin => 'Katılmak isteyen';

  @override
  String get approvalFingerprint => 'Anahtar parmak izi';

  @override
  String get approvalCompare =>
      'Onaylamadan önce bu değeri kişiyle AYRI bir kanaldan (telefon, yüz yüze) karşılaştırın. Aynı değilse onaylamayın — davet başkasının eline geçmiş olabilir.';

  @override
  String get approvalApprove => 'Onayla';

  @override
  String get approvalReject => 'Reddet';

  @override
  String get approvalBannerOne => 'Bir kişi odaya katılmak istiyor';

  @override
  String approvalBannerMany(int count) {
    return '$count kişi odaya katılmak istiyor';
  }

  @override
  String get approvalReview => 'İncele ve karar ver';

  @override
  String get identityChangedTitle => 'Güvenlik anahtarı değişti';

  @override
  String get identityChangedDetail =>
      'Bu kişinin güvenlik anahtarı değişti. Devam etmeden önce güvenlik numarasını yeniden karşılaştırıp doğrulayın.';

  @override
  String get identityChangedNote =>
      'Doğrulayana kadar gönderim durdurulur. Konuşmaya gizlice girmeye çalışan birine karşı sizi korur.';

  @override
  String get identityChangedReverify => 'Yeniden doğrula';

  @override
  String get countdownExpired => 'süresi doldu';

  @override
  String get onboardingNext => 'İleri';

  @override
  String get onboardingBack => 'Geri';

  @override
  String get onboardingIntroTitle => 'Hassas görüşmeler için özel odalar';

  @override
  String get onboardingIntroBody =>
      'Bir oda açın, kişileri davet koduyla çağırın ve konuşun. Oda sahibi çıkınca ya da son kişi çıkınca oda kapanır ve verileri silinir.';

  @override
  String get onboardingIntroNoAccount =>
      'Hesap, telefon numarası ya da e-posta yok';

  @override
  String get onboardingIntroInvite =>
      'Yalnızca davetinize sahip kişiler katılmak isteyebilir';

  @override
  String get onboardingIntroApproval => 'Katılan herkesi siz onaylarsınız';

  @override
  String get onboardingLimitsTitle => 'Neyi korur, neyi koruyamaz';

  @override
  String get onboardingLimitsE2ee =>
      'Mesajlar, fotoğraflar ve aramalar uçtan uca şifrelidir. Sunucumuz onları iletir ama okuyamaz.';

  @override
  String get onboardingLimitsWipe =>
      'Oda kapanınca uygulamanın kontrol ettiği veriler cihazınızdan ve sunucumuzdan silinir.';

  @override
  String get onboardingLimitsScreenshot =>
      'Desteklenen cihazlarda ekran görüntüsü ve ekran kaydı engellenir.';

  @override
  String get onboardingLimitsCannot =>
      'Hiçbir uygulama, birinin ekranını başka bir cihazla fotoğraflamasını engelleyemez. Yalnızca karşı tarafta kalmasında sakınca görmediğiniz şeyleri paylaşın.';

  @override
  String get onboardingTermsTitle => 'Başlamadan önce';

  @override
  String get onboardingTermsBody =>
      'Sablekeep yetişkinler içindir. Yasa dışı bir amaçla, birine zarar vermek ya da çocuk istismarı içeriği paylaşmak için kullanmayın — bildirimleri değerlendirir ve gereğini yaparız.';

  @override
  String get onboardingTermsLink => 'Kullanım şartları';

  @override
  String get onboardingPrivacyLink => 'Gizlilik politikası';

  @override
  String get onboardingAgree =>
      '18 yaşından büyüğüm; Kullanım şartlarını ve Gizlilik politikasını kabul ediyorum.';

  @override
  String get onboardingAccept => 'Kabul et ve devam et';

  @override
  String get onboardingLinkFailed =>
      'Sayfa açılamadı. Tarayıcınızdan sablekeep.com adresine gidin.';

  @override
  String get moderationMenuReportBlock => 'Bildir veya engelle';

  @override
  String get moderationMenuTooltip => 'Diğer seçenekler';

  @override
  String get moderationLongPressHint =>
      'Göndereni bildirmek ya da engellemek için mesajın üzerine basılı tutun.';

  @override
  String get moderationSemanticsHint => 'göndereni bildir veya engelle';

  @override
  String get moderationReport => 'Bildir';

  @override
  String get moderationReportSub =>
      'Seçtiğiniz mesajları Sablekeep\'e e-postayla gönderin';

  @override
  String get moderationBlock => 'Engelle';

  @override
  String get moderationBlockSub => 'Mesajlarını bu cihazda gizleyin';

  @override
  String get moderationAlreadyBlocked => 'Bu cihazda engellendi';

  @override
  String get moderationRemove => 'Odadan çıkar';

  @override
  String get moderationRemoveSub => 'Bu odayla bağlantısını kesin';

  @override
  String reportTitle(String member) {
    return 'Bildir: $member';
  }

  @override
  String get reportReasonHeading => 'Neden bildiriyorsunuz?';

  @override
  String get reportReasonSpam => 'Spam veya dolandırıcılık';

  @override
  String get reportReasonHarassment => 'Taciz veya tehdit';

  @override
  String get reportReasonIllegal => 'Yasa dışı içerik';

  @override
  String get reportReasonChildSafety => 'Çocuk güvenliği';

  @override
  String get reportReasonOther => 'Başka bir sebep';

  @override
  String get reportChildSafetyNote =>
      'Bir çocuk acil tehlikedeyse önce yerel acil durum hizmetlerini arayın.';

  @override
  String get reportMessagesHeading => 'Eklenecek mesajlar';

  @override
  String get reportMessagesEmpty =>
      'Bu cihazda bu kişiden mesaj yok. Yine de aşağıda ne olduğunu anlatabilirsiniz.';

  @override
  String reportMessagesCap(int count) {
    return 'Seçtiklerinizden yalnızca en yeni $count mesaj eklenir.';
  }

  @override
  String get reportMediaFlag =>
      'Tek seferlik fotoğrafını işaretlediğinizi belirten bir not eklenir; fotoğrafın kendisi gönderilmez.';

  @override
  String get reportNoteLabel => 'Ayrıntı ekleyin (isteğe bağlı)';

  @override
  String get reportHonesty =>
      'E-posta uygulamanız, göndermeden önce inceleyebileceğiniz bir taslakla açılır. Taslakta yalnızca seçtiğiniz mesajlar bulunur. Sablekeep bu odayı okuyamaz.';

  @override
  String get reportSend => 'Raporu e-postayla gönder';

  @override
  String get reportPickReason => 'Önce bir sebep seçin.';

  @override
  String reportCopiedFallback(String email) {
    return 'E-posta uygulaması bulunamadı. Rapor kopyalandı; $email adresine gönderilecek bir e-postaya yapıştırın.';
  }

  @override
  String blockConfirmTitle(String member) {
    return '$member engellensin mi?';
  }

  @override
  String reportAlsoBlockTitle(String member) {
    return '$member ayrıca engellensin mi?';
  }

  @override
  String get blockConfirmBody =>
      'Mesajları bu cihazda gizlenir ve oluşturduğunuz odalara alınmazlar. Bu odada, ayrılana kadar gönderdiklerinizi görmeye devam edebilirler.';

  @override
  String get blockConfirmBodyOwner =>
      'Mesajları bu cihazda gizlenir ve oluşturduğunuz odalara alınmazlar. Bu odada, ayrılana ya da siz onu çıkarana kadar gönderdiklerinizi görmeye devam edebilirler.';

  @override
  String blockDone(String member) {
    return '$member bu cihazda engellendi.';
  }

  @override
  String get blockFailed => 'Bu kişi engellenemedi. Tekrar deneyin.';

  @override
  String removeConfirmTitle(String member) {
    return '$member odadan çıkarılsın mı?';
  }

  @override
  String get removeConfirmBody =>
      'Bağlantısı kesilir; geri dönmek için onayınız gerekir. Daha önce aldığı mesajlar kendi cihazında kalır.';

  @override
  String get removeConfirmButton => 'Çıkar';

  @override
  String removeDone(String member) {
    return '$member odadan çıkarıldı.';
  }

  @override
  String get errorRemoveMemberFailed =>
      'Bu kişi odadan çıkarılamadı. Tekrar deneyin.';

  @override
  String chatBlockedNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count engellediğiniz kişi bu odada. Gönderdiklerinizi hâlâ görebilirler.',
      one: '1 engellediğiniz kişi bu odada. Gönderdiklerinizi hâlâ görebilir.',
    );
    return '$_temp0';
  }

  @override
  String get commonRetry => 'Tekrar dene';

  @override
  String get errorNetwork =>
      'Bağlantı yok. İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get leaveStay => 'Kal';

  @override
  String get leaveOwnerTitle => 'Oda kapatılıp çıkılsın mı?';

  @override
  String get leaveOwnerBody =>
      'Bu odayı siz açtınız; çıkarsanız oda herkes için kapanır ve odaya ait veriler sunucudan silinir. Bu işlem geri alınamaz.';

  @override
  String get leaveOwnerConfirm => 'Kapat ve çık';

  @override
  String get leaveGuestTitle => 'Odadan çıkılsın mı?';

  @override
  String get leaveGuestBody =>
      'Sohbet bu ekrandan kaybolur. Oda diğerleri için açık kalır. Geri dönmek için yeniden bir davet ve odanın sahibinin onayı gerekir.';

  @override
  String get leaveGuestConfirm => 'Çık';

  @override
  String get leaveWaitingTitle => 'Beklemeyi bırakmak istiyor musunuz?';

  @override
  String get leaveWaitingBody =>
      'Bekleme odasından çıkarsınız. Odanın sahibi isteğinizi birkaç dakika daha görebilir.';

  @override
  String get leaveWaitingConfirm => 'Beklemeyi bırak';

  @override
  String get leaveRoomButton => 'Odadan çık';

  @override
  String get leaveOfflineGuest =>
      'Bu cihazda odadan çıktınız ama sunucuya ulaşamadık. Sunucu ayrıldığınızı fark edene kadar diğerleri sizi bir süre daha odada görebilir.';

  @override
  String get leaveOfflineOwner =>
      'Bu cihazda odadan çıktınız ama sunucuya ulaşamadık, bu yüzden oda kapatılamadı. İçeride kalanlar için açık kalır; boşaldığında kendiliğinden kapanır.';

  @override
  String get identityErrorTitle => 'Güvenlik anahtarınız yüklenemedi';

  @override
  String get identityErrorBody =>
      'Sablekeep, güvenlik anahtarınızı bu cihazın güvenli deposundan okuyamadı. Bu bir sistem güncellemesinden veya yedekten geri yüklemeden sonra olabilir. Anahtarınız değiştirilmedi ve yerine yenisi yazılmadı. Önce tekrar deneyin.';

  @override
  String get identityResetButton => 'Yeni kimlikle başla';

  @override
  String get identityResetTitle => 'Yeni kimlikle başlansın mı?';

  @override
  String get identityResetBody =>
      'Bu işlem bu cihazda yeni bir güvenlik anahtarı oluşturur ve eskisinin yerine yazar; eski anahtar geri getirilemez.\n\n• Bundan sonra karşılaştıracağınız güvenlik numaraları yeni anahtardan gelir. Eski numaranızı hatırlayan biri farklı bir numara görür.\n• Engellediğiniz kişiler engelli kalır. Bu liste ayrı saklanır.\n\nBunu yalnızca \"Tekrar dene\" sürekli başarısız oluyorsa yapın.';

  @override
  String get identityResetConfirm => 'Yeni kimlik oluştur';

  @override
  String get identityResetFailed =>
      'Yeni bir güvenlik anahtarı da kaydedilemedi. Uygulamayı yeniden başlatıp tekrar deneyin.';

  @override
  String get createRoomFailed => 'Oda oluşturulamadı.';

  @override
  String get permCallTitleVoice => 'Aramalar için mikrofon';

  @override
  String get permCallTitleVideo => 'Görüntülü aramalar için kamera ve mikrofon';

  @override
  String get permCallBodyVoice =>
      'Sablekeep mikrofonu yalnız bir aramadayken kullanır. Sesiniz aramadaki kişilere uçtan uca şifreli gider. Sablekeep onu kaydetmez.';

  @override
  String get permCallBodyVideo =>
      'Sablekeep kamerayı ve mikrofonu yalnız bir aramadayken kullanır. Ses ve görüntü aramadaki kişilere uçtan uca şifreli gider. Sablekeep bunları kaydetmez.';

  @override
  String get permContinue => 'Devam et';

  @override
  String get permNotNow => 'Şimdi değil';

  @override
  String get permSettingsTitle => 'Erişimi Ayarlar\'dan açın';

  @override
  String get permSettingsBodyVoice =>
      'Sablekeep için mikrofon erişimi kapalı. Arama yapmak veya cevaplamak için Ayarlar\'ı açın, İzinler\'e gidin ve mikrofona izin verin.';

  @override
  String get permSettingsBodyVideo =>
      'Sablekeep için kamera veya mikrofon erişimi kapalı. Görüntülü arama yapmak veya cevaplamak için Ayarlar\'ı açın, İzinler\'e gidin ve ikisine de izin verin.';

  @override
  String get permOpenSettings => 'Ayarları aç';

  @override
  String get callPermissionMissingVoice =>
      'Arama başlamadı. Aramalar için mikrofon erişimi gerekir.';

  @override
  String get callPermissionMissingVideo =>
      'Arama başlamadı. Görüntülü aramalar için kamera ve mikrofon erişimi gerekir.';

  @override
  String get callAnswerNoPermission =>
      'Mikrofon veya kamera erişimi kapalı olduğu için arama reddedildi.';

  @override
  String get notifyPromptTitle => 'Bildirimler';

  @override
  String get notifyPromptBody =>
      'Sablekeep arka plandayken yeni mesaj ve aramalardan haberdar olun.';

  @override
  String get notifyPromptPrivacy =>
      'Bildirimler kimin yazdığını ya da ne yazıldığını asla göstermez.';

  @override
  String get notifyPromptAllow => 'İzin ver';

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get settingsOpen => 'Ayarlar ve hakkında';

  @override
  String get settingsSectionLegal => 'Gizlilik ve yasal';

  @override
  String get settingsPrivacy => 'Gizlilik politikası';

  @override
  String get settingsTerms => 'Kullanım şartları';

  @override
  String get settingsChildSafety => 'Çocuk güvenliği standartları';

  @override
  String get settingsSectionDiagnostics => 'Tanılama';

  @override
  String get settingsDiagnosticsToggle => 'Hata sayılarını gönder';

  @override
  String get settingsDiagnosticsBody =>
      'Varsayılan olarak kapalı. Açarsanız Sablekeep yalnız oluşan hataların türlerini (ör. \"FormatException\") ve uygulama sürümünü gönderir. Mesajlar, kişiler veya kimlikler asla gönderilmez; IP adresiniz saklanmaz.';

  @override
  String get settingsSectionHelp => 'Yardım';

  @override
  String get settingsReportProblem => 'Sorun bildir';

  @override
  String get settingsReportProblemDetail =>
      'Bir e-posta taslağı açılır. Göndermeden önce siz okursunuz.';

  @override
  String get settingsRate => 'Google Play\'de değerlendir';

  @override
  String get settingsSectionAbout => 'Hakkında';

  @override
  String get settingsVersion => 'Sürüm';

  @override
  String get settingsLicenses => 'Açık kaynak lisansları';

  @override
  String get settingsFooter =>
      'Sablekeep\'te hesap yok. Bu ayarlar yalnız bu cihazda saklanır.';

  @override
  String settingsEmailCopied(String email) {
    return 'E-posta uygulaması bulunamadı. Adres kopyalandı: $email';
  }

  @override
  String get settingsStoreFailed => 'Google Play açılamadı.';

  @override
  String get problemReportSubject => 'Sablekeep sorun bildirimi';

  @override
  String problemReportBody(String version) {
    return 'Ne oldu?\n\n\nBunun yerine ne bekliyordunuz?\n\n\n---\nUygulama sürümü: $version\nLütfen mesaj içeriği veya davet kodu eklemeyin.';
  }

  @override
  String createRoomMembersMaxError(int max) {
    return 'Bir odada en fazla $max kişi olabilir (siz dahil).';
  }
}
