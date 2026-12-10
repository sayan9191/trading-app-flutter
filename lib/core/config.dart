import 'money.dart';

/// App-wide tunables. Change these constants to alter default behaviour.
abstract final class AppConfig {
  /// Default ticks per second *per stock* emitted by the mock feed.
  /// 10 stocks x 2 = ~20 ticks/sec overall. Adjustable at runtime from the
  /// Account tab (debug setting) up to stress levels.
  static const double defaultTicksPerSecondPerStock = 2;

  /// Rates offered by the debug tick-rate selector (per stock).
  static const List<double> tickRateOptions = [0.5, 1, 2, 5, 10, 20, 50];

  /// How often the feed publishes accumulated ticks to the UI. Ticks are
  /// generated at the configured rate but coalesced to at most one UI update
  /// per symbol per frame, so stress rates cannot flood the widget tree.
  static const Duration publishInterval = Duration(milliseconds: 16);

  /// Starting wallet balance for a fresh install / reset.
  static const Money initialBalance = Money.paise(100000000); // ₹10,00,000.00

  /// Upper bound on a single order's quantity (also guards against overflow).
  static const int maxOrderQuantity = 100000;

  static const int maxWatchlistNameLength = 30;
}
