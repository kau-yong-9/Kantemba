import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/item.dart';
import '../theme.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/kit.dart';
import '../widgets/new_item_sheet.dart';

/// My stock: what's running low on top, then everything the shop sells.
/// Tap an item to change its price, how many there are, and so on.
class MyStockScreen extends StatefulWidget {
  const MyStockScreen({super.key});

  @override
  State<MyStockScreen> createState() => _MyStockScreenState();
}

class _MyStockScreenState extends State<MyStockScreen> {
  /// More than this and the rest hide behind a button, so a long
  /// "Running low" never buries the full list.
  static const _lowShown = 5;

  List<Item> _items = [];
  bool _loaded = false;
  bool _showAllLow = false;
  final _searchCtrl = TextEditingController();

  String get _query => _searchCtrl.text.trim();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Item> _found() {
    final q = _query.toLowerCase();
    return _items.where((i) => i.name.toLowerCase().contains(q) || (i.barcode ?? '').contains(q)).toList();
  }

  Future<void> _load() async {
    final items = await DatabaseHelper.instance.getItems();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loaded = true;
    });
  }

  void _clearSearch() {
    FocusScope.of(context).unfocus();
    setState(_searchCtrl.clear);
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _edit(Item item) async {
    final saved = await showEditItemSheet(context, item);
    if (saved == null) return;
    await _load();
    if (mounted) _say('Saved. ${saved.name}: ${saved.stockQty} left, sells for ${fmtZMW(saved.sellPrice)}.');
  }

  Future<void> _add({String? barcode, String? name}) async {
    final result = await showNewItemSheet(context, barcode: barcode, name: name, includeCost: true);
    if (result == null || !mounted) return;
    _clearSearch();
    await _load();
    if (mounted) _say('${result.item.name} added to your stock.');
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String?>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || !mounted) return;
    final item = await DatabaseHelper.instance.getItemByBarcode(code);
    if (!mounted) return;
    if (item != null) {
      await _edit(item);
    } else {
      await _add(barcode: code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My stock')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (_items.isEmpty) ..._empty() else ...[_searchBox(), ..._lists()],
              ],
            ),
      bottomNavigationBar: KBottomBar(
        child: KPrimaryButton(
          label: 'Add new item',
          icon: PhosphorIconsBold.plus,
          // A search that found nothing is the new item's name.
          onPressed: () => _add(name: _found().isEmpty ? _query : null),
        ),
      ),
    );
  }

  List<Widget> _empty() => [
        Text('You have no items yet.', style: KText.tile),
        const SizedBox(height: 4),
        Text('Add the things you sell, with their price and how many you have.',
            style: KText.hint.copyWith(fontSize: 16)),
      ];

  Widget _searchBox() {
    return TextField(
      controller: _searchCtrl,
      onChanged: (_) => setState(() {}),
      style: KText.body,
      decoration: InputDecoration(
        hintText: 'Find an item',
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 12, right: 8),
          child: KIcon(PhosphorIconsDuotone.magnifyingGlass),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        suffixIcon: _query.isNotEmpty
            ? IconButton(
                tooltip: 'Clear',
                icon: const KIcon(PhosphorIconsBold.x, color: KColors.muted, size: 20),
                onPressed: _clearSearch,
              )
            : IconButton(
                tooltip: 'Scan a barcode',
                icon: const KIcon(PhosphorIconsDuotone.barcode),
                onPressed: _scan,
              ),
      ),
    );
  }

  List<Widget> _lists() {
    if (_query.isNotEmpty) {
      final found = _found();
      return [
        const SizedBox(height: 12),
        if (found.isEmpty) Text('Nothing called “$_query” in your stock.', style: KText.body),
        for (final i in found) _row(i),
      ];
    }
    final low = _items.where((i) => i.isLowStock).toList()..sort((a, b) => a.stockQty.compareTo(b.stockQty));
    final shown = _showAllLow ? low : low.take(_lowShown).toList();
    return [
      if (low.isNotEmpty) ...[
        const SizedBox(height: 12),
        KSectionLabel('Running low (${low.length})'),
        for (final i in shown) _row(i),
        if (low.length > _lowShown)
          OutlinedButton(
            onPressed: () => setState(() => _showAllLow = !_showAllLow),
            child: Text(_showAllLow ? 'Show fewer' : 'Show all ${low.length} running low'),
          ),
      ],
      const SizedBox(height: 12),
      KSectionLabel('All items (${_items.length})'),
      for (final i in _items) _row(i),
    ];
  }

  Widget _row(Item item) {
    final left = item.stockQty <= 0 ? 'None left' : '${item.stockQty} left';
    final low = item.isLowStock;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: '${item.name}, $left${low ? ', running low' : ''}, sells for ${fmtZMW(item.sellPrice)}. Change',
        onTap: () => _edit(item),
        excludeSemantics: true,
        child: KCard(
          onTap: () => _edit(item),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: KText.tile.copyWith(fontSize: 17)),
                    Text('Sells for ${fmtZMW(item.sellPrice)}', style: KText.hint),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (low) ...[
                const KIcon(PhosphorIconsDuotone.warning, color: KColors.onGold, size: 22),
                const SizedBox(width: 6),
              ],
              Text(left, style: KText.body.copyWith(fontWeight: FontWeight.w700, fontFeatures: kTabular)),
              const SizedBox(width: 4),
              const KIcon(PhosphorIconsBold.caretRight, color: KColors.muted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
