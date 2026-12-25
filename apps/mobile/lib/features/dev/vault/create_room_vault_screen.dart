import 'package:flutter/material.dart';
import '../../../ui/vault_kit.dart';

/// "Swiss Vault" prototipi — oda oluşturma (kağıt katman).
/// Yalnız görsel: hiçbir oda oluşturmaz, API çağırmaz.
///
/// Tez: TokenGate'in en karakteristik özelliği odanın ÖLMESİ. O yüzden hero,
/// süreyi bir istatistik olarak değil, bir KONTROL olarak öne alır — dev rakam
/// okunacak bir sayı değil, kullanıcının bastığı damganın kendisidir.
class CreateRoomVaultScreen extends StatefulWidget {
  const CreateRoomVaultScreen({super.key});

  @override
  State<CreateRoomVaultScreen> createState() => _CreateRoomVaultScreenState();
}

class _CreateRoomVaultScreenState extends State<CreateRoomVaultScreen> {
  static const _durations = <_Ttl>[
    _Ttl(minutes: 15, label: '15', unit: 'dakika'),
    _Ttl(minutes: 60, label: '60', unit: 'dakika'),
    _Ttl(minutes: 240, label: '4', unit: 'saat'),
    _Ttl(minutes: 1440, label: '24', unit: 'saat'),
  ];

  int _ttlIndex = 1;
  int _capacity = 2;

  @override
  Widget build(BuildContext context) {
    final ttl = _durations[_ttlIndex];

    return Scaffold(
      backgroundColor: Vault.paper,
      appBar: AppBar(
        title: const Text('Oda oluştur'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: Vault.gutter),
            child: Center(child: VaultStamp(label: 'prototip', color: Vault.inkFaint)),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Vault.gutter, Vault.s8, Vault.gutter, Vault.s32),
          children: [
            const VaultEyebrow('süre'),
            const SizedBox(height: Vault.s12),
            _TtlHero(ttl: ttl),
            const SizedBox(height: Vault.s16),
            _TtlPicker(
              durations: _durations,
              selected: _ttlIndex,
              onSelect: (i) => setState(() => _ttlIndex = i),
            ),
            const SizedBox(height: Vault.s12),
            Text(
              'Süre dolduğunda oda kapanır; cihazlardaki mesajlar ve medya silinir.',
              style: Vault.bodySm(),
            ),
            const SizedBox(height: Vault.s32),
            const VaultRule(),
            const SizedBox(height: Vault.s24),
            const VaultEyebrow('kapasite'),
            const SizedBox(height: Vault.s12),
            _CapacityStepper(
              value: _capacity,
              onChanged: (v) => setState(() => _capacity = v),
            ),
            const SizedBox(height: Vault.s12),
            Text(
              _capacity == 2
                  ? 'İki kişilik oda. Anahtarlar doğrudan cihazlar arasında değişir.'
                  : '$_capacity kişiye kadar. Gruba her katılan için anahtarlar yenilenir.',
              style: Vault.bodySm(),
            ),
            const SizedBox(height: Vault.s32),
            const VaultRule(),
            const SizedBox(height: Vault.s24),
            VaultPrimaryAction(
              label: 'Odayı mühürle',
              icon: Icons.arrow_forward_rounded,
              onPressed: () {},
            ),
            const SizedBox(height: Vault.s8),
            // Sol eksende kalır: sayfadaki her şey aynı hizadan başlar, ortalamak
            // bu disiplini tek başına bozardı.
            Align(
              alignment: Alignment.centerLeft,
              child: VaultSecondaryAction(label: 'Bende token var, odaya katıl', onPressed: () {}),
            ),
            const SizedBox(height: Vault.s24),
            const VaultHonesty(
              'Sunucu mesaj içeriğini göremez. Odanın süresini, kapasitesini ve kaç '
              'cihazın bağlandığını görür.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Ttl {
  const _Ttl({required this.minutes, required this.label, required this.unit});
  final int minutes;
  final String label;
  final String unit;
}

/// Hero — rakam devasa ve sınıflandırma çubuğuyla sarılı: bu bir istatistik değil,
/// odanın üstüne basılacak damga.
class _TtlHero extends StatelessWidget {
  const _TtlHero({required this.ttl});
  final _Ttl ttl;

  @override
  Widget build(BuildContext context) {
    return VaultBounded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(ttl.label, style: Vault.display(96, color: Vault.ink)),
          const SizedBox(width: Vault.s12),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(ttl.unit, style: Vault.display(30, color: Vault.brand, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('sonra yok olur', style: Vault.bodySm()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TtlPicker extends StatelessWidget {
  const _TtlPicker({required this.durations, required this.selected, required this.onSelect});
  final List<_Ttl> durations;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Vault.ruleStrong),
        borderRadius: BorderRadius.circular(Vault.radius),
      ),
      child: Row(
        children: [
          for (var i = 0; i < durations.length; i++) ...[
            if (i > 0) Container(width: 1, height: 44, color: Vault.rule),
            Expanded(
              child: _TtlCell(
                ttl: durations[i],
                selected: i == selected,
                onTap: () => onSelect(i),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TtlCell extends StatelessWidget {
  const _TtlCell({required this.ttl, required this.selected, required this.onTap});
  final _Ttl ttl;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = ttl.unit == 'saat' ? '${ttl.label} sa' : '${ttl.label} dk';
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? Vault.brandWash : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Stack(
              children: [
                Center(
                  child: Text(
                    text,
                    style: Vault.data(
                      13.5,
                      weight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? Vault.brand : Vault.inkMuted,
                    ),
                  ),
                ),
                // Seçim çubuk ile işaretlenir — sistemin geri kalanıyla aynı dil.
                if (selected)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Container(width: Vault.barWidth, color: Vault.brand),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CapacityStepper extends StatelessWidget {
  const _CapacityStepper({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  static const _min = 2;
  static const _max = 100;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text('$value', style: Vault.display(44, color: Vault.ink)),
        const SizedBox(width: Vault.s8),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('kişi', style: Vault.sans(15, color: Vault.inkMuted, height: 1)),
        ),
        const Spacer(),
        _StepButton(icon: Icons.remove_rounded, label: 'Kapasiteyi azalt', onPressed: value > _min ? () => onChanged(value - 1) : null),
        const SizedBox(width: Vault.s8),
        _StepButton(icon: Icons.add_rounded, label: 'Kapasiteyi artır', onPressed: value < _max ? () => onChanged(value + 1) : null),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(Vault.radius),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              border: Border.all(color: enabled ? Vault.ruleStrong : Vault.rule),
              borderRadius: BorderRadius.circular(Vault.radius),
            ),
            child: Icon(icon, size: 20, color: enabled ? Vault.ink : Vault.inkFaint),
          ),
        ),
      ),
    );
  }
}
