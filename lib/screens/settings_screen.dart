import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/business.dart';
import '../theme.dart';
import '../widgets/kit.dart';

/// Settings: the shop's details, low-stock warnings, and starting again.
/// Opened by the gear on Home. (The old Profile screen merged into this.)
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Business? _business;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await DatabaseHelper.instance.getBusiness();
    if (mounted) setState(() => _business = b);
  }

  /// Shown at once, then saved, so quick taps on + and − all count.
  Future<void> _update(Business b) async {
    setState(() => _business = b);
    await DatabaseHelper.instance.updateBusiness(b);
  }

  void _step(int by) {
    final b = _business!;
    _update(b.copyWith(lowStockThresholdDefault: (b.lowStockThresholdDefault + by).clamp(1, 999)));
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _editShop() async {
    final b = await showModalBottomSheet<Business>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ShopSheet(_business!),
    );
    if (b == null || !mounted) return;
    await _update(b);
    if (mounted) _say('Saved.');
  }

  Future<void> _deleteEverything() async {
    final ok = await kConfirm(
      context,
      title: 'Delete everything?',
      message: 'All your items, sales, stock you bought, expenses and the people who owe you will be gone. '
          'You can\'t get them back.\n\nYour shop name and settings stay.',
      confirmLabel: 'Delete everything',
      cancelLabel: 'Keep it all',
      destructive: true,
    );
    if (!ok) return;
    await DatabaseHelper.instance.resetAllData();
    if (mounted) _say('Everything is deleted. You can start again.');
  }

  @override
  Widget build(BuildContext context) {
    final b = _business;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: b == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                const KSectionLabel('Your shop'),
                _shopCard(b),
                const SizedBox(height: 16),
                const KSectionLabel('Running low'),
                _lowLevelCard(b),
                const SizedBox(height: 8),
                KCard(
                  padding: EdgeInsets.zero,
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: Text('Tell me on the first screen', style: KText.tile.copyWith(fontSize: 17)),
                    subtitle: Text('When something is running low', style: KText.hint),
                    value: b.notifyLowStock,
                    onChanged: (v) => _update(b.copyWith(notifyLowStock: v)),
                  ),
                ),
                const SizedBox(height: 16),
                const KSectionLabel('Start again'),
                Semantics(
                  button: true,
                  label: 'Delete everything. Items, sales, expenses and debts',
                  onTap: _deleteEverything,
                  excludeSemantics: true,
                  child: KCard(
                    onTap: _deleteEverything,
                    child: Row(
                      children: [
                        const KIcon(PhosphorIconsDuotone.trash, color: KColors.moneyOut),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Delete everything',
                                  style: KText.tile.copyWith(fontSize: 17, color: KColors.moneyOut)),
                              Text('Items, sales, expenses and debts', style: KText.hint),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Kantemba 1.0.0', textAlign: TextAlign.center, style: KText.hint),
              ],
            ),
    );
  }

  Widget _shopCard(Business b) {
    final details = [b.ownerName, b.phone ?? ''].where((s) => s.trim().isNotEmpty).join(' · ');
    final hint = details.isEmpty ? 'Add your name and phone number' : details;
    return Semantics(
      button: true,
      label: '${b.businessName}. $hint. Change',
      onTap: _editShop,
      excludeSemantics: true,
      child: KCard(
        onTap: _editShop,
        child: Row(
          children: [
            const KIcon(PhosphorIconsDuotone.storefront, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(b.businessName, style: KText.tile), Text(hint, style: KText.hint)],
              ),
            ),
            const SizedBox(width: 8),
            const KIcon(PhosphorIconsBold.caretRight, color: KColors.muted, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _lowLevelCard(Business b) {
    Widget button(String tip, Object icon, int by) => IconButton.outlined(
          tooltip: tip,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: KIcon(icon, color: KColors.ink, size: 22),
          onPressed: () => _step(by),
        );
    return KCard(
      child: Row(
        children: [
          Expanded(
            // Read out as one sentence with the number, below.
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Warn me at', style: KText.tile.copyWith(fontSize: 17)),
                  Text('For new items. Change the others in My stock.', style: KText.hint),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          button('One less', PhosphorIconsBold.minus, -1),
          Semantics(
            container: true,
            liveRegion: true,
            label: 'Warn me at ${b.lowStockThresholdDefault} left, for new items',
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48),
              child: Text('${b.lowStockThresholdDefault}', textAlign: TextAlign.center, style: KText.money(size: 22)),
            ),
          ),
          button('One more', PhosphorIconsBold.plus, 1),
        ],
      ),
    );
  }
}

class _ShopSheet extends StatefulWidget {
  final Business business;
  const _ShopSheet(this.business);

  @override
  State<_ShopSheet> createState() => _ShopSheetState();
}

class _ShopSheetState extends State<_ShopSheet> {
  late final _shop = TextEditingController(text: widget.business.businessName);
  late final _owner = TextEditingController(text: widget.business.ownerName);
  late final _phone = TextEditingController(text: widget.business.phone ?? '');
  String? _error;

  @override
  void dispose() {
    _shop.dispose();
    _owner.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    if (_shop.text.trim().isEmpty) {
      setState(() => _error = 'Type the name of your shop, like Bwalya Grocery');
      return;
    }
    Navigator.pop(
      context,
      widget.business.copyWith(
        businessName: _shop.text.trim(),
        ownerName: _owner.text.trim(),
        phone: _phone.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Semantics(header: true, child: Text('Your shop', style: KText.title))),
                IconButton(
                  tooltip: 'Close without saving',
                  icon: const KIcon(PhosphorIconsBold.x, color: KColors.muted, size: 22),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    KField(
                      label: 'What is your shop called?',
                      controller: _shop,
                      capitalization: TextCapitalization.words,
                      error: _error,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                    ),
                    const SizedBox(height: 16),
                    KField(
                      label: 'What is your name?',
                      controller: _owner,
                      capitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 16),
                    KField(label: 'Phone number', controller: _phone, keyboardType: TextInputType.phone),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            KPrimaryButton(label: 'Save', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
