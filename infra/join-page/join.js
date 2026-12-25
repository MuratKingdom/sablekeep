// Sablekeep davet sayfası. Kod URL parçasından (#t=…) okunur; HİÇBİR yere gönderilmez.
(function () {
  'use strict';

  // Uygulamadaki doğrulamayla aynı: apps/mobile/lib/core/deeplink/deep_link.dart
  var TOKEN = /^tg_[A-Za-z0-9_-]{16,128}$/;

  var TEXT = {
    en: {},
    tr: {
      tagline: 'Özel, uçtan uca şifreli odalar',
      title: 'Özel bir odaya davet edildiniz',
      lead: 'Daveti Sablekeep uygulamasında açın. Katılan herkesi oda sahibi onaylar.',
      open: 'Sablekeep’te aç',
      store: 'Sablekeep’i Google Play’den indir',
      codeLabel: 'Davet kodu',
      copy: 'Kodu kopyala',
      copied: 'Kopyalandı',
      codeNote: 'Buton uygulamayı açmazsa Sablekeep’i kurun, “Davet koduyla katıl”ı seçin ve bu kodu yapıştırın.',
      missingTitle: 'Bu davet linki eksik',
      missingLead: 'Sizi davet eden kişiden linki tekrar göndermesini isteyin ya da davet kodunu Sablekeep uygulamasına girin.',
      honesty: 'Davet kodunuz tarayıcınızda kalır; bu sayfa onu hiçbir yere göndermez.'
    }
  };
  var EN_COPIED = 'Copied';

  var lang = (navigator.language || 'en').toLowerCase().indexOf('tr') === 0 ? 'tr' : 'en';
  var t = TEXT[lang];
  document.documentElement.lang = lang;
  if (lang !== 'en') {
    document.title = 'Sablekeep daveti';
    var nodes = document.querySelectorAll('[data-i18n]');
    for (var i = 0; i < nodes.length; i++) {
      var key = nodes[i].getAttribute('data-i18n');
      if (t[key]) nodes[i].textContent = t[key];
    }
  }

  function readToken() {
    var hash = window.location.hash.replace(/^#/, '');
    var parts = hash.split('&');
    for (var i = 0; i < parts.length; i++) {
      var kv = parts[i].split('=');
      if (kv[0] === 't' && kv.length === 2) {
        var v = decodeURIComponent(kv[1]);
        return TOKEN.test(v) ? v : null;
      }
    }
    return null;
  }

  var token = readToken();
  // Kodu adres çubuğundan ve geri-tuşu geçmişinden sil (omuz üstü bakışa ve
  // paylaşılan ekran görüntülerine karşı). Sayfa değişkeninde kalır.
  if (window.history && window.history.replaceState) {
    window.history.replaceState(null, '', window.location.pathname);
  }

  if (!token) {
    document.getElementById('missing').classList.remove('hidden');
    return;
  }

  document.getElementById('invite').classList.remove('hidden');
  document.getElementById('code').textContent = token;
  document.getElementById('open').setAttribute(
    'href', 'sablekeep://join?t=' + encodeURIComponent(token));

  var copy = document.getElementById('copy');
  copy.addEventListener('click', function () {
    if (!navigator.clipboard) return;
    navigator.clipboard.writeText(token).then(function () {
      copy.textContent = lang === 'tr' ? t.copied : EN_COPIED;
    });
  });
})();
