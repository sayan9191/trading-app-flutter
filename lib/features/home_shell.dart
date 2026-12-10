import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import 'account/account_screen.dart';
import 'holdings/holdings_screen.dart';
import 'markets/markets_screen.dart';
import 'watchlist/watchlist_screen.dart';

enum HomeTab { watchlist, markets, holdings, account }

/// Bottom-navigation shell. Tabs live in an [IndexedStack] so scroll
/// positions are kept; prices stay current because every row reads the live
/// feed directly rather than caching values.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  AppScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scope == null) {
      _scope = AppScope.of(context);
      _scope!.portfolio.saveError.addListener(_onSaveError);
    }
  }

  @override
  void dispose() {
    _scope?.portfolio.saveError.removeListener(_onSaveError);
    super.dispose();
  }

  void _onSaveError() {
    final message = _scope?.portfolio.saveError.value;
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final tab = AppScope.of(context).tabIndex;
    return ValueListenableBuilder<int>(
      valueListenable: tab,
      builder: (context, index, _) => Scaffold(
        body: IndexedStack(
          index: index,
          children: const [
            WatchlistScreen(),
            MarketsScreen(),
            HoldingsScreen(),
            AccountScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => tab.value = i,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.list_alt), label: 'Watchlist'),
            NavigationDestination(icon: Icon(Icons.show_chart), label: 'Markets'),
            NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined), label: 'Holdings'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'Account'),
          ],
        ),
      ),
    );
  }
}
