import 'package:flutter/widgets.dart';

import '../data/market/market_feed.dart';
import '../data/repositories/portfolio_repository.dart';
import '../data/repositories/watchlist_repository.dart';

/// Provides the app's long-lived services to the widget tree.
///
/// The services themselves are [Listenable]s, so widgets subscribe to exactly
/// what they render; this scope never triggers rebuilds on its own.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.feed,
    required this.watchlists,
    required this.portfolio,
    required this.tabIndex,
    required super.child,
  });

  final MarketFeed feed;
  final WatchlistRepository watchlists;
  final PortfolioRepository portfolio;

  /// Selected bottom-navigation tab (lets screens switch tabs).
  final ValueNotifier<int> tabIndex;

  static AppScope of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      feed != oldWidget.feed ||
      watchlists != oldWidget.watchlists ||
      portfolio != oldWidget.portfolio ||
      tabIndex != oldWidget.tabIndex;
}
