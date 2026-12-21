import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../theme.dart';
import '../widgets/kit.dart';
import 'my_stock_screen.dart';

enum _Period { today, week, month, year, all }

const _periodLabels = {
  _Period.today: 'Today',
  _Period.week: 'This week',
  _Period.month: 'This month',
  _Period.year: 'This year',
  _Period.all: 'All time',
};

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// One bar: [label] goes under it, [name] is used when it is tapped or best.
class _Bar {
  final String label;
  final String name;
  double amount = 0;
  _Bar(this.label, this.name);
}

/// How's business: did the shop make money, how sales are going, and what
/// sells best. Periods mean the same as in Money in and out.
class BusinessScreen extends StatefulWidget {
  const BusinessScreen({super.key});

  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  static const _bestShown = 5;

  _Period _period = _Period.week;
  BusinessSummary? _now;
  double _soldBefore = 0;
  List<_Bar> _bars = [];
  bool _allItems = false;
  int? _picked; // the bar whose amount is showing

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = _period;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = switch (p) {
      _Period.today => today,
      _Period.week => DateTime(now.year, now.month, now.day - 6),
      _Period.month => DateTime(now.year, now.month),
      _Period.year => DateTime(now.year),
      _Period.all => DateTime(2000),
    };
    final db = DatabaseHelper.instance;
    final summary = await db.getBusinessSummary(start, DateTime(now.year, now.month, now.day + 1));

    // The same stretch of time just before, up to the same hour, so a
    // half-finished day or month is never compared with a full one.
    var before = 0.0;
    if (p != _Period.all) {
      final (from, to) = switch (p) {
        _Period.today => (_shift(start, days: 1), _shift(now, days: 1)),
        _Period.week => (_shift(start, days: 7), _shift(now, days: 7)),
        _Period.month => (DateTime(now.year, now.month - 1), _shift(now, months: 1)),
        _ => (DateTime(now.year - 1), _shift(now, months: 12)),
      };
      before = (await db.getBusinessSummary(from, to)).sold;
    }
    // A slower answer for a period no longer chosen is dropped.
    if (!mounted || p != _period) return;
    setState(() {
      _now = summary;
      _soldBefore = before;
      _picked = null;
      _bars = _makeBars(p, start, today, summary.soldByDay);
    });
  }

  /// [d] moved back; 31 March back one month is the end of February.
  static DateTime _shift(DateTime d, {int days = 0, int months = 0}) {
    final lastDay = DateTime(d.year, d.month - months + 1, 0).day;
    return DateTime(d.year, d.month - months, (d.day > lastDay ? lastDay : d.day) - days, d.hour, d.minute, d.second);
  }

  /// Days for a week or month, months for a year, years for a long history.
  static List<_Bar> _makeBars(_Period p, DateTime start, DateTime today, Map<DateTime, double> sold) {
    if (p == _Period.today || sold.isEmpty) return [];
    final first = p == _Period.all ? sold.keys.reduce((a, b) => a.isBefore(b) ? a : b) : start;
    final bars = <DateTime, _Bar>{};
    DateTime Function(DateTime) bucket;
    if (p == _Period.week || p == _Period.month) {
      bucket = (d) => d;
      for (var d = first; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) {
        final weekday = _weekdays[d.weekday - 1];
        bars[d] = _Bar(p == _Period.week ? weekday : '${d.day}', '$weekday ${d.day} ${_months[d.month - 1]}');
      }
    } else if (today.year * 12 + today.month - first.year * 12 - first.month < 12) {
      bucket = (d) => DateTime(d.year, d.month);
      for (var d = bucket(first); !d.isAfter(today); d = DateTime(d.year, d.month + 1)) {
        bars[d] = _Bar(_months[d.month - 1], '${_months[d.month - 1]} ${d.year}');
      }
    } else {
      bucket = (d) => DateTime(d.year);
      for (var y = first.year; y <= today.year; y++) {
        bars[DateTime(y)] = _Bar('$y', '$y');
      }
    }
    sold.forEach((day, amount) => bars[bucket(day)]?.amount += amount);
    return bars.values.toList();
  }

  Future<void> _openStock() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const MyStockScreen()));
    _load();
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final s = _now;
    return Scaffold(
      appBar: AppBar(title: const Text("How's business")),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in _Period.values)
                        KChoice(
                          label: _periodLabels[p]!,
                          selected: p == _period,
                          onTap: () {
                            setState(() {
                              _period = p;
                              _allItems = false;
                            });
                            _load();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (s.isEmpty)
                    Text(_period == _Period.all ? 'Nothing sold yet.' : 'Nothing sold or spent in this time.',
                        style: KText.body)
                  else ...[
                    _profitCard(s),
                    if (s.itemsWithoutCost.isNotEmpty) ...[const SizedBox(height: 8), _noCostCard(s)],
                    if (s.sold > 0) ...[const SizedBox(height: 8), _salesCard(s)],
                    if (s.items.isNotEmpty) ..._bestSellers(s),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _profitCard(BusinessSummary s) {
    final lost = s.profit < 0;
    final color = lost ? KColors.moneyOut : KColors.moneyIn;
    final word = lost ? 'You lost' : 'You made';
    final meaning = lost ? 'You spent more than you earned.' : 'This is your profit.';
    return KCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: '$word ${fmtZMW(s.profit.abs())}. $meaning',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(word, style: KText.tile),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(fmtZMW(s.profit.abs()), style: KText.hero.copyWith(color: color)),
                ),
                Text(meaning, style: KText.hint.copyWith(fontSize: 16)),
              ],
            ),
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
          _line('You sold', s.sold, hint: s.soldOnCredit > 0 ? '${fmtZMW(s.soldOnCredit)} of it was Pay later' : null),
          _line('What those things cost you', -s.cost),
          _line('Expenses', -s.expenses),
          if (s.forgiven > 0) _line('Debts you forgave', -s.forgiven),
        ],
      ),
    );
  }

  Widget _line(String label, double amount, {String? hint}) {
    final value = amount < 0 ? '− ${fmtZMW(-amount)}' : fmtZMW(amount.abs());
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(label, style: KText.body), if (hint != null) Text(hint, style: KText.hint)],
              ),
            ),
            const SizedBox(width: 12),
            Text(value, style: KText.money(size: 18, color: amount < 0 ? KColors.moneyOut : KColors.ink)),
          ],
        ),
      ),
    );
  }

  /// Without a cost the whole price counts as profit; say so, and where to
  /// fix it.
  Widget _noCostCard(BusinessSummary s) {
    final names = s.itemsWithoutCost;
    final who = names.length == 1 ? '${names.first} has' : '${names.length} things you sold have';
    final text = '$who no cost, so ${s.profit < 0 ? 'you really lost more' : 'your real profit is lower'}.';
    return Semantics(
      button: true,
      label: '$text Add the cost in My stock',
      onTap: _openStock,
      excludeSemantics: true,
      child: KCard(
        onTap: _openStock,
        child: Row(
          children: [
            const KIcon(PhosphorIconsDuotone.warning, color: KColors.onGold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: KText.body),
                  Text('Add the cost in My stock', style: KText.hint),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const KIcon(PhosphorIconsBold.caretRight, color: KColors.muted, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _salesCard(BusinessSummary s) {
    final best = _bars.isEmpty ? null : _bars.reduce((a, b) => b.amount > a.amount ? b : a);
    final compare = _compare(s.sold);
    final each = switch (_period) {
      _Period.today => 'Sales today',
      _Period.week || _Period.month => 'Sales each day',
      _ => _bars.isNotEmpty && _bars.first.name.length == 4 ? 'Sales each year' : 'Sales each month',
    };
    // One bar says nothing the figures above don't.
    final chart = _bars.length > 1;
    if (!chart && compare == null) return const SizedBox.shrink();
    return KCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(each, style: KText.tile)),
          if (compare != null) ...[const SizedBox(height: 4), Text(compare, style: KText.body)],
          if (chart) ...[
            const SizedBox(height: 4),
            Text('Best: ${best!.name}, ${fmtZMW(best.amount)}', style: KText.hint.copyWith(fontSize: 16)),
            const SizedBox(height: 16),
            Semantics(
              label:
                  'Bar chart. ${_bars.where((b) => b.amount > 0).map((b) => '${b.name} ${fmtZMW(b.amount)}').join(', ')}',
              excludeSemantics: true,
              child: SizedBox(height: 180, child: _chart(best.amount)),
            ),
          ],
        ],
      ),
    );
  }

  String? _compare(double sold) {
    if (_period == _Period.all || _soldBefore <= 0) return null;
    final than = switch (_period) {
      _Period.today => 'this time yesterday',
      _Period.week => 'the 7 days before',
      _Period.month => 'this time last month',
      _ => 'this time last year',
    };
    final diff = sold - _soldBefore;
    if (diff.abs() < 0.01) return 'The same as $than.';
    return '${fmtZMW(diff.abs())} ${diff > 0 ? 'more' : 'less'} than $than.';
  }

  Widget _chart(double max) {
    // About seven labels at most, so they never run together.
    final every = (_bars.length / 7).ceil();
    return LayoutBuilder(builder: (context, box) {
      final width = (box.maxWidth / _bars.length - 2).clamp(3.0, 24.0);
      return BarChart(
        BarChartData(
          maxY: max,
          alignment: BarChartAlignment.spaceAround,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: true, border: const Border(bottom: BorderSide(color: KColors.hairline))),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            leftTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (v, _) => v.toInt() % every != 0
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(_bars[v.toInt()].label, softWrap: false, style: KText.hint),
                      ),
              ),
            ),
          ),
          // Tap a bar to see its day and amount; it stays until another tap.
          barTouchData: BarTouchData(
            handleBuiltInTouches: false,
            touchCallback: (event, touch) {
              if (event is! FlTapUpEvent) return;
              final i = touch?.spot?.touchedBarGroupIndex;
              setState(() => _picked = i == _picked ? null : i);
            },
            touchExtraThreshold: const EdgeInsets.symmetric(horizontal: 4, vertical: 180),
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => KColors.ink,
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (_, i, __, ___) => BarTooltipItem(
                '${_bars[i].name}\n${fmtZMW(_bars[i].amount)}',
                KText.body.copyWith(color: KColors.headerText, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          barGroups: [
            for (final (i, b) in _bars.indexed)
              BarChartGroupData(x: i, showingTooltipIndicators: i == _picked ? [0] : [], barRods: [
                BarChartRodData(
                  toY: b.amount,
                  width: width,
                  color: KColors.icon,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ]),
          ],
        ),
      );
    });
  }

  List<Widget> _bestSellers(BusinessSummary s) {
    final shown = _allItems ? s.items : s.items.take(_bestShown);
    return [
      const SizedBox(height: 16),
      const KSectionLabel('What sells best'),
      for (final i in shown)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: MergeSemantics(
            child: KCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.name, style: KText.tile.copyWith(fontSize: 17)),
                        Text('${i.quantity} sold', style: KText.hint),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(fmtZMW(i.money), style: KText.money(size: 18)),
                ],
              ),
            ),
          ),
        ),
      if (s.items.length > _bestShown)
        OutlinedButton(
          onPressed: () => setState(() => _allItems = !_allItems),
          child: Text(_allItems ? 'Show fewer' : 'Show all ${s.items.length}'),
        ),
    ];
  }
}
