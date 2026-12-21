import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/item.dart';
import '../models/purchase.dart';
import '../models/purchase_line_item.dart';
import '../theme.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/kit.dart';
import '../widgets/new_item_sheet.dart';

/// Buy stock: add what came in (tap a usual item, search or scan), say how
/// many and what each one cost (last time's cost is filled in), pick how it
/// was paid for, save. Today's purchases are listed below with an undo.
class BuyStockScreen extends StatefulWidget {
  const BuyStockScreen({super.key});

  @override
  State<BuyStockScreen> createState() => _BuyStockScreenState();
}

class _Line {
  final Item item;
  int qty;
  double cost;
  _Line(this.item, this.qty, this.cost);
  double get total => qty * cost;
}

class _BuyStockScreenState extends State<BuyStockScreen> {
  final List<_Line> _lines = [];
  PaidWith _paidWith = PaidWith.shopCash;

  List<Item> _usual = [];
  List<PurchaseSummary> _today = [];
  bool _loaded = false;
  bool _saving = false;

  // Costs as they were before each purchase saved on this screen, so an
  // undo can put them back exactly: purchase id → (item id → old cost).
  final Map<int, Map<int, double>> _oldCosts = {};

  final _searchCtrl = TextEditingController();
  List<Item> _results = [];

  double get _total => _lines.fold(0, (s, l) => s + l.total);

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

  Future<void> _load() async {
    final db = DatabaseHelper.instance;
    final now = DateTime.now();
    final usual = await db.getSellTileItems(limit: 10);
    final today = await db.getPurchasesSince(DateTime(now.year, now.month, now.day));
    if (!mounted) return;
    setState(() {
      _usual = usual;
      _today = today;
      _loaded = true;
    });
  }

  // ---------------------------------------------------------------- adding

  Future<void> _pick(Item item) async {
    final i = _lines.indexWhere((l) => l.item.id == item.id);
    final existing = i >= 0 ? _lines[i] : null;
    final got = await _askHowMany(
      context,
      item,
      qty: existing?.qty,
      cost: existing?.cost ?? (item.costPrice > 0 ? item.costPrice : null),
    );
    if (got == null || !mounted) return;
    setState(() {
      if (existing != null) {
        existing
          ..qty = got.qty
          ..cost = got.cost;
      } else {
        _lines.add(_Line(item, got.qty, got.cost));
      }
    });
    _clearSearch();
  }

  Future<void> _addNewItem({String? barcode}) async {
    // Saved with no stock: the purchase adds the quantity, once.
    final result = await showNewItemSheet(
      context,
      barcode: barcode,
      name: barcode == null ? _searchCtrl.text : null,
      includeCost: true,
      saveStock: false,
    );
    if (result == null || !mounted) return;
    setState(() => _lines.add(_Line(result.item, result.qty, result.item.costPrice)));
    _clearSearch();
    _load();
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
      await _pick(item);
    } else {
      await _addNewItem(barcode: code);
    }
  }

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }
    final items = await DatabaseHelper.instance.getItems(query: q.trim());
    if (mounted && _searchCtrl.text == q) setState(() => _results = items);
  }

  void _clearSearch() {
    _searchCtrl.clear();
    FocusScope.of(context).unfocus();
    setState(() => _results = []);
  }

  // ---------------------------------------------------------------- saving

  Future<void> _save() async {
    if (_lines.isEmpty || _saving) return;
    setState(() => _saving = true);
    final lines = _lines
        .map((l) => PurchaseLineItem(purchaseId: 0, itemId: l.item.id!, quantity: l.qty, unitCostAtPurchase: l.cost))
        .toList();
    final total = _total;
    final oldCosts = {for (final l in _lines) l.item.id!: l.item.costPrice};
    final id = await DatabaseHelper.instance.createPurchase(lines: lines, paidWith: _paidWith);
    _oldCosts[id] = oldCosts;
    if (!mounted) return;
    setState(() {
      _saving = false;
      _lines.clear();
      _paidWith = PaidWith.shopCash;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Saved. ${fmtZMW(total)} of stock added to My stock.'),
        duration: const Duration(seconds: 6),
        persist: false, // messages with a button otherwise stay up for good
        action: SnackBarAction(label: 'Undo', onPressed: () => _undoNow(id)),
      ));
    _load();
  }

  /// Undo straight from the "Saved" message: no question, it was just saved.
  Future<void> _undoNow(int purchaseId) async {
    await DatabaseHelper.instance.deletePurchase(purchaseId, oldCosts: _oldCosts.remove(purchaseId) ?? const {});
    if (!mounted) return;
    _say('Undone. Your stock is back to how it was.');
    _load();
  }

  Future<void> _undo(PurchaseSummary p) async {
    final ok = await kConfirm(
      context,
      title: 'Undo this?',
      message: 'Use this if it was saved by mistake. ${p.what} will come off your stock.',
      confirmLabel: 'Undo',
      destructive: true,
    );
    if (!ok) return;
    await DatabaseHelper.instance.deletePurchase(p.purchase.id!, oldCosts: _oldCosts.remove(p.purchase.id) ?? const {});
    if (!mounted) return;
    _say('Undone. Your stock is back to how it was.');
    _load();
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _back() async {
    if (_lines.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final leave = await kConfirm(
      context,
      title: 'Leave without saving?',
      message: 'What you added here will not be saved.',
      confirmLabel: 'Leave',
      cancelLabel: 'Stay',
    );
    if (leave && mounted) Navigator.pop(context);
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final searching = _searchCtrl.text.trim().isNotEmpty;
    return PopScope(
      canPop: _lines.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Buy stock')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text('What did you buy?', style: KText.title),
            const SizedBox(height: 4),
            Text('Tap an item, then choose how many.', style: KText.hint.copyWith(fontSize: 16)),
            const SizedBox(height: 16),
            TextField(
              controller: _searchCtrl,
              onChanged: (v) {
                setState(() {});
                _search(v);
              },
              textInputAction: TextInputAction.search,
              style: KText.body,
              decoration: InputDecoration(
                hintText: 'Find an item',
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 12, right: 8),
                  child: KIcon(PhosphorIconsDuotone.magnifyingGlass),
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                suffixIcon: searching
                    ? IconButton(
                        tooltip: 'Clear',
                        icon: const KIcon(PhosphorIconsBold.x, color: KColors.muted, size: 20),
                        onPressed: _clearSearch,
                      )
                    : IconButton(
                        tooltip: 'Scan a barcode',
                        icon: const KIcon(PhosphorIconsDuotone.barcode, size: 28),
                        onPressed: _scan,
                      ),
              ),
            ),
            const SizedBox(height: 16),
            if (searching)
              ..._searchResults()
            else ...[
              if (_lines.isNotEmpty) ..._basket(),
              ..._usualItems(),
              if (_today.isNotEmpty) ..._todayList(),
            ],
          ],
        ),
        bottomNavigationBar: KBottomBar(
          child: KPrimaryButton(
            label: _lines.isEmpty ? 'Add what you bought' : 'Save · ${fmtZMW(_total)}',
            onPressed: _lines.isEmpty || _saving ? null : _save,
          ),
        ),
      ),
    );
  }

  List<Widget> _basket() {
    return [
      const KSectionLabel('You bought'),
      for (final l in _lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: KCard(
            onTap: () => _pick(l.item),
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '${l.item.name}, ${l.qty} at ${fmtZMW(l.cost)} each, ${fmtZMW(l.total)}. Tap to change',
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.item.name, style: KText.tile.copyWith(fontSize: 17)),
                        Text('${l.qty} × ${fmtZMW(l.cost)}', style: KText.hint.copyWith(fontFeatures: kTabular)),
                      ],
                    ),
                  ),
                ),
                Text(fmtZMW(l.total), style: KText.money(size: 18)),
                IconButton(
                  tooltip: 'Take ${l.item.name} off',
                  icon: const KIcon(PhosphorIconsBold.x, color: KColors.muted, size: 20),
                  onPressed: () => setState(() => _lines.remove(l)),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      const KSectionLabel('Paid with'),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: KTile(
                icon: PhosphorIconsDuotone.money,
                label: 'Shop cash',
                minHeight: 96,
                selected: _paidWith == PaidWith.shopCash,
                onTap: () => setState(() => _paidWith = PaidWith.shopCash),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KTile(
                icon: PhosphorIconsDuotone.deviceMobile,
                label: 'Mobile money',
                minHeight: 96,
                selected: _paidWith == PaidWith.mobileMoney,
                onTap: () => setState(() => _paidWith = PaidWith.mobileMoney),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
    ];
  }

  Widget _itemRow(Item item) {
    final added = _lines.any((l) => l.item.id == item.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: '${item.name}. ${item.costPrice > 0 ? 'Last time ${fmtZMW(item.costPrice)} each. ' : ''}'
            'You have ${item.stockQty}.${added ? ' Added.' : ''}',
        onTap: () => _pick(item),
        excludeSemantics: true,
        child: KCard(
          onTap: () => _pick(item),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: KText.tile.copyWith(fontSize: 17)),
                    Text(
                      item.costPrice > 0
                          ? 'Last time ${fmtZMW(item.costPrice)} each · you have ${item.stockQty}'
                          : 'You have ${item.stockQty}',
                      style: KText.hint.copyWith(fontFeatures: kTabular),
                    ),
                  ],
                ),
              ),
              KIcon(added ? PhosphorIconsDuotone.checkCircle : PhosphorIconsBold.plus,
                  color: added ? KColors.moneyIn : KColors.icon, size: added ? 28 : 22),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _usualItems() {
    if (!_loaded) {
      return const [Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))];
    }
    return [
      const KSectionLabel('Your items'),
      if (_usual.isEmpty) ...[
        Text('You have no items yet.', style: KText.body),
        const SizedBox(height: 12),
      ],
      for (final item in _usual) _itemRow(item),
      const SizedBox(height: 4),
      OutlinedButton.icon(
        onPressed: () => _addNewItem(),
        icon: const KIcon(PhosphorIconsBold.plus, size: 22),
        label: const Text('Add a new item'),
      ),
      const SizedBox(height: 20),
    ];
  }

  List<Widget> _searchResults() {
    final q = _searchCtrl.text.trim();
    return [
      for (final item in _results) _itemRow(item),
      if (_results.isEmpty) ...[
        const SizedBox(height: 8),
        Text('Nothing called “$q” yet.', style: KText.body),
        const SizedBox(height: 12),
      ],
      OutlinedButton.icon(
        onPressed: () => _addNewItem(),
        icon: const KIcon(PhosphorIconsBold.plus, size: 22),
        label: const Text('Add a new item'),
      ),
    ];
  }

  List<Widget> _todayList() {
    return [
      const KSectionLabel('Bought today'),
      for (final p in _today)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: KCard(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.what, maxLines: 2, overflow: TextOverflow.ellipsis, style: KText.body),
                      Text('${fmtTime(p.purchase.timestamp)} · ${paidWithLabel(p.purchase.paidWith)}',
                          style: KText.hint),
                    ],
                  ),
                ),
                Text(fmtZMW(p.purchase.totalAmount), style: KText.money(size: 18, color: KColors.moneyOut)),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: KColors.moneyOut, minimumSize: const Size(64, 48)),
                  onPressed: () => _undo(p),
                  child: Semantics(label: 'Undo ${p.what}', excludeSemantics: true, child: const Text('Undo')),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

/// "How many?" sheet for one item: quantity with −/+ and the cost of each,
/// with the total worked out as they type.
Future<({int qty, double cost})?> _askHowMany(BuildContext context, Item item, {int? qty, double? cost}) {
  return showModalBottomSheet<({int qty, double cost})>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _HowManySheet(item: item, qty: qty, cost: cost),
  );
}

class _HowManySheet extends StatefulWidget {
  final Item item;
  final int? qty;
  final double? cost;
  const _HowManySheet({required this.item, this.qty, this.cost});

  @override
  State<_HowManySheet> createState() => _HowManySheetState();
}

class _HowManySheetState extends State<_HowManySheet> {
  late final _qtyCtrl = TextEditingController(text: '${widget.qty ?? 1}');
  late final _costCtrl = TextEditingController(text: widget.cost == null ? '' : plainAmount(widget.cost!));
  String? _qtyError;
  String? _costError;

  // Tapping a box selects what's in it, so typing replaces the number
  // instead of adding to it ("1" + typing 20 must give 20, not 120).
  late final _qtyFocus = _selectAllOnFocus(_qtyCtrl);
  late final _costFocus = _selectAllOnFocus(_costCtrl);

  FocusNode _selectAllOnFocus(TextEditingController c) {
    final f = FocusNode();
    f.addListener(() {
      if (f.hasFocus) c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
    });
    return f;
  }

  int? get _qty => int.tryParse(_qtyCtrl.text.trim());
  double? get _cost => double.tryParse(_costCtrl.text.replaceAll(',', '').trim());

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _costCtrl.dispose();
    _qtyFocus.dispose();
    _costFocus.dispose();
    super.dispose();
  }

  void _step(int by) {
    final next = ((_qty ?? 0) + by).clamp(1, 99999);
    setState(() {
      _qtyCtrl.text = '$next';
      _qtyError = null;
    });
  }

  void _done() {
    final q = _qty;
    final c = _cost;
    setState(() {
      _qtyError = (q == null || q < 1) ? 'Type how many, like 10' : null;
      _costError = (c == null || c <= 0) ? 'Type what one cost, like 12' : null;
    });
    if (_qtyError == null && _costError == null) Navigator.pop(context, (qty: q!, cost: c!));
  }

  @override
  Widget build(BuildContext context) {
    final q = _qty;
    final c = _cost;
    final total = (q != null && c != null) ? q * c : null;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.item.name, style: KText.title),
              Text('You have ${widget.item.stockQty} now.', style: KText.hint.copyWith(fontSize: 16)),
              const SizedBox(height: 20),
              Text('How many did you buy?', style: KText.tile.copyWith(fontSize: 17)),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton.outlined(
                    tooltip: 'One less',
                    iconSize: 24,
                    constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                    icon: const KIcon(PhosphorIconsBold.minus, color: KColors.ink),
                    onPressed: () => _step(-1),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      label: 'How many did you buy',
                      child: TextField(
                        controller: _qtyCtrl,
                        focusNode: _qtyFocus,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: KText.money(size: 28),
                        onChanged: (_) => setState(() => _qtyError = null),
                        decoration: InputDecoration(errorText: _qtyError, errorMaxLines: 2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton.outlined(
                    tooltip: 'One more',
                    iconSize: 24,
                    constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                    icon: const KIcon(PhosphorIconsBold.plus, color: KColors.ink),
                    onPressed: () => _step(1),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text('What did one cost?', style: KText.tile.copyWith(fontSize: 17)),
              const SizedBox(height: 8),
              Semantics(
                label: 'What did one cost, in kwacha',
                child: TextField(
                  controller: _costCtrl,
                  focusNode: _costFocus,
                  autofocus: widget.cost == null,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: KText.money(size: 28),
                  onChanged: (_) => setState(() => _costError = null),
                  decoration: InputDecoration(
                    prefixIcon: kMoneyPrefix,
                    prefixIconConstraints: kMoneyPrefixConstraints,
                    errorText: _costError,
                    errorMaxLines: 2,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Live region: a screen reader reads the new total as it changes.
              Semantics(
                liveRegion: true,
                child: Text(total == null ? ' ' : 'Total ${fmtZMW(total)}', style: KText.money(size: 22)),
              ),
              const SizedBox(height: 16),
              KPrimaryButton(label: widget.qty == null ? 'Add' : 'Change', onPressed: _done),
            ],
          ),
        ),
      ),
    );
  }
}
