import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'app_log.dart';
import 'db/database_helper.dart';
import 'models/business.dart';
import 'theme.dart';
import 'screens/home_screen.dart';
import 'screens/setup_screen.dart';

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (d) {
      FlutterError.presentError(d);
      AppLog.add('FLUTTER', d.exceptionAsString(), d.exception, d.stack);
    };
    PlatformDispatcher.instance.onError = (e, st) {
      AppLog.add('PLATFORM', e.toString(), e, st);
      return true;
    };
    const buildId = String.fromEnvironment('BUILD_ID', defaultValue: 'unknown');
    AppLog.add('BOOT', 'App starting. Build: $buildId. Mode: ${kReleaseMode ? 'release' : kDebugMode ? 'debug' : 'profile'}. Android: ${Platform.operatingSystemVersion}');
    runApp(const KantembaApp());
  }, (e, st) => AppLog.add('ZONE', e.toString(), e, st));
}

class KantembaApp extends StatelessWidget {
  const KantembaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kantemba',
      debugShowCheckedModeBanner: false,
      theme: buildKantembaTheme(),
      home: const _Start(),
    );
  }
}

/// Opens first-time setup on a new phone, Home every other time.
class _Start extends StatefulWidget {
  const _Start();

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  Business? _business;
  bool _hasItems = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final db = DatabaseHelper.instance;
      final b = await db.getBusiness();
      if (b.needsSetup) {
        _hasItems = (await db.getItems()).isNotEmpty;
        _business = b;
      }
    } catch (e, st) {
      // Never let setup keep someone out of their shop.
      AppLog.add('BOOT', 'Setup check failed', e, st);
    }
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(backgroundColor: KColors.header);
    final b = _business;
    if (b == null) return const HomeScreen();
    return SetupScreen(business: b, hasItems: _hasItems, onDone: () => setState(() => _business = null));
  }
}
