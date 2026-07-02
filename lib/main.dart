import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'data/billing/ads_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize AdMob up front (no-op on unsupported platforms). RevenueCat is
  // configured lazily the first time premium status is watched.
  await AdsService.initialize();
  runApp(const ProviderScope(child: ExpenseSplitterApp()));
}

class ExpenseSplitterApp extends StatefulWidget {
  const ExpenseSplitterApp({super.key});

  @override
  State<ExpenseSplitterApp> createState() => _ExpenseSplitterAppState();
}

class _ExpenseSplitterAppState extends State<ExpenseSplitterApp> {
  @override
  void initState() {
    super.initState();
    // Ask for tracking authorization once the first frame is up (iOS only), so
    // the prompt appears over the UI rather than a blank launch screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AdsService.requestTracking();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Expense Splitter',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: appRouter,
    );
  }
}
