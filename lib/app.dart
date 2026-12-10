import 'package:flutter/material.dart';

import 'core/app_scope.dart';
import 'core/theme.dart';
import 'data/market/market_feed.dart';
import 'data/repositories/portfolio_repository.dart';
import 'data/repositories/watchlist_repository.dart';
import 'features/home_shell.dart';

class TradingApp extends StatefulWidget {
  const TradingApp({
    super.key,
    required this.feed,
    required this.watchlists,
    required this.portfolio,
  });

  final MarketFeed feed;
  final WatchlistRepository watchlists;
  final PortfolioRepository portfolio;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  final _tabIndex = ValueNotifier<int>(0);

  @override
  void dispose() {
    _tabIndex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      feed: widget.feed,
      watchlists: widget.watchlists,
      portfolio: widget.portfolio,
      tabIndex: _tabIndex,
      child: MaterialApp(
        title: 'Trading App',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomeShell(),
      ),
    );
  }
}
