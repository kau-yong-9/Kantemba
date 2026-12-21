import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/database_helper.dart';
import '../models/business.dart';
import '../models/item.dart';
import '../theme.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/kit.dart';
import '../widgets/new_item_sheet.dart';

/// First-time setup, shown once on a new phone: the shop's name, then a
/// few items to sell. Everything can be skipped and done later.
class SetupScreen extends StatefulWidget {
  final Business business;

  /// Items already in My stock (someone updating from the older app).
  final bool hasItems;
  final VoidCallback onDone;
  const SetupScreen({super.key, required this.business, required this.hasItems, required this.onDone});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _shop = TextEditingController();
  final _owner = TextEditingController();
  final List<Item> _added = [];
  String? _shopError;
  bool _itemsStep = false;
  bool _saving = false;

  @override
  void dispose() {
    _shop.dispose();
    _owner.dispose();
    super.dispose();
  }

  /// Saved straight away, so closing the app half-way never asks again.
  Future<void> _saveShop({bool skip = false}) async {
    if (_saving) return;
    final name = _shop.text.trim();
    if (!skip && name.isEmpty) {
      setState(() => _shopError = 'Type the name of your shop, like Bwalya Grocery');
      return;
    }
    _saving = true;
    try {
      await DatabaseHelper.instance.updateBusiness(widget.business.copyWith(
        // Skipping still keeps anything already typed.
        businessName: name.isEmpty ? widget.business.businessName : name,
        ownerName: _owner.text.trim(),
      ));
    } finally {
      _saving = false;
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    if (skip || widget.hasItems) {
      widget.onDone();
    } else {
      setState(() => _itemsStep = true);
    }
  }

  Future<void> _addItem({String? barcode}) async {
    final r = await showNewItemSheet(context, barcode: barcode, includeCost: true);
    if (r != null && mounted) setState(() => _added.insert(0, r.item));
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String?>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || !mounted) return;
    final known = await DatabaseHelper.instance.getItemByBarcode(code);
    if (!mounted) return;
    if (known == null) return _addItem(barcode: code);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('You already added ${known.name}.')));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_itemsStep,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _itemsStep = false);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(),
              Expanded(
                child: ListView(
                  key: ValueKey(_itemsStep),
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  children: _itemsStep ? _items() : _shopQuestions(),
                ),
              ),
            ],
          ),
          bottomNavigationBar: Padding(
            // Keeps the button above the keyboard.
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: KBottomBar(
              child: _itemsStep
                  ? KPrimaryButton(label: _added.isEmpty ? 'Do this later' : 'Open my shop', onPressed: widget.onDone)
                  : KPrimaryButton(label: 'Next', onPressed: _saveShop),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Container(
        color: KColors.header,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    _itemsStep ? _shop.text.trim() : 'Welcome to Kantemba',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KText.title.copyWith(color: KColors.headerText),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _itemsStep ? 'Now add the things you sell.' : 'It keeps your shop\'s sales, stock and money.',
                  style: KText.body.copyWith(color: KColors.headerMuted),
                ),
              ],
            ),
          ),
        ),
      );

  List<Widget> _shopQuestions() => [
        KField(
          label: 'What is your shop called?',
          controller: _shop,
          capitalization: TextCapitalization.words,
          error: _shopError,
          onChanged: (_) {
            if (_shopError != null) setState(() => _shopError = null);
          },
        ),
        const SizedBox(height: 20),
        KField(
          label: 'What is your name?',
          controller: _owner,
          capitalization: TextCapitalization.words,
          hint: 'You can leave this empty.',
        ),
        const SizedBox(height: 16),
        Center(child: TextButton(onPressed: () => _saveShop(skip: true), child: const Text('Skip for now'))),
      ];

  List<Widget> _items() => [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: KTile(icon: PhosphorIconsDuotone.pencilSimple, label: 'Type an item', onTap: _addItem),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KTile(icon: PhosphorIconsDuotone.barcode, label: 'Scan a barcode', onTap: _scan),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_added.isEmpty)
          Text('Start with the few things you sell most. You can add more any time in My stock.',
              style: KText.hint.copyWith(fontSize: 16))
        else ...[
          KSectionLabel('Added (${_added.length})'),
          for (final i in _added)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MergeSemantics(
                child: KCard(
                  child: Row(
                    children: [
                      Expanded(child: Text(i.name, style: KText.tile.copyWith(fontSize: 17))),
                      const SizedBox(width: 12),
                      Text('${i.stockQty} × ${fmtZMW(i.sellPrice)}',
                          style: KText.body.copyWith(fontFeatures: kTabular)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ];
}
