import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/database_helper.dart';
import '../theme.dart';
import '../widgets/kit.dart';
import 'buy_stock_screen.dart';
import 'cash_book_screen.dart';
import 'charts_screen.dart';
import 'expenses_screen.dart';
import 'inventory_screen.dart';
import 'profile_screen.dart';
import 'sell_screen.dart';
import 'who_owes_me_screen.dart';

/// Home: the shop's name, what was sold today, and one big tile per job.
/// Replaces the old dashboard, bottom tabs and New Sale button.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _shopName = '';
  double _soldToday = 0;
  double _owed = 0;
  int _lowCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = DatabaseHelper.instance;
    final business = await db.getBusiness();
    final sold = await db.getTodaysSalesTotal();
    final owed = await db.getTotalOutstandingCredit();
    final low = await db.getLowStockItems();
    if (!mounted) return;
    setState(() {
      _shopName = business.businessName;
      _soldToday = sold;
      _owed = owed;
      _lowCount = low.length;
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  // Screens not redesigned yet open the old page inside a plain app bar.
  // Each one is replaced in its own redesign step.
  Widget _old(String title, Widget body) => Scaffold(appBar: AppBar(title: Text(title)), body: body);

  @override
  Widget build(BuildContext context) {
    // Light status-bar icons on the green header (there is no AppBar here).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              _header(context),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_lowCount > 0) ...[
                      _lowStockBanner(),
                      const SizedBox(height: 12),
                    ],
                    KTile(
                      icon: PhosphorIconsDuotone.basket,
                      label: 'Sell',
                      sublabel: 'Someone is buying',
                      highlight: true,
                      minHeight: 150,
                      iconSize: 48,
                      onTap: () => _open(const SellScreen()),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: KTile(
                            icon: PhosphorIconsDuotone.package,
                            label: 'Buy stock',
                            onTap: () => _open(const BuyStockScreen()),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: KTile(
                            icon: PhosphorIconsDuotone.receipt,
                            label: 'Expenses',
                            onTap: () => _open(const ExpensesScreen()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: KTile(
                            icon: PhosphorIconsDuotone.handCoins,
                            label: 'Who owes me',
                            sublabel: _owed > 0 ? '${fmtZMW(_owed)} owed' : null,
                            onTap: () => _open(const WhoOwesMeScreen()),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: KTile(
                            icon: PhosphorIconsDuotone.stack,
                            label: 'My stock',
                            onTap: () => _open(_old('My stock', const InventoryBody())),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _linkRow(
                      PhosphorIconsDuotone.arrowsLeftRight,
                      'Money in and out',
                      () => _open(_old('Money in and out', const CashBookBody())),
                    ),
                    const SizedBox(height: 8),
                    _linkRow(
                      PhosphorIconsDuotone.chartLineUp,
                      "How's business",
                      () => _open(_old("How's business", const ChartsBody())),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      color: KColors.header,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KText.title.copyWith(color: KColors.headerText),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    iconSize: 28,
                    icon: const KIcon(PhosphorIconsDuotone.gear, color: KColors.headerText, size: 28),
                    onPressed: () => _open(const ProfileScreen()),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Sold today', style: KText.body.copyWith(color: KColors.headerMuted)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(fmtZMW(_soldToday), style: KText.hero.copyWith(color: KColors.headerText)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lowStockBanner() {
    final text = _lowCount == 1 ? '1 item running low' : '$_lowCount items running low';
    return Semantics(
      button: true,
      label: '$text. Open My stock',
      onTap: () => _open(_old('My stock', const InventoryBody())),
      excludeSemantics: true,
      child: Material(
        color: KColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _open(_old('My stock', const InventoryBody())),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: KColors.gold, width: 1.5),
            ),
            child: Row(
              children: [
                const KIcon(PhosphorIconsDuotone.warning, color: KColors.onGold),
                const SizedBox(width: 12),
                Expanded(child: Text(text, style: KText.tile.copyWith(fontSize: 17))),
                const KIcon(PhosphorIconsBold.caretRight, color: KColors.onGold, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linkRow(Object icon, String label, VoidCallback onTap) {
    return Material(
      color: KColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: KColors.hairline),
          ),
          child: Row(
            children: [
              KIcon(icon),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: KText.tile.copyWith(fontSize: 17))),
              const KIcon(PhosphorIconsBold.caretRight, color: KColors.muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
