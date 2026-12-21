import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/database_helper.dart';
import '../models/creditor.dart';
import '../theme.dart';
import '../widgets/kit.dart';

/// Who owes me: everyone who took things to pay later, biggest debt first,
/// with when the debt started. Tap a person for their page.
/// New debts are made in Sell › Pay later.
class WhoOwesMeScreen extends StatefulWidget {
  const WhoOwesMeScreen({super.key});

  @override
  State<WhoOwesMeScreen> createState() => _WhoOwesMeScreenState();
}

class _Owing {
  final Creditor c;
  final DateTime? since;
  _Owing(this.c, this.since);
}

class _WhoOwesMeScreenState extends State<WhoOwesMeScreen> {
  List<_Owing> _owing = [];
  List<Creditor> _paidUp = [];
  bool _loaded = false;
  bool _showPaidUp = false;
  final _searchCtrl = TextEditingController();

  double get _total => _owing.fold(0, (s, o) => s + o.c.amountOwed);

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
    final all = await db.getCreditors(); // biggest balance first
    final owing = <_Owing>[];
    final paidUp = <Creditor>[];
    for (final c in all) {
      if (c.amountOwed > 0.005) {
        owing.add(_Owing(c, await db.getOwingSince(c.id!)));
      } else {
        paidUp.add(c);
      }
    }
    paidUp.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _owing = owing;
      _paidUp = paidUp;
      _loaded = true;
    });
  }

  Future<void> _open(Creditor c) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerScreen(creditorId: c.id!)));
    _load();
  }

  bool _matches(Creditor c) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return q.isEmpty || c.name.toLowerCase().contains(q) || (c.phone ?? '').contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final owing = _owing.where((o) => _matches(o.c)).toList();
    final paidUp = _paidUp.where(_matches).toList();
    final searching = _searchCtrl.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Who owes me')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _totalCard(),
                  const SizedBox(height: 16),
                  if (_owing.length + _paidUp.length > 6) ...[
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      style: KText.body,
                      decoration: InputDecoration(
                        hintText: 'Find a name',
                        prefixIcon: const Padding(
                          padding: EdgeInsets.only(left: 12, right: 8),
                          child: KIcon(PhosphorIconsDuotone.magnifyingGlass),
                        ),
                        prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        suffixIcon: searching
                            ? IconButton(
                                tooltip: 'Clear',
                                icon: const KIcon(PhosphorIconsBold.x, color: KColors.muted, size: 20),
                                onPressed: () => setState(_searchCtrl.clear),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_owing.isEmpty) ..._empty(),
                  for (final o in owing) _owingRow(o),
                  if (searching && owing.isEmpty && paidUp.isEmpty)
                    Text('Nobody called “${_searchCtrl.text.trim()}”.', style: KText.body),
                  if (paidUp.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    // Paid-up people stay out of the way until asked for.
                    OutlinedButton(
                      onPressed: () => setState(() => _showPaidUp = !_showPaidUp),
                      child:
                          Text(_showPaidUp ? 'Hide people who have paid' : 'People who have paid (${paidUp.length})'),
                    ),
                    if (_showPaidUp || searching) ...[
                      const SizedBox(height: 12),
                      for (final c in paidUp) _paidUpRow(c),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _totalCard() {
    final who = _owing.length == 1 ? '1 person owes you' : '${_owing.length} people owe you';
    return Semantics(
      label: '$who ${fmtZMW(_total)} in total',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: KColors.surface, borderRadius: BorderRadius.circular(20)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(who, style: KText.body.copyWith(color: KColors.muted)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(fmtZMW(_total), style: KText.hero.copyWith(color: KColors.moneyIn)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _empty() => [
        const SizedBox(height: 8),
        Text('Nobody owes you money.', style: KText.tile),
        const SizedBox(height: 4),
        Text(
          'When someone takes things and will pay later, choose Pay later when you sell.',
          style: KText.hint.copyWith(fontSize: 16),
        ),
      ];

  Widget _owingRow(_Owing o) {
    final since = o.since == null ? '' : 'since ${fmtDay(o.since!)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: '${o.c.name} owes you ${fmtZMW(o.c.amountOwed)}${since.isEmpty ? '' : ', $since'}',
        onTap: () => _open(o.c),
        excludeSemantics: true,
        child: KCard(
          onTap: () => _open(o.c),
          minHeight: 72,
          child: Row(
            children: [
              const KIcon(PhosphorIconsDuotone.user),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.c.name, style: KText.tile.copyWith(fontSize: 17)),
                    if (since.isNotEmpty) Text(since, style: KText.hint),
                  ],
                ),
              ),
              Text(fmtZMW(o.c.amountOwed), style: KText.money(size: 19, color: KColors.moneyIn)),
              const SizedBox(width: 4),
              const KIcon(PhosphorIconsBold.caretRight, color: KColors.muted, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paidUpRow(Creditor c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: '${c.name}, owes nothing',
        onTap: () => _open(c),
        excludeSemantics: true,
        child: KCard(
          onTap: () => _open(c),
          child: Row(
            children: [
              const KIcon(PhosphorIconsDuotone.user, color: KColors.muted),
              const SizedBox(width: 12),
              Expanded(child: Text(c.name, style: KText.body)),
              Text('Owes nothing', style: KText.hint),
            ],
          ),
        ),
      ),
    );
  }
}

/// One customer: what they owe, a big "They paid" button, their phone,
/// what happened in plain words (with undo), and a quiet "Forgive debt".
class CustomerScreen extends StatefulWidget {
  final int creditorId;
  const CustomerScreen({super.key, required this.creditorId});

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  Creditor? _c;
  DateTime? _since;
  List<CreditorTimelineEntry> _history = [];

  bool get _owes => (_c?.amountOwed ?? 0) > 0.005;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = DatabaseHelper.instance;
    final c = await db.getCreditorById(widget.creditorId);
    final since = await db.getOwingSince(widget.creditorId);
    final history = await db.getCreditorTimeline(widget.creditorId);
    if (!mounted) return;
    setState(() {
      _c = c;
      _since = since;
      _history = history;
    });
  }

  void _say(String text, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: Duration(seconds: action == null ? 4 : 6),
        persist: false, // messages with a button otherwise stay up for good
        action: action,
      ));
  }

  // ---------------------------------------------------------------- actions

  Future<void> _theyPaid() async {
    final c = _c!;
    final amount = await _askAmount(
      title: 'How much did ${c.name} pay?',
      allLabel: 'All of it',
      max: c.amountOwed,
      confirmLabel: 'Save',
    );
    if (amount == null) return;
    final id = await DatabaseHelper.instance.logCreditorPayment(c.id!, amount);
    await _load();
    if (!mounted) return;
    final left = _c!.amountOwed;
    _say(
      left > 0.005 ? 'Saved. ${c.name} now owes you ${fmtZMW(left)}.' : 'Saved. ${c.name} has paid everything.',
      action: SnackBarAction(label: 'Undo', onPressed: () => _undo(id, writeOff: false, ask: false)),
    );
  }

  Future<void> _forgive() async {
    final c = _c!;
    final amount = await _askAmount(
      title: 'Forgive how much?',
      intro: 'Only do this if you will never get this money back.',
      allLabel: 'All of it',
      max: c.amountOwed,
      confirmLabel: 'Forgive',
      destructive: true,
    );
    if (amount == null) return;
    final id = await DatabaseHelper.instance.logCreditorWriteOff(c.id!, amount, note: 'Forgiven');
    await _load();
    if (!mounted) return;
    _say(
      'Forgiven ${fmtZMW(amount)}.',
      action: SnackBarAction(label: 'Undo', onPressed: () => _undo(id, writeOff: true, ask: false)),
    );
  }

  Future<void> _undo(int rowId, {required bool writeOff, bool ask = true, double? amount}) async {
    if (ask) {
      final ok = await kConfirm(
        context,
        title: 'Undo this?',
        message: writeOff
            ? 'Use this if it was saved by mistake. ${_c!.name} will owe you ${fmtZMW(amount ?? 0)} again.'
            : 'Use this if it was saved by mistake. The ${fmtZMW(amount ?? 0)} goes back on what ${_c!.name} owes you.',
        confirmLabel: 'Undo',
        destructive: true,
      );
      if (!ok) return;
    }
    await DatabaseHelper.instance.undoSettlement(rowId, writeOff: writeOff);
    await _load();
    if (!mounted) return;
    _say('Undone. ${_c!.name} owes you ${fmtZMW(_c!.amountOwed)}.');
  }

  Future<void> _copyPhone() async {
    await Clipboard.setData(ClipboardData(text: _c!.phone!));
    if (mounted) _say('Number copied. Paste it in your phone app to call.');
  }

  /// "All of it" or a typed amount, never more than [max].
  Future<double?> _askAmount({
    required String title,
    String? intro,
    required String allLabel,
    required double max,
    required String confirmLabel,
    bool destructive = false,
  }) {
    return showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AmountSheet(
        title: title,
        intro: intro,
        allLabel: allLabel,
        max: max,
        confirmLabel: confirmLabel,
        destructive: destructive,
      ),
    );
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      appBar: AppBar(title: Text(c?.name ?? '')),
      body: c == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                _owesCard(c),
                if (c.phone != null && c.phone!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _phoneRow(c.phone!.trim()),
                ],
                const SizedBox(height: 20),
                const KSectionLabel('What happened'),
                if (_history.isEmpty) Text('Nothing yet.', style: KText.body),
                for (final h in _history) _historyRow(h),
                if (_owes) ...[
                  const SizedBox(height: 24),
                  Center(
                    child: TextButton(
                      style: TextButton.styleFrom(foregroundColor: KColors.muted, minimumSize: const Size(64, 48)),
                      onPressed: _forgive,
                      child: const Text('Forgive debt'),
                    ),
                  ),
                ],
              ],
            ),
      bottomNavigationBar: c != null && _owes
          ? KBottomBar(
              child: KPrimaryButton(label: 'They paid', icon: PhosphorIconsDuotone.handCoins, onPressed: _theyPaid))
          : null,
    );
  }

  Widget _owesCard(Creditor c) {
    final said = _owes
        ? 'Owes you ${fmtZMW(c.amountOwed)}${_since == null ? '' : ', since ${fmtDay(_since!)}'}'
        : (c.status == CreditorStatus.writtenOff ? 'Owes you nothing. Debt forgiven' : 'Owes you nothing. All paid');
    return Semantics(
      label: said,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: KColors.surface, borderRadius: BorderRadius.circular(20)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_owes ? 'Owes you' : 'Owes you nothing', style: KText.body.copyWith(color: KColors.muted)),
            if (_owes) ...[
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(fmtZMW(c.amountOwed), style: KText.hero.copyWith(color: KColors.moneyIn)),
              ),
              if (_since != null) Text('since ${fmtDay(_since!)}', style: KText.hint.copyWith(fontSize: 16)),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    const KIcon(PhosphorIconsDuotone.checkCircle, color: KColors.moneyIn),
                    const SizedBox(width: 8),
                    // Status is "written_off" only when forgiving cleared the
                    // last of the debt; then "All paid" would not be true.
                    Text(
                      c.status == CreditorStatus.writtenOff ? 'Debt forgiven' : 'All paid',
                      style: KText.tile.copyWith(color: KColors.moneyIn),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _phoneRow(String phone) {
    return KCard(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          const KIcon(PhosphorIconsDuotone.phone),
          const SizedBox(width: 12),
          Expanded(child: SelectableText(phone, style: KText.body.copyWith(fontFeatures: kTabular))),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: _copyPhone,
            child:
                Semantics(label: 'Copy ${_c!.name}’s number', excludeSemantics: true, child: const Text('Copy number')),
          ),
        ],
      ),
    );
  }

  Widget _historyRow(CreditorTimelineEntry h) {
    final String what;
    final Color color;
    final String sign;
    switch (h.type) {
      case 'credit_sale':
        what = h.detail.isEmpty ? 'Took things to pay later' : 'Took ${h.detail}';
        color = KColors.ink;
        sign = '+';
      case 'payment':
        what = 'Paid you';
        color = KColors.moneyIn;
        sign = '−';
      default: // write_off
        what = 'You forgave';
        color = KColors.muted;
        sign = '−';
    }
    final canUndo = h.id != null && (h.type == 'payment' || h.type == 'write_off');
    final when = fmtDay(h.timestamp);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: KCard(
        padding: EdgeInsets.fromLTRB(16, 10, canUndo ? 4 : 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(what, maxLines: 3, overflow: TextOverflow.ellipsis, style: KText.body),
                  Text(
                    '${when[0].toUpperCase()}${when.substring(1)}, ${fmtTime(h.timestamp)}',
                    style: KText.hint,
                  ),
                ],
              ),
            ),
            Text(
              '$sign${fmtZMW(h.amount)}',
              semanticsLabel: h.type == 'credit_sale' ? '${fmtZMW(h.amount)} added' : '${fmtZMW(h.amount)} off',
              style: KText.money(size: 17, color: color),
            ),
            if (canUndo)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: KColors.moneyOut, minimumSize: const Size(64, 48)),
                onPressed: () => _undo(h.id!, writeOff: h.type == 'write_off', amount: h.amount),
                child: Semantics(
                    label: 'Undo $what ${fmtZMW(h.amount)}', excludeSemantics: true, child: const Text('Undo')),
              ),
          ],
        ),
      ),
    );
  }
}

/// "All of it · K120" or another amount (never more than [max]).
class _AmountSheet extends StatefulWidget {
  final String title;
  final String? intro;
  final String allLabel;
  final double max;
  final String confirmLabel;
  final bool destructive;
  const _AmountSheet({
    required this.title,
    this.intro,
    required this.allLabel,
    required this.max,
    required this.confirmLabel,
    required this.destructive,
  });

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _done() {
    final v = double.tryParse(_ctrl.text.replaceAll(',', '').trim());
    if (v == null || v <= 0) {
      setState(() => _error = 'Type an amount, like 50');
    } else if (v > widget.max + 0.005) {
      setState(() => _error = "That's more than they owe (${fmtZMW(widget.max)}).");
    } else {
      Navigator.pop(context, v);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.title, style: KText.title),
              if (widget.intro != null) ...[
                const SizedBox(height: 4),
                Text(widget.intro!, style: KText.hint.copyWith(fontSize: 16)),
              ],
              const SizedBox(height: 16),
              KTile(
                icon: PhosphorIconsDuotone.checkCircle,
                label: widget.allLabel,
                sublabel: fmtZMW(widget.max),
                minHeight: 88,
                onTap: () => Navigator.pop(context, widget.max),
              ),
              const SizedBox(height: 20),
              Text('Or type the amount', style: KText.tile.copyWith(fontSize: 17)),
              const SizedBox(height: 8),
              Semantics(
                label: 'Amount, in kwacha',
                child: TextField(
                  controller: _ctrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: KText.money(size: 28),
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _done(),
                  decoration: InputDecoration(
                    prefixIcon: kMoneyPrefix,
                    prefixIconConstraints: kMoneyPrefixConstraints,
                    errorText: _error,
                    errorMaxLines: 2,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (widget.destructive)
                SizedBox(
                  height: 60,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: KColors.moneyOut, foregroundColor: Colors.white),
                    onPressed: _done,
                    child: Text(widget.confirmLabel),
                  ),
                )
              else
                KPrimaryButton(label: widget.confirmLabel, onPressed: _done),
            ],
          ),
        ),
      ),
    );
  }
}
