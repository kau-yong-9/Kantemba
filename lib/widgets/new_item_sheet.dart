import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../theme.dart';
import '../models/item.dart';
import '../db/database_helper.dart';
import 'barcode_scanner_sheet.dart';
import 'kit.dart';

/// Opt-in, non-blocking product name lookup for an unrecognized barcode
/// (blueprint section 3's one deliberate offline-first exception). Tries a
/// free, keyless barcode database with a short timeout. If there's no
/// connection, or nothing is found, this returns null quickly and the sheet
/// stays blank as normal — price and quantity are always entered manually
/// regardless, since those are shop-specific.
Future<String?> _lookupProductName(String barcode) async {
  try {
    final res = await http
        .get(Uri.parse('https://world.openfoodfacts.org/api/v2/product/$barcode.json?fields=product_name'))
        .timeout(const Duration(seconds: 3));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      final name = data['product']?['product_name'] as String?;
      if (name != null && name.trim().isNotEmpty) return name.trim();
    }
  } catch (_) {
    // No connection, timeout, or bad response — fail silently. Never blocks.
  }
  return null;
}

/// The "New item" bottom sheet: name, sell price, how many — and what one
/// cost when [includeCost] is true. Saves to My stock and returns the
/// created Item plus the quantity, so the caller can add it to the current
/// basket in the same motion.
///
/// With [saveStock] false the item is saved with no stock: the caller adds
/// the quantity itself (Buy stock does, through the purchase), so it is
/// never counted twice.
Future<({Item item, int qty})?> showNewItemSheet(
  BuildContext context, {
  String? barcode,
  String? name,
  bool includeCost = false,
  bool saveStock = true,
}) {
  return showModalBottomSheet<({Item item, int qty})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true, // the full form is tall: stay below the camera
    builder: (_) => _ItemSheet(barcode: barcode, name: name, includeCost: includeCost, saveStock: saveStock),
  );
}

/// The same sheet for an item already in My stock. Returns the saved item.
Future<Item?> showEditItemSheet(BuildContext context, Item item) async {
  final r = await showModalBottomSheet<({Item item, int qty})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true, // the full form is tall: stay below the camera
    builder: (_) => _ItemSheet(existing: item, includeCost: true, saveStock: true),
  );
  return r?.item;
}

class _ItemSheet extends StatefulWidget {
  final Item? existing;
  final String? barcode;
  final String? name;
  final bool includeCost;
  final bool saveStock;
  const _ItemSheet({this.existing, this.barcode, this.name, required this.includeCost, required this.saveStock});

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late final Item? _old = widget.existing;
  late final _name = TextEditingController(text: _old?.name ?? widget.name?.trim() ?? '');
  late final _sell = TextEditingController(text: _old == null ? '' : plainAmount(_old!.sellPrice));
  late final _cost =
      TextEditingController(text: _old == null || _old!.costPrice <= 0 ? '' : plainAmount(_old!.costPrice));
  // Selling or buying right now: at least one. Counting stock: ask.
  late final _qty = TextEditingController(
      text: _old != null ? '${_old!.stockQty}' : (widget.includeCost && widget.saveStock ? '' : '1'));
  late final _warnAt = TextEditingController(text: '${_old?.lowStockThreshold ?? 5}');
  late final _barcode = TextEditingController(text: _old?.barcode ?? widget.barcode ?? '');

  // Tapping a number box selects what's in it, so typing replaces it.
  late final _focus = {
    for (final c in [_sell, _cost, _qty, _warnAt]) c: _selectAllOnFocus(c),
  };

  final Map<TextEditingController, String?> _errors = {};
  final _keys = <TextEditingController, GlobalKey>{};
  bool _looking = false;
  bool _saving = false;

  /// Buy stock: the cost is what was just paid, so it can't be skipped.
  bool get _buying => !widget.saveStock;

  FocusNode _selectAllOnFocus(TextEditingController c) {
    final f = FocusNode();
    f.addListener(() {
      if (f.hasFocus) c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
    });
    return f;
  }

  @override
  void initState() {
    super.initState();
    if (_old == null && widget.barcode != null) _lookUp(widget.barcode!);
  }

  @override
  void dispose() {
    for (final f in _focus.values) {
      f.dispose();
    }
    for (final c in [_name, _sell, _cost, _qty, _warnAt, _barcode]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _lookUp(String code) async {
    setState(() => _looking = true);
    final name = await _lookupProductName(code);
    if (!mounted) return;
    setState(() {
      _looking = false;
      // Never write over a name the person has already typed.
      if (name != null && _name.text.trim().isEmpty) _name.text = name;
    });
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String?>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || !mounted) return;
    setState(() {
      _barcode.text = code;
      _errors[_barcode] = null;
    });
    if (_name.text.trim().isEmpty) _lookUp(code);
  }

  double? _money(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '').trim());
  int? _count(TextEditingController c) => int.tryParse(c.text.trim());

  void _step(int by) {
    setState(() {
      _qty.text = '${((_count(_qty) ?? 0) + by).clamp(_buying ? 1 : 0, 99999)}';
      _errors[_qty] = null;
    });
  }

  /// The box that needs fixing can be scrolled away or behind the keyboard;
  /// bring it into view, or the button seems to do nothing.
  void _showFirstError() {
    FocusScope.of(context).unfocus();
    final first = _errors.entries.firstWhere((e) => e.value != null).key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _keys[first]?.currentContext;
      if (box != null) {
        Scrollable.ensureVisible(box, alignment: 0.3, duration: const Duration(milliseconds: 250));
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final db = DatabaseHelper.instance;
    final name = _name.text.trim();
    final sell = _money(_sell);
    final cost = _money(_cost);
    final qty = _count(_qty);
    final warnAt = _count(_warnAt);
    final code = _barcode.text.trim();
    // A count can already be below zero (sold more than was counted in);
    // leaving it as it is must not block changing the price.
    final qtyOk = qty != null && (qty >= (_buying ? 1 : 0) || qty == _old?.stockQty);

    setState(() {
      _errors
        ..clear()
        ..addAll({
          if (name.isEmpty) _name: 'Type the name, like Sugar 1kg',
          if (sell == null || sell <= 0) _sell: 'Type the price, like 15',
          if (widget.includeCost &&
              (_buying ? (cost == null || cost <= 0) : (_cost.text.trim().isNotEmpty && (cost == null || cost < 0))))
            _cost: 'Type what one cost, like 12',
          if (!qtyOk) _qty: _buying ? 'Type how many, like 10' : 'Type how many, like 10. Type 0 if you have none.',
          if (_old != null && (warnAt == null || warnAt < 0)) _warnAt: 'Type a number, like 5',
        });
    });
    if (_errors.isNotEmpty) return _showFirstError();

    _saving = true;
    try {
      if (code.isNotEmpty) {
        final other = await db.getItemByBarcode(code);
        if (!mounted) return;
        if (other != null && other.id != _old?.id) {
          setState(() => _errors[_barcode] = '${other.name} already has this barcode.');
          return _showFirstError();
        }
      }
      final item = Item(
        id: _old?.id,
        name: name,
        barcode: code.isEmpty ? null : code,
        costPrice: cost ?? 0,
        sellPrice: sell!,
        stockQty: widget.saveStock ? qty! : 0,
        lowStockThreshold: _old != null ? warnAt! : (await db.getBusiness()).lowStockThresholdDefault,
        usageCount: _old?.usageCount ?? 0,
        createdAt: _old?.createdAt,
      );
      var id = _old?.id;
      if (id == null) {
        id = await db.insertItem(item);
      } else {
        await db.updateItem(item);
      }
      if (mounted) Navigator.pop(context, (item: item.copyWith(id: id), qty: qty!));
    } finally {
      _saving = false;
    }
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(_old == null ? 'New item' : 'Change ${_old!.name}', style: KText.title),
                  ),
                ),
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
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Inside the box, so the form doesn't jump when the look-up ends.
                  _question('What is it called?', _name,
                      capitalise: true, placeholder: _looking ? 'Looking for the name…' : null),
                  _question('What do you sell one for?', _sell, money: true),
                  if (widget.includeCost)
                    _question('What did one cost you?', _cost,
                        money: true,
                        hint: _buying || (_old?.costPrice ?? 0) > 0 ? null : "Leave it empty if you don't know."),
                  _howMany(),
                  if (_old != null) _question('Warn me when this many are left', _warnAt, number: true),
                  _question('Barcode, if it has one', _barcode,
                      number: true,
                      suffix: IconButton(
                        tooltip: 'Scan the barcode',
                        icon: const KIcon(PhosphorIconsDuotone.barcode),
                        onPressed: _scan,
                      )),
                ],
              ),
            )),
            const SizedBox(height: 16),
            // Always in view, however long the form or tall the keyboard.
            KPrimaryButton(label: _old == null ? 'Add' : 'Save', onPressed: _save),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: ExcludeSemantics(child: Text(text, style: KText.tile.copyWith(fontSize: 17))),
      );

  Widget _question(
    String text,
    TextEditingController ctrl, {
    bool money = false,
    bool number = false,
    bool capitalise = false,
    String? hint,
    String? placeholder,
    Widget? suffix,
  }) {
    return Column(
      key: _keys.putIfAbsent(ctrl, GlobalKey.new),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(text),
        Semantics(
          label: money ? '$text In kwacha' : text,
          child: TextField(
            controller: ctrl,
            focusNode: _focus[ctrl],
            keyboardType: money
                ? const TextInputType.numberWithOptions(decimal: true)
                : (number ? TextInputType.number : TextInputType.text),
            textCapitalization: capitalise ? TextCapitalization.sentences : TextCapitalization.none,
            style: money ? KText.money(size: 28) : KText.body.copyWith(fontSize: 18),
            onChanged: (_) => setState(() => _errors[ctrl] = null),
            decoration: InputDecoration(
              prefixIcon: money ? kMoneyPrefix : null,
              prefixIconConstraints: money ? kMoneyPrefixConstraints : null,
              suffixIcon: suffix,
              hintText: placeholder,
              helperText: hint,
              helperMaxLines: 2,
              errorText: _errors[ctrl],
              errorMaxLines: 3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _howMany() {
    final text = _buying ? 'How many did you buy?' : 'How many do you have?';
    Widget button(String tip, Object icon, int by) => IconButton.outlined(
          tooltip: tip,
          iconSize: 24,
          constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
          icon: KIcon(icon, color: KColors.ink),
          onPressed: () => _step(by),
        );
    return Column(
      key: _keys.putIfAbsent(_qty, GlobalKey.new),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(text),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            button('One less', PhosphorIconsBold.minus, -1),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                label: text,
                child: TextField(
                  controller: _qty,
                  focusNode: _focus[_qty],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: KText.money(size: 28),
                  onChanged: (_) => setState(() => _errors[_qty] = null),
                  decoration: InputDecoration(errorText: _errors[_qty], errorMaxLines: 3),
                ),
              ),
            ),
            const SizedBox(width: 12),
            button('One more', PhosphorIconsBold.plus, 1),
          ],
        ),
      ],
    );
  }
}
