import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/remote/ebay_service.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/wiki_card.dart';

class EbaySettingsScreen extends ConsumerStatefulWidget {
  const EbaySettingsScreen({super.key});

  @override
  ConsumerState<EbaySettingsScreen> createState() => _EbaySettingsScreenState();
}

class _EbaySettingsScreenState extends ConsumerState<EbaySettingsScreen> {
  final _id = TextEditingController();
  final _secret = TextEditingController();
  String _marketplace = 'EBAY_DE';
  EbayCondition _condition = EbayCondition.used;
  bool _loaded = false;
  bool _obscure = true;
  bool _busy = false;
  String? _testResult;
  bool _testOk = false;

  @override
  void initState() {
    super.initState();
    ref.read(ebayServiceProvider).loadConfig().then((c) {
      if (!mounted) return;
      setState(() {
        _id.text = c.clientId;
        _secret.text = c.clientSecret;
        _marketplace = c.marketplace;
        _condition = c.condition;
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    _id.dispose();
    _secret.dispose();
    super.dispose();
  }

  EbayConfig get _config => EbayConfig(
        clientId: _id.text,
        clientSecret: _secret.text,
        marketplace: _marketplace,
        condition: _condition,
      );

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _testResult = null;
    });
    try {
      final r = await ref.read(ebayServiceProvider).search('RTX 3060', limit: 5, config: _config);
      _testOk = true;
      _testResult = 'Veza radi ✓  Pronađeno ${r.total} ponuda za "RTX 3060" sa dostavom u BiH.';
    } catch (e) {
      _testOk = false;
      _testResult = '$e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    await ref.read(ebayServiceProvider).saveConfig(_config);
    ref.invalidate(ebayConfigProvider);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(const SnackBar(content: Text('eBay postavke sačuvane')));
  }

  Widget _chips<T>(List<T> values, T selected, String Function(T) label, void Function(T) onSelect) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final v in values)
        ChoiceChip(
          label: Text(label(v)),
          selected: v == selected,
          showCheckmark: false,
          selectedColor: AppColors.accent.withValues(alpha: 0.25),
          backgroundColor: AppColors.card,
          side: BorderSide(color: v == selected ? AppColors.accent : AppColors.border),
          labelStyle: AppText.body(12, color: v == selected ? AppColors.accentLight : AppColors.textSecondary),
          onSelected: (_) => setState(() => onSelect(v)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('eBay API postavke', style: AppText.heading(18))),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Kako dobiti ključeve (besplatno)', style: AppText.heading(14)),
                    const SizedBox(height: 8),
                    Text(
                      '1. Registruj se na developer.ebay.com\n'
                      '2. Hi <ime> → Application Keys → napravi aplikaciju\n'
                      '3. Kod Production keyseta: Marketplace Account Deletion → '
                      'označi da ne čuvaš eBay korisničke podatke (exemption)\n'
                      '4. Kopiraj App ID (Client ID) i Cert ID (Client Secret)',
                      style: AppText.body(12, color: AppColors.textSecondary).copyWith(height: 1.5),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => openExternalUrl(context, 'https://developer.ebay.com/my/keys'),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Otvori developer.ebay.com'),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _id,
                  decoration: appInputDecoration(label: 'Client ID (App ID)', icon: Icons.badge_outlined),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _secret,
                  obscureText: _obscure,
                  decoration: appInputDecoration(label: 'Client Secret (Cert ID)', icon: Icons.key_outlined).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const SectionLabel('Tržište (cijene u EUR → KM)'),
                _chips<String>(ebayMarketplaces.keys.toList(), _marketplace, (k) => ebayMarketplaces[k]!,
                    (v) => _marketplace = v),
                const SizedBox(height: 16),
                const SectionLabel('Stanje artikla'),
                _chips<EbayCondition>(EbayCondition.values, _condition, (c) => c.label, (v) => _condition = v),
                const SizedBox(height: 8),
                Text('Uvijek se prikazuju samo ponude sa dostavom u Bosnu i Hercegovinu.',
                    style: AppText.body(11, color: AppColors.textMuted)),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _test,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.wifi_tethering),
                  label: const Text('Testiraj vezu'),
                ),
                if (_testResult != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_testResult!,
                        style: AppText.body(12, color: _testOk ? AppColors.accentLight : AppColors.error)),
                  ),
                const SizedBox(height: 20),
                PrimaryButton(label: 'Sačuvaj', icon: Icons.save_outlined, onPressed: _save),
              ],
            ),
    );
  }
}
