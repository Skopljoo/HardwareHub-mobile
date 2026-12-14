import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models/component.dart';
import '../../data/models/listing.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';

class AddListingScreen extends ConsumerStatefulWidget {
  const AddListingScreen({super.key});

  @override
  ConsumerState<AddListingScreen> createState() => _AddListingScreenState();
}

class _AddListingScreenState extends ConsumerState<AddListingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _location = TextEditingController();
  final _contact = TextEditingController();
  final _description = TextEditingController();

  ComponentCategory _category = ComponentCategory.gpu;
  ListingCondition _condition = ListingCondition.used;
  Component? _linked;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _price, _location, _contact, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Obavezno polje' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Novi oglas', style: AppText.heading(18))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const SectionLabel('Kategorija'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in ComponentCategory.values)
                ChoiceChip(
                  label: Text(c.shortLabel),
                  selected: _category == c,
                  showCheckmark: false,
                  selectedColor: AppColors.accent.withValues(alpha: 0.25),
                  backgroundColor: AppColors.card,
                  side: BorderSide(color: _category == c ? AppColors.accent : AppColors.border),
                  labelStyle: AppText.body(12, color: _category == c ? AppColors.accentLight : AppColors.textSecondary),
                  onSelected: (_) => setState(() {
                    _category = c;
                    if (_linked?.category != c) _linked = null;
                  }),
                ),
            ]),
            const SizedBox(height: 16),
            const SectionLabel('Komponenta iz kataloga (opciono)'),
            AppCard(
              onTap: _pickLinked,
              child: Row(children: [
                CategoryIcon(_category, size: 34, active: _linked != null),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _linked?.name ?? 'Poveži sa modelom iz kataloga',
                    style: AppText.body(13, color: _linked == null ? AppColors.textSecondary : AppColors.textPrimary),
                  ),
                ),
                if (_linked != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _linked = null),
                  )
                else
                  const Icon(Icons.chevron_right, color: AppColors.textSecondary),
              ]),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              validator: _required,
              textCapitalization: TextCapitalization.sentences,
              decoration: appInputDecoration(label: 'Naslov oglasa'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                final p = double.tryParse((v ?? '').replaceAll(',', '.'));
                if (p == null || p <= 0) return 'Unesi ispravnu cijenu';
                return null;
              },
              decoration: appInputDecoration(label: 'Cijena', suffixText: 'KM'),
            ),
            if (_linked != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text('Nova cijena u katalogu: ${Fmt.km(_linked!.priceKm)}',
                    style: AppText.mono(11, color: AppColors.textSecondary)),
              ),
            const SizedBox(height: 16),
            const SectionLabel('Stanje'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in ListingCondition.values)
                ChoiceChip(
                  label: Text(c.label),
                  selected: _condition == c,
                  showCheckmark: false,
                  selectedColor: AppColors.accent.withValues(alpha: 0.25),
                  backgroundColor: AppColors.card,
                  side: BorderSide(color: _condition == c ? AppColors.accent : AppColors.border),
                  labelStyle:
                      AppText.body(12, color: _condition == c ? AppColors.accentLight : AppColors.textSecondary),
                  onSelected: (_) => setState(() => _condition = c),
                ),
            ]),
            const SizedBox(height: 16),
            TextFormField(
              controller: _location,
              validator: _required,
              textCapitalization: TextCapitalization.words,
              decoration: appInputDecoration(label: 'Lokacija (grad)', icon: Icons.place_outlined),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _contact,
              validator: _required,
              decoration: appInputDecoration(label: 'Kontakt (telefon / email)', icon: Icons.phone_outlined),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: appInputDecoration(label: 'Opis (stanje, garancija, razlog prodaje…)'),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: _saving ? 'Čuvam…' : 'Objavi oglas',
              icon: Icons.publish,
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickLinked() async {
    final picked = await showModalBottomSheet<Component>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (ctx, scroll) => Consumer(
          builder: (ctx, ref, _) {
            final async = ref.watch(componentsByCategoryProvider(_category));
            return async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) => ListView.builder(
                controller: scroll,
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (_, i) => ComponentTile(
                  component: list[i],
                  onTap: () => Navigator.pop(ctx, list[i]),
                ),
              ),
            );
          },
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      _linked = picked;
      if (_title.text.trim().isEmpty) _title.text = picked.name;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final listing = Listing(
      title: _title.text.trim(),
      category: _category,
      componentId: _linked?.id,
      priceKm: double.parse(_price.text.replaceAll(',', '.')),
      condition: _condition,
      location: _location.text.trim(),
      contact: _contact.text.trim(),
      description: _description.text.trim(),
      createdAt: DateTime.now(),
    );
    await ref.read(listingRepoProvider).insert(listing);
    ref.invalidate(listingsProvider);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(const SnackBar(content: Text('Oglas je objavljen')));
  }
}
