import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/market/market_feed.dart';
import 'data/repositories/portfolio_repository.dart';
import 'data/repositories/watchlist_repository.dart';
import 'data/storage/key_value_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final store = SharedPreferencesStore(await SharedPreferences.getInstance());
  final watchlists = WatchlistRepository(store)..load();
  final portfolio = PortfolioRepository(store)..load();
  final feed = MockMarketFeed()..start();

  runApp(TradingApp(feed: feed, watchlists: watchlists, portfolio: portfolio));
}
