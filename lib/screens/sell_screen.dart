import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/creditor.dart';
import '../models/item.dart';
import '../models/sale.dart';
import '../models/sale_line_item.dart';
import '../theme.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/kit.dart';
import '../widgets/new_item_sheet.dart';

/// The Sell flow, four plain steps on one screen:
///   1. tap what they're buying   2. how did they pay?
///   3. (cash only) what did they give you?   4. sale saved — give change / undo.
/// "Pay later" is a credit sale: pick or add the person who will owe you.
class SellScreen extends StatefulWidget {
  const SellScreen({super.key});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

enum _Step { items, pay, cash, done }

class _SellScreenState extends State<SellScreen> {
  _Step _step = _Step.items;

  // Basket: item id -> how many. Insertion order is kept for the summary.
  final Map<int, int> _qty = {};
  final Map<int, Item> _known = {};

  List<Item> _tiles = [];
  bool _loaded = false;
  final _searchCtrl = TextEditingController();
  List<Item> _results = [];

  bool _saving = false;

  // Filled in once the sale is saved.
  int? _saleId;
  PaymentMethod? _method;
  double _change = 0;
  String? _customerName;
  double? _customerOwes;

  double get _total => _qty.entries.fold(0, (s, e) => s + (_known[e.key]!.sellPrice * e.value));
  int get _count => _qty.values.fold(0, (s, q) => s + q);

  @override
  void initState() {
    super.initState();
    _loadTiles();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTiles() async {
    final items = await DatabaseHelper.instance.getSellTileItems();
    if (!mounted) return;
    setState(() {
      _tiles = items;
      for (final i in items) {
        _known[i.id!] = i;
      }
      _loaded = true;
    });
  }

  // ---------------------------------------------------------------- basket

  void _addOne(Item item) {
    setState(() {
      _known[item.id!] = item;
      _qty[item.id!] = (_qty[item.id!] ?? 0) + 1;
    });
  }

  void _setQty(int itemId, int q) {
    setState(() {
      if (q <= 0) {
        _qty.remove(itemId);
      } else {
        _qty[itemId] = q;
      }
    });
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

  Future<void> _scan() async {
    final code = await Navigator.push<String?>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || !mounted) return;
    final item = await DatabaseHelper.instance.getItemByBarcode(code);
    if (!mounted) return;
    if (item != null) {
      _addOne(item);
      _say('${item.name} added');
    } else {
      await _addNewItem(barcode: code);
    }
  }

  Future<void> _addNewItem({String? barcode}) async {
    final result = await showNewItemSheet(context, barcode: barcode, name: barcode == null ? _searchCtrl.text : null);
    if (result == null || !mounted) return;
    setState(() {
      _known[result.item.id!] = result.item;
      _qty[result.item.id!] = (_qty[result.item.id!] ?? 0) + 1;
      _tiles = [..._tiles, result.item];
    });
    _clearSearch();
    _say('${result.item.name} added');
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  // ---------------------------------------------------------------- saving

  Future<void> _save(PaymentMethod method, {double? received, int? creditorId, String? customerName}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final total = _total;
    final lines = _qty.entries
        .map(
            (e) => SaleLineItem(saleId: 0, itemId: e.key, quantity: e.value, unitPriceAtSale: _known[e.key]!.sellPrice))
        .toList();
    final isCash = method == PaymentMethod.cash;
    final got = isCash ? (received ?? total) : (method == PaymentMethod.credit ? 0.0 : total);
    final change = isCash ? (got - total).clamp(0, double.infinity).toDouble() : 0.0;

    final id = await DatabaseHelper.instance.createSale(
      paymentMethod: method,
      lines: lines,
      amountReceived: got,
      changeGiven: change,
      creditorId: creditorId,
    );
    double? owes;
    if (creditorId != null) {
      owes = (await DatabaseHelper.instance.getCreditorById(creditorId))?.amountOwed;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saleId = id;
      _method = method;
      _change = change;
      _customerName = customerName;
      _customerOwes = owes;
      _step = _Step.done;
    });
  }

  Future<void> _payLater() async {
    final picked = await Navigator.push<Creditor>(
      context,
      MaterialPageRoute(builder: (_) => _PickPersonScreen(total: _total)),
    );
    if (picked == null || !mounted) return;
    await _save(PaymentMethod.credit, creditorId: picked.id, customerName: picked.name);
  }

  Future<void> _otherAmount() async {
    final total = _total;
    final ctrl = TextEditingController();
    String? error;
    final value = await showDialog<double>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('How much did they give you?', style: KText.title.copyWith(fontSize: 22)),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: KText.money(size: 28),
            decoration: InputDecoration(prefixText: 'K ', errorText: error),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () {
                final v = double.tryParse(ctrl.text.replaceAll(',', '').trim());
                if (v == null) {
                  setLocal(() => error = 'Type an amount, like 100');
                } else if (v < total) {
                  setLocal(() => error = "That's less than ${fmtZMW(total)}. Check the amount.");
                } else {
                  Navigator.pop(ctx, v);
                }
              },
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
    if (value != null) await _save(PaymentMethod.cash, received: value);
  }

  Future<void> _undo() async {
    final ok = await kConfirm(
      context,
      title: 'Undo this sale?',
      message: _method == PaymentMethod.credit
          ? 'The items go back into your stock, and ${_customerName ?? 'they'} will no longer owe you for them.'
          : _method == PaymentMethod.cash
              ? 'The items go back into your stock. Give them back their ${fmtZMW(_total)}.'
              : 'The items go back into your stock. Send back the ${fmtZMW(_total)} they paid you.',
      confirmLabel: 'Undo sale',
      cancelLabel: 'Keep the sale',
      destructive: true,
    );
    if (!ok || _saleId == null) return;
    await DatabaseHelper.instance.deleteSale(_saleId!);
    if (!mounted) return;
    _say('Sale undone. The items are back in your stock.');
    Navigator.pop(context);
  }

  void _nextCustomer() {
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SellScreen()));
  }

  // ---------------------------------------------------------------- navigation

  Future<void> _back() async {
    switch (_step) {
      case _Step.items:
        if (_qty.isEmpty) {
          Navigator.pop(context);
          return;
        }
        final leave = await kConfirm(
          context,
          title: 'Stop this sale?',
          message: 'Nothing has been saved yet. The basket will be emptied.',
          confirmLabel: 'Stop sale',
          cancelLabel: 'Keep selling',
        );
        if (leave && mounted) Navigator.pop(context);
      case _Step.pay:
        setState(() => _step = _Step.items);
      case _Step.cash:
        setState(() => _step = _Step.pay);
      case _Step.done:
        Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _step == _Step.done
              ? null
              : IconButton(
                  tooltip: 'Back',
                  icon: const KIcon(PhosphorIconsBold.arrowLeft, color: KColors.headerText),
                  onPressed: _back,
                ),
          automaticallyImplyLeading: false,
          title: Text(_step == _Step.done ? 'Sale saved' : 'Sell'),
        ),
        body: switch (_step) {
          _Step.items => _itemsStep(),
          _Step.pay => _payStep(),
          _Step.cash => _cashStep(),
          _Step.done => _doneStep(),
        },
        bottomNavigationBar: _step == _Step.items
            ? KBottomBar(
                // The basket line lives down here, not above the tiles, so
                // the tiles never jump while someone is tapping quickly.
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_qty.isNotEmpty) ...[_basketSummary(), const SizedBox(height: 10)],
                    KPrimaryButton(
                      label: _qty.isEmpty ? 'Tap what they are buying' : 'Next · ${fmtZMW(_total)}',
                      onPressed: _qty.isEmpty ? null : () => setState(() => _step = _Step.pay),
                    ),
                  ],
                ),
              )
            : null,
      ),
    );
  }

  // ---------------------------------------------------------------- step 1

  Widget _itemsStep() {
    final searching = _searchCtrl.text.trim().isNotEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('What are they buying?', style: KText.title),
        const SizedBox(height: 4),
        Text('Tap once for each one.', style: KText.hint.copyWith(fontSize: 16)),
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
            hintText: 'Find another item',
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
        if (searching) ..._searchResults() else ..._tileGrid(),
      ],
    );
  }

  Widget _basketSummary() {
    final names =
        _qty.entries.map((e) => e.value > 1 ? '${_known[e.key]!.name} ×${e.value}' : _known[e.key]!.name).join(', ');
    return Material(
      color: KColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _openBasket,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: KColors.hairline),
          ),
          child: Row(
            children: [
              const KIcon(PhosphorIconsDuotone.basket),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_count == 1 ? '1 thing in the basket' : '$_count things in the basket',
                        style: KText.tile.copyWith(fontSize: 16)),
                    Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: KText.hint),
                  ],
                ),
              ),
              Text('See all', style: KText.body.copyWith(color: KColors.icon, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openBasket() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void set(int id, int q) {
            _setQty(id, q);
            setSheet(() {});
            if (_qty.isEmpty) Navigator.pop(ctx);
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('In the basket', style: KText.title),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final e in _qty.entries.toList())
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(_known[e.key]!.name, style: KText.tile.copyWith(fontSize: 17)),
                                      Text(fmtZMW(_known[e.key]!.sellPrice * e.value), style: KText.hint),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Take one off',
                                  icon: const KIcon(PhosphorIconsBold.minus),
                                  onPressed: () => set(e.key, e.value - 1),
                                ),
                                SizedBox(
                                  width: 36,
                                  child: Text('${e.value}', textAlign: TextAlign.center, style: KText.money()),
                                ),
                                IconButton(
                                  tooltip: 'Add one more',
                                  icon: const KIcon(PhosphorIconsBold.plus),
                                  onPressed: () => set(e.key, e.value + 1),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  KPrimaryButton(label: 'Done', onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _tileGrid() {
    if (!_loaded) {
      return const [Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))];
    }
    if (_tiles.isEmpty) {
      return [
        const SizedBox(height: 24),
        Text('You have no items yet.', style: KText.tile),
        const SizedBox(height: 4),
        Text('Add the things you sell, then tap them here.', style: KText.hint.copyWith(fontSize: 16)),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: () => _addNewItem(), child: const Text('Add an item')),
      ];
    }
    final rows = <Widget>[];
    for (var i = 0; i < _tiles.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _itemTile(_tiles[i])),
              const SizedBox(width: 12),
              Expanded(child: i + 1 < _tiles.length ? _itemTile(_tiles[i + 1]) : const SizedBox()),
            ],
          ),
        ),
      ));
    }
    return rows;
  }

  Widget _itemTile(Item item) {
    final n = _qty[item.id!] ?? 0;
    // The minus button sits on top of the tile, outside the tile's own
    // semantics, so TalkBack can reach both "add one" and "take one off".
    return Stack(
      // Fill the row's height so prices line up across a row.
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Semantics(
            button: true,
            label: '${item.name}, ${fmtZMW(item.sellPrice)}${n > 0 ? ', $n in basket' : ''}. Tap to add one',
            onTap: () => _addOne(item),
            excludeSemantics: true,
            child: Material(
              color: KColors.tile,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _addOne(item),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: n > 0 ? KColors.header : Colors.transparent, width: 2.5),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Visible content; taps fall through to the tile underneath.
        IgnorePointer(
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 112),
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(item.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: KText.tile),
                      ),
                      if (n > 0) KCountBadge(n),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(child: Text(fmtZMW(item.sellPrice), style: KText.money(size: 19))),
                      const SizedBox(width: 48, height: 48),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (n > 0)
          Positioned(
            right: 8,
            bottom: 8,
            child: IconButton(
              tooltip: 'Take one ${item.name} off',
              icon: const KIcon(PhosphorIconsBold.minus, color: KColors.ink),
              onPressed: () => _setQty(item.id!, n - 1),
            ),
          ),
      ],
    );
  }

  List<Widget> _searchResults() {
    final q = _searchCtrl.text.trim();
    return [
      for (final item in _results)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: KColors.surface,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                _addOne(item);
                _say('${item.name} added');
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: KColors.hairline),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(item.name, style: KText.tile.copyWith(fontSize: 17))),
                    if ((_qty[item.id!] ?? 0) > 0) ...[KCountBadge(_qty[item.id!]!), const SizedBox(width: 10)],
                    Text(fmtZMW(item.sellPrice), style: KText.money(size: 18)),
                  ],
                ),
              ),
            ),
          ),
        ),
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

  // ---------------------------------------------------------------- step 2

  Widget _payStep() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('How did they pay?', style: KText.title),
        const SizedBox(height: 4),
        Text('${fmtZMW(_total)} total', style: KText.money(size: 22)),
        const SizedBox(height: 20),
        if (_saving) const LinearProgressIndicator(),
        _pair(
          KTile(
            icon: PhosphorIconsDuotone.money,
            label: 'Cash',
            iconSize: 44,
            onTap: _saving ? null : () => setState(() => _step = _Step.cash),
          ),
          KTile(
            icon: PhosphorIconsDuotone.deviceMobile,
            label: 'Airtel Money',
            iconSize: 44,
            onTap: _saving ? null : () => _save(PaymentMethod.airtelMoney),
          ),
        ),
        const SizedBox(height: 12),
        _pair(
          KTile(
            icon: PhosphorIconsDuotone.deviceMobile,
            label: 'MTN MoMo',
            iconSize: 44,
            onTap: _saving ? null : () => _save(PaymentMethod.mtnMomo),
          ),
          KTile(
            icon: PhosphorIconsDuotone.notebook,
            label: 'Pay later',
            sublabel: 'They will owe you',
            iconSize: 44,
            onTap: _saving ? null : _payLater,
          ),
        ),
      ],
    );
  }

  Widget _pair(Widget a, Widget b) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)],
        ),
      );

  // ---------------------------------------------------------------- step 3

  /// Amounts a customer is likely to hand over: the total rounded up to the
  /// next K5, K10, K20, K50, K100… — the four smallest above the total.
  static List<double> noteOptions(double total) {
    const steps = [5, 10, 20, 50, 100, 200, 500, 1000];
    final out = <double>{};
    for (final n in steps) {
      final up = (total / n).ceil() * n.toDouble();
      if (up > total) out.add(up);
    }
    final list = out.toList()..sort();
    return list.take(4).toList();
  }

  Widget _cashStep() {
    final total = _total;
    final notes = noteOptions(total);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('They gave you', style: KText.title),
        const SizedBox(height: 4),
        Text('${fmtZMW(total)} total', style: KText.money(size: 22)),
        const SizedBox(height: 20),
        if (_saving) const LinearProgressIndicator(),
        KTile(
          icon: PhosphorIconsDuotone.checkCircle,
          label: 'Exact amount',
          sublabel: '${fmtZMW(total)} · no change',
          minHeight: 88,
          onTap: _saving ? null : () => _save(PaymentMethod.cash, received: total),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < notes.length; i += 2) ...[
          _pair(
            _noteButton(notes[i]),
            i + 1 < notes.length ? _noteButton(notes[i + 1]) : const SizedBox(),
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton(onPressed: _saving ? null : _otherAmount, child: const Text('Other amount')),
      ],
    );
  }

  Widget _noteButton(double amount) {
    return Semantics(
      button: true,
      label: 'They gave ${fmtZMW(amount)}',
      onTap: _saving ? null : () => _save(PaymentMethod.cash, received: amount),
      excludeSemantics: true,
      child: Material(
        color: KColors.tile,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _saving ? null : () => _save(PaymentMethod.cash, received: amount),
          child: Container(
            constraints: const BoxConstraints(minHeight: 88),
            alignment: Alignment.center,
            child: Text(fmtZMW(amount), style: KText.money(size: 30)),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- step 4

  Widget _doneStep() {
    final method = _method!;
    Widget headline;
    switch (method) {
      case PaymentMethod.cash:
        headline = _change > 0
            ? Column(
                children: [
                  Text('Give change', style: KText.title),
                  FittedBox(
                      fit: BoxFit.scaleDown, child: Text(fmtZMW(_change), style: KText.hero.copyWith(fontSize: 64))),
                ],
              )
            : Text('No change to give', style: KText.title);
      case PaymentMethod.airtelMoney:
      case PaymentMethod.mtnMomo:
        headline = Text('Paid with ${paymentMethodLabel(method)}', textAlign: TextAlign.center, style: KText.title);
      case PaymentMethod.credit:
        headline = Column(
          children: [
            Text('${_customerName ?? 'They'} now owes you', textAlign: TextAlign.center, style: KText.title),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(fmtZMW(_customerOwes ?? _total),
                  style: KText.hero.copyWith(fontSize: 56, color: KColors.moneyIn)),
            ),
          ],
        );
    }
    final names =
        _qty.entries.map((e) => e.value > 1 ? '${_known[e.key]!.name} ×${e.value}' : _known[e.key]!.name).join(', ');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: KIcon(PhosphorIconsDuotone.checkCircle, size: 72, color: KColors.moneyIn)),
            const SizedBox(height: 12),
            Center(child: headline),
            const SizedBox(height: 16),
            Text(
              '${fmtZMW(_total)} · $names',
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: KText.hint.copyWith(fontSize: 16),
            ),
            const Spacer(),
            KPrimaryButton(label: 'Next customer', icon: PhosphorIconsDuotone.basket, onPressed: _nextCustomer),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Back to home')),
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: KColors.moneyOut),
              onPressed: _undo,
              icon: const KIcon(PhosphorIconsDuotone.arrowCounterClockwise, color: KColors.moneyOut, size: 22),
              label: const Text('Undo this sale'),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Who is paying later?" — pick someone who already has a tab, or add a
/// new person. Returns the chosen [Creditor].
class _PickPersonScreen extends StatefulWidget {
  final double total;
  const _PickPersonScreen({required this.total});

  @override
  State<_PickPersonScreen> createState() => _PickPersonScreenState();
}

class _PickPersonScreenState extends State<_PickPersonScreen> {
  final _ctrl = TextEditingController();
  List<Creditor> _all = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    DatabaseHelper.instance.getCreditors().then((list) {
      if (!mounted) return;
      setState(() {
        _all = list;
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<Creditor> get _shown {
    final q = _ctrl.text.trim().toLowerCase();
    if (q.isEmpty) return _all;
    return _all.where((c) => c.name.toLowerCase().contains(q) || (c.phone ?? '').contains(q)).toList();
  }

  Future<void> _addPerson() async {
    final nameCtrl = TextEditingController(text: _ctrl.text.trim());
    final phoneCtrl = TextEditingController();
    String? error;
    final created = await showDialog<Creditor>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Add someone new', style: KText.title.copyWith(fontSize: 22)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: nameCtrl.text.isEmpty,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: 'Their name', errorText: error),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone number (if you have it)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  setLocal(() => error = 'Type their name');
                  return;
                }
                final phone = phoneCtrl.text.trim();
                final id =
                    await DatabaseHelper.instance.createCreditor(name: name, phone: phone.isEmpty ? null : phone);
                final c = await DatabaseHelper.instance.getCreditorById(id);
                if (ctx.mounted) Navigator.pop(ctx, c);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (created != null && mounted) Navigator.pop(context, created);
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    return Scaffold(
      appBar: AppBar(title: const Text('Pay later')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text('Who will pay later?', style: KText.title),
          const SizedBox(height: 4),
          Text('${fmtZMW(widget.total)} will be added to what they owe you.', style: KText.hint.copyWith(fontSize: 16)),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Name or phone',
              prefixIcon: Padding(
                padding: EdgeInsets.only(left: 12, right: 8),
                child: KIcon(PhosphorIconsDuotone.magnifyingGlass),
              ),
              prefixIconConstraints: BoxConstraints(minWidth: 48, minHeight: 48),
            ),
          ),
          const SizedBox(height: 12),
          KTile(
            icon: PhosphorIconsDuotone.userPlus,
            label: _ctrl.text.trim().isEmpty ? 'Add someone new' : 'Add “${_ctrl.text.trim()}”',
            minHeight: 80,
            onTap: _addPerson,
          ),
          const SizedBox(height: 12),
          if (!_loaded) const Center(child: CircularProgressIndicator()),
          for (final c in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: KColors.surface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.pop(context, c),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 64),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: KColors.hairline),
                    ),
                    child: Row(
                      children: [
                        const KIcon(PhosphorIconsDuotone.user),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name, style: KText.tile.copyWith(fontSize: 17)),
                              if (c.phone != null && c.phone!.isNotEmpty) Text(c.phone!, style: KText.hint),
                            ],
                          ),
                        ),
                        if (c.amountOwed > 0) ...[
                          Text('owes ', style: KText.hint),
                          Text(fmtZMW(c.amountOwed), style: KText.money(size: 18, color: KColors.moneyIn)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
