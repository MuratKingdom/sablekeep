import 'package:flutter/material.dart';
import '../../../ui/vault_kit.dart';

/// "Swiss Vault" prototipi — güvenlik numarası (kağıt katman).
/// Yalnız görsel: gerçek anahtar okumaz, doğrulama durumu yazmaz.
///
/// Bu ekran dilin iki uç noktasını bir arada gösterir:
///   • [VaultAlertSlab] — doğrulanmamış durum: tam genişlik, taralı, ters kontrast.
///   • [VaultStamp] — doğrulama bir rozet değil, basılacak mühür.
/// Birincil buton da kırmızı; slabdan ayrımı renkle değil BİÇİMLE: buton içeri
/// gömülü, ortalanmış, sabit yükseklikte — slab kenardan kenara taşar ve tara taşır.
class SafetyNumberVaultScreen extends StatefulWidget {
  const SafetyNumberVaultScreen({super.key});

  @override
  State<SafetyNumberVaultScreen> createState() => _SafetyNumberVaultScreenState();
}

class _SafetyNumberVaultScreenState extends State<SafetyNumberVaultScreen> {
  // Örnek dizgi — gerçek anahtar değil, prototip verisi.
  static const _groups = [
    '31427', '80915', '66203', '54871',
    '19340', '72658', '40117', '93582',
    '27604', '85139', '61470', '08926',
  ];

  bool _verified = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Vault.paper,
      appBar: AppBar(title: const Text('Güvenlik numarası')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: Vault.s32),
          children: [
            if (!_verified)
              const VaultAlertSlab(
                title: 'Bu cihazı henüz doğrulamadın',
                body: 'Numaralar eşleşene kadar karşındakinin Deniz olduğuna dair bir '
                    'kanıtın yok. Sohbet şifreli, ama kiminle şifreli olduğu açık değil.',
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Vault.gutter, Vault.s24, Vault.gutter, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Deniz ile\nkarşılaştır', style: Vault.display(40))),
                      VaultStamp(
                        label: _verified ? 'doğrulandı' : 'doğrulanmadı',
                        color: _verified ? Vault.ok : Vault.brand,
                        filled: _verified,
                        icon: _verified ? Icons.check_rounded : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: Vault.s12),
                  Text(
                    'Aynı ekranı Deniz de görüyor. 60 haneyi yüksek sesle okuyun ya da '
                    'QR kodunu okutun.',
                    style: Vault.body(),
                  ),
                  const SizedBox(height: Vault.s24),
                  const VaultRule(),
                  const SizedBox(height: Vault.s24),
                  const VaultEyebrow('60 hane'),
                  const SizedBox(height: Vault.s16),
                  // Kripto materyali dizgidir: mono, tabular, sabit ızgara.
                  // Okurken satır kaybetmemek için 3 sütun x 4 satır.
                  const VaultBounded(child: _SafetyGrid(groups: _groups)),
                  const SizedBox(height: Vault.s24),
                  const VaultRule(),
                  const SizedBox(height: Vault.s24),
                  Row(
                    children: [
                      const _QrPlaceholder(),
                      const SizedBox(width: Vault.s16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const VaultEyebrow('daha hızlısı'),
                            const SizedBox(height: 6),
                            Text('Deniz\'in kodunu okut, haneleri okumadan eşleştir.', style: Vault.bodySm()),
                            const SizedBox(height: Vault.s12),
                            VaultSecondaryAction(label: 'Kamerayı aç →', onPressed: () {}),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Vault.s32),
                  VaultPrimaryAction(
                    label: _verified ? 'Doğrulamayı geri al' : 'Numaralar eşleşti, doğrula',
                    onPressed: () => setState(() => _verified = !_verified),
                  ),
                  const SizedBox(height: Vault.s24),
                  const VaultHonesty(
                    'Doğrulama bu cihaz çiftine özeldir ve yalnız burada saklanır. Deniz '
                    'uygulamayı yeniden kurarsa numara değişir ve seni uyarırız.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SafetyGrid extends StatelessWidget {
  const _SafetyGrid({required this.groups});
  final List<String> groups;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Güvenlik numarası, ${groups.length * 5} hane',
      child: Column(
        children: [
          for (var row = 0; row < groups.length ~/ 3; row++)
            Padding(
              padding: EdgeInsets.only(bottom: row == groups.length ~/ 3 - 1 ? 0 : 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var col = 0; col < 3; col++)
                    Text(
                      groups[row * 3 + col],
                      style: Vault.data(19, weight: FontWeight.w500, tracking: 1.2, color: Vault.ink),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// QR yer tutucu — prototipte gerçek kod üretilmez (qr_flutter üretimde bağlı).
class _QrPlaceholder extends StatelessWidget {
  const _QrPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        color: Vault.surface,
        border: Border.all(color: Vault.ruleStrong),
        borderRadius: BorderRadius.circular(Vault.radius),
      ),
      child: const Icon(Icons.qr_code_2_rounded, size: 52, color: Vault.ink),
    );
  }
}
