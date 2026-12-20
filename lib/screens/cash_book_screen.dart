import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../theme.dart';
import '../widgets/kit.dart';

/// Money in and out: the shop's cash book in the usual five columns —
/// Date · Details · In · Out · Balance — oldest first, with the opening
/// balance on top and totals underneath. Upright it uses short labels;
/// turned sideways it shows the same table with full words.
class CashBookScreen extends StatefulWidget {
  const CashBookScreen({super.key});

  @override
  State<CashBookScreen> createState() => _CashBookScreenState();
}

enum _Period { today, week, month, year, all }

const _periodLabels = {
  _Period.today: 'Today',
  _Period.week: 'This week',
  _Period.month: 'This month',
  _Period.year: 'This year',
  _Period.all: 'All time',
};

const _typeLabels = {
  'all': 'Everything',
  'sales': 'Sales',
  'creditor_payments': 'People paying back',
  'purchases': 'Stock bought',
  'expenses': 'Expenses',
};

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "1,250" or "9.50" — the column header already says kwacha.
String _n(double v) => fmtZMW(v).replaceFirst('K', '').replaceFirst('-', '−');

String _shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String _longDate(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

class _CashBookScreenState extends State<CashBookScreen> {
  _Period _period = _Period.week;
  String _type = 'all';
  List<CashBookEntry> _entries = [];
  double _opening = 0;
  DateTime _start = DateTime.now();
  bool _loading = true;
  final _scroll = ScrollController();

  /// The opening and closing balance only mean something when every kind of
  /// money is shown; for one kind the last column is a running total.
  bool get _all => _type == 'all';
  double get _in => _entries.fold(0, (s, e) => s + e.dr);
  double get _out => _entries.fold(0, (s, e) => s + e.cr);
  double get _closing => (_all ? _opening : 0) + _in - _out;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  (DateTime, DateTime) _range() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = now.add(const Duration(minutes: 1));
    switch (_period) {
      case _Period.today:
        return (today, end);
      case _Period.week:
        return (today.subtract(const Duration(days: 6)), end);
      case _Period.month:
        return (DateTime(now.year, now.month, 1), end);
      case _Period.year:
        return (DateTime(now.year, 1, 1), end);
      case _Period.all:
        return (DateTime(2000), end);
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final db = DatabaseHelper.instance;
    final (start, end) = _range();
    final opening = _type == 'all' ? await db.getCashBookBalanceBefore(start) : 0.0;
    final entries = await db.getCashBookEntries(start: start, end: end, typeFilter: _type, opening: opening);
    if (!mounted) return;
    setState(() {
      _start = start;
      _opening = opening;
      _entries = entries;
      _loading = false;
    });
    // Newest is at the bottom, like a paper book: start there.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _openFilter() async {
    final picked = await showModalBottomSheet<(_Period, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(period: _period, type: _type),
    );
    if (picked == null) return;
    setState(() {
      _period = picked.$1;
      _type = picked.$2;
    });
    _load();
  }

  String get _filterLabel => '${_periodLabels[_period]} · ${_typeLabels[_type]}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Money in and out')),
      // Sideways, the camera cut-out sits at one side: keep the table clear.
      body: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 600;
            return Column(
              children: [
                _header(wide),
                Expanded(
                  child: _loading ? const Center(child: CircularProgressIndicator()) : _table(wide),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- header

  Widget _filterButton() {
    return Semantics(
      button: true,
      label: 'Showing $_filterLabel. Change',
      onTap: _openFilter,
      excludeSemantics: true,
      child: Material(
        color: KColors.gold,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _openFilter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const KIcon(PhosphorIconsDuotone.funnel, color: KColors.onGold, size: 20),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _filterLabel,
                      overflow: TextOverflow.ellipsis,
                      style: KText.body.copyWith(color: KColors.onGold, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _figure(String label, double value, {bool wide = false}) {
    final style = KText.money(size: wide ? 17 : 19, color: KColors.headerText);
    final lab = KText.hint.copyWith(color: KColors.headerMuted, fontSize: 13);
    return Semantics(
      label: '$label ${fmtZMW(value)}',
      excludeSemantics: true,
      child: wide
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              Text('$label ', style: lab),
              Text(fmtZMW(value), style: style),
            ])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: lab),
                FittedBox(
                    fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(fmtZMW(value), style: style)),
              ],
            ),
    );
  }

  Widget _header(bool wide) {
    final lastLabel = _all ? 'Balance' : 'Total';
    final lastValue = _all ? _closing : _in - _out;
    final figures = [
      if (_all || _in > 0) _figure('Cash in', _in, wide: wide),
      if (_all || _out > 0) _figure('Cash out', _out, wide: wide),
      if (_all) _figure(lastLabel, lastValue, wide: wide),
    ];
    return Container(
      width: double.infinity,
      color: KColors.header,
      padding: EdgeInsets.fromLTRB(16, wide ? 4 : 8, 16, 12),
      child: wide
          ? Row(
              children: [
                Expanded(child: Wrap(spacing: 20, runSpacing: 4, children: figures)),
                const SizedBox(width: 12),
                // Bounded, because the button's label may shrink to fit.
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 340), child: _filterButton()),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _filterButton(),
                if (!_loading) ...[
                  const SizedBox(height: 12),
                  Row(children: [for (final f in figures) Expanded(child: f)]),
                ],
              ],
            ),
    );
  }

  // ------------------------------------------------------------------ table

  /// Column widths as flex: date · details · in · out · balance.
  List<int> _flex(bool wide) => wide ? [20, 35, 15, 15, 15] : [15, 37, 15, 15, 18];

  Widget _cells(bool wide, List<Widget> five) {
    final f = _flex(wide);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 5; i++)
          Expanded(
            flex: f[i],
            child: Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
              child: five[i],
            ),
          ),
      ],
    );
  }

  Widget _num(String text, {Color color = KColors.ink, bool bold = false, double size = 15}) {
    return Text(
      text,
      textAlign: TextAlign.right,
      style: KText.money(size: size, color: color).copyWith(fontWeight: bold ? FontWeight.w800 : FontWeight.w700),
    );
  }

  Widget _tableHead(bool wide) {
    final s = KText.hint.copyWith(color: KColors.ink, fontWeight: FontWeight.w700, fontSize: 13);
    final lastLabel = _all ? 'Balance' : 'Total';
    Text r(String t) => Text(t, textAlign: TextAlign.right, style: s);
    return ExcludeSemantics(
      child: Container(
        color: KColors.tile,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: _cells(wide, [
          Text('Date', style: s),
          Text('Details', style: s),
          r(wide ? 'Cash in (K)' : 'In'),
          r(wide ? 'Cash out (K)' : 'Out'),
          r(wide ? '$lastLabel (K)' : lastLabel),
        ]),
      ),
    );
  }

  Widget _table(bool wide) {
    if (_entries.isEmpty && !_all) {
      return Column(children: [_tableHead(wide), _empty()]);
    }
    final rows = <Widget>[
      if (_all) _openingRow(wide),
      for (var i = 0; i < _entries.length; i++) _row(wide, _entries[i], i.isOdd),
      if (_entries.isEmpty) _empty(),
      _totalsRow(wide),
      const SizedBox(height: 24),
    ];
    return Column(
      children: [
        _tableHead(wide),
        Expanded(
          child: Container(
            color: KColors.surface,
            child: ListView(controller: _scroll, padding: EdgeInsets.zero, children: rows),
          ),
        ),
      ],
    );
  }

  Widget _empty() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      child: Text(
        _period == _Period.all ? 'Nothing yet.' : 'Nothing in this time. Tap the yellow button to look further back.',
        style: KText.body.copyWith(color: KColors.muted),
      ),
    );
  }

  Widget _openingRow(bool wide) {
    final muted = KText.body.copyWith(color: KColors.muted, fontWeight: FontWeight.w700, fontSize: 14);
    final date = _period == _Period.all ? '' : (wide ? _longDate(_start) : _shortDate(_start));
    return Semantics(
      label: 'Opening balance ${fmtZMW(_opening)}',
      excludeSemantics: true,
      child: Container(
        color: KColors.background,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: _cells(wide, [
          Text(date, style: muted),
          Text('Opening balance', style: muted),
          const SizedBox(),
          const SizedBox(),
          _num(_n(_opening), color: KColors.muted),
        ]),
      ),
    );
  }

  Widget _row(bool wide, CashBookEntry e, bool zebra) {
    final dash = Text('–', textAlign: TextAlign.right, style: KText.body.copyWith(color: KColors.hairline));
    final when = wide ? '${_longDate(e.timestamp)}, ${fmtTime(e.timestamp)}' : _shortDate(e.timestamp);
    final spoken = '${_longDate(e.timestamp)}, ${fmtTime(e.timestamp)}. ${e.details}. '
        '${e.dr > 0 ? 'Cash in ${fmtZMW(e.dr)}' : 'Cash out ${fmtZMW(e.cr)}'}. '
        '${_all ? 'Balance ${fmtZMW(e.runningBalance)}' : 'Total so far ${fmtZMW(e.runningBalance.abs())}'}';
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Container(
        decoration: BoxDecoration(
          color: zebra ? KColors.background : KColors.surface,
          border: const Border(bottom: BorderSide(color: KColors.hairline, width: 0.5)),
        ),
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: _cells(wide, [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(when, style: KText.body.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
              if (!wide) Text(fmtTime(e.timestamp), style: KText.hint.copyWith(fontSize: 13)),
            ],
          ),
          Text(e.details,
              style: KText.body.copyWith(fontSize: 15), maxLines: wide ? 2 : 4, overflow: TextOverflow.ellipsis),
          e.dr > 0 ? _num(_n(e.dr), color: KColors.moneyIn) : dash,
          e.cr > 0 ? _num(_n(e.cr), color: KColors.moneyOut) : dash,
          _num(_n(_all ? e.runningBalance : e.runningBalance.abs()), bold: true),
        ]),
      ),
    );
  }

  Widget _totalsRow(bool wide) {
    final s = KText.body.copyWith(fontWeight: FontWeight.w800, fontSize: 15);
    final last = _all ? _closing : (_in - _out).abs();
    return Semantics(
      label: 'Totals. Cash in ${fmtZMW(_in)}. Cash out ${fmtZMW(_out)}. '
          '${_all ? 'Closing balance' : 'Total'} ${fmtZMW(last)}',
      excludeSemantics: true,
      child: Container(
        // Same light green band as the column headings, so the totals read
        // as the table's footer; no heavy rule needed.
        decoration: const BoxDecoration(
          color: KColors.tile,
          border: Border(top: BorderSide(color: KColors.hairline)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: _cells(wide, [
          Text('Totals', style: s),
          const SizedBox(),
          _all || _in > 0 ? _num(_n(_in), color: KColors.moneyIn, bold: true) : const SizedBox(),
          _all || _out > 0 ? _num(_n(_out), color: KColors.moneyOut, bold: true) : const SizedBox(),
          _num(_n(last), bold: true),
        ]),
      ),
    );
  }
}

/// Time period and what to show, as big plain buttons.
class _FilterSheet extends StatefulWidget {
  final _Period period;
  final String type;
  const _FilterSheet({required this.period, required this.type});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late _Period _period = widget.period;
  late String _type = widget.type;

  Widget _choice(String label, bool selected, VoidCallback onTap) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? KColors.header : KColors.tile,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const KIcon(PhosphorIconsBold.check, color: KColors.headerText, size: 16),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: KText.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected ? KColors.headerText : KColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('What do you want to see?', style: KText.title),
              const SizedBox(height: 16),
              const KSectionLabel('When'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _Period.values)
                    _choice(_periodLabels[p]!, p == _period, () => setState(() => _period = p)),
                ],
              ),
              const SizedBox(height: 20),
              const KSectionLabel('Show'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _typeLabels.entries)
                    _choice(t.value, t.key == _type, () => setState(() => _type = t.key)),
                ],
              ),
              const SizedBox(height: 24),
              KPrimaryButton(label: 'Show', onPressed: () => Navigator.pop(context, (_period, _type))),
            ],
          ),
        ),
      ),
    );
  }
}
