import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/config.dart';
import '../../core/money.dart';
import 'quote.dart';
import 'stocks.dart';

/// The single source of price data for the whole app.
///
/// Consumers subscribe to exactly the symbols they render via [watch], so a
/// tick on one symbol only rebuilds widgets bound to that symbol.
abstract class MarketFeed {
  List<String> get symbols;

  /// Live quote for [symbol]. Throws [ArgumentError] for unknown symbols.
  ValueListenable<Quote> watch(String symbol);

  /// Latest published quote for [symbol] (what the user currently sees).
  Quote quoteOf(String symbol);

  /// Fires once after each batch of quotes has been published. Use this for
  /// aggregate views (portfolio totals, sorting) instead of listening to every
  /// symbol individually.
  Listenable get onBatch;

  /// Configured ticks per second, per stock.
  ValueListenable<double> get tickRate;
  set ticksPerSecondPerStock(double value);

  /// Measured ticks per second across all stocks (updated once a second).
  ValueListenable<double> get observedTicksPerSecond;

  void start();
  void stop();
  void dispose();
}

/// A mock feed producing a mean-reverting random walk on the ₹0.05 tick grid.
///
/// Design:
/// * Ticks are *generated* at the configured rate using elapsed wall time, so
///   timer jitter never changes the effective rate.
/// * Ticks are *published* at most once per [publishInterval] (~1 frame),
///   coalescing multiple ticks of a symbol into its latest price. At stress
///   rates (e.g. 50 ticks/sec/stock = 500/sec) the UI still sees at most one
///   update per symbol per frame, so it cannot be flooded.
/// * All notifiers in a batch are updated synchronously before [onBatch]
///   fires, so every widget in a frame sees one consistent price snapshot
///   (holdings rows always sum to the summary).
class MockMarketFeed implements MarketFeed {
  MockMarketFeed({
    List<StockInfo> stocks = kStocks,
    double ticksPerSecondPerStock = AppConfig.defaultTicksPerSecondPerStock,
    this.publishInterval = AppConfig.publishInterval,
    math.Random? random,
    this.tickSizePaise = 5,
  })  : assert(stocks.isNotEmpty),
        _random = random ?? math.Random(),
        _tickRate = ValueNotifier(_sanitizeRate(ticksPerSecondPerStock)) {
    final now = DateTime.now();
    for (final s in stocks) {
      _symbols.add(s.symbol);
      _prevClose[s.symbol] = s.startPrice.paise;
      _working[s.symbol] = s.startPrice.paise;
      _notifiers[s.symbol] = ValueNotifier(Quote(
        symbol: s.symbol,
        ltp: s.startPrice,
        previousLtp: s.startPrice,
        prevClose: s.startPrice,
        sequence: 0,
        timestamp: now,
      ));
    }
  }

  final Duration publishInterval;
  final int tickSizePaise;

  /// Volatility per sqrt(second) as a fraction of price (~0.06%).
  static const double _sigmaPerSqrtSecond = 0.0006;

  /// Pull back towards the reference price, per second.
  static const double _meanReversionPerSecond = 0.002;

  /// Prices are kept within ±20% of the reference (like exchange price bands).
  static const int _bandPercent = 20;

  final math.Random _random;
  final List<String> _symbols = [];
  final Map<String, int> _prevClose = {};
  final Map<String, int> _working = {}; // latest generated price (paise)
  final Map<String, ValueNotifier<Quote>> _notifiers = {};
  final Set<String> _dirty = <String>{};
  final _Signal _batch = _Signal();
  final ValueNotifier<double> _tickRate;
  final ValueNotifier<double> _observed = ValueNotifier(0);

  final Stopwatch _clock = Stopwatch();
  Timer? _timer;
  int _lastMicros = 0;
  double _owedTicks = 0;
  int _ticksThisWindow = 0;
  int _windowStartMicros = 0;
  bool _disposed = false;

  @override
  List<String> get symbols => List.unmodifiable(_symbols);

  @override
  ValueListenable<Quote> watch(String symbol) => _notifierFor(symbol);

  @override
  Quote quoteOf(String symbol) => _notifierFor(symbol).value;

  @override
  Listenable get onBatch => _batch;

  @override
  ValueListenable<double> get tickRate => _tickRate;

  @override
  set ticksPerSecondPerStock(double value) =>
      _tickRate.value = _sanitizeRate(value);

  @override
  ValueListenable<double> get observedTicksPerSecond => _observed;

  bool get isRunning => _timer != null;

  @override
  void start() {
    if (_disposed || _timer != null) return;
    _clock
      ..reset()
      ..start();
    _lastMicros = 0;
    _windowStartMicros = 0;
    _ticksThisWindow = 0;
    _timer = Timer.periodic(publishInterval, (_) => _onTimer());
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
  }

  @override
  void dispose() {
    if (_disposed) return;
    stop();
    _disposed = true;
    for (final n in _notifiers.values) {
      n.dispose();
    }
    _batch.dispose();
    _tickRate.dispose();
    _observed.dispose();
  }

  void _onTimer() {
    final now = _clock.elapsedMicroseconds;
    // Cap the step so a paused/backgrounded app doesn't burst on resume.
    final dt = math.min(now - _lastMicros, 1000000);
    _lastMicros = now;

    _owedTicks += dt / 1e6 * _tickRate.value * _symbols.length;
    final due = _owedTicks.floor();
    _owedTicks -= due;

    generateTicks(due);
    publish();

    final window = now - _windowStartMicros;
    if (window >= 1000000) {
      _observed.value = _ticksThisWindow * 1e6 / window;
      _ticksThisWindow = 0;
      _windowStartMicros = now;
    }
  }

  /// Generates [count] ticks on randomly chosen symbols without publishing.
  @visibleForTesting
  void generateTicks(int count) {
    for (var i = 0; i < count; i++) {
      final symbol = _symbols[_random.nextInt(_symbols.length)];
      _working[symbol] = _nextPrice(symbol);
      _dirty.add(symbol);
    }
    _ticksThisWindow += count;
  }

  /// Publishes the latest generated price of every dirty symbol, then fires
  /// [onBatch] once.
  @visibleForTesting
  void publish() {
    if (_dirty.isEmpty || _disposed) return;
    final now = DateTime.now();
    final symbols = _dirty.toList(growable: false);
    _dirty.clear();
    var changed = false;
    for (final symbol in symbols) {
      final notifier = _notifiers[symbol]!;
      final old = notifier.value;
      final ltp = Money.paise(_working[symbol]!);
      if (ltp == old.ltp) continue; // no visible change, no rebuild
      notifier.value = Quote(
        symbol: symbol,
        ltp: ltp,
        previousLtp: old.ltp,
        prevClose: old.prevClose,
        sequence: old.sequence + 1,
        timestamp: now,
      );
      changed = true;
    }
    if (changed) _batch.fire();
  }

  /// Forces a price for [symbol] (testing / demos).
  @visibleForTesting
  void setPrice(String symbol, Money price) {
    _notifierFor(symbol);
    _working[symbol] = price.paise;
    _dirty.add(symbol);
    publish();
  }

  int _nextPrice(String symbol) {
    final price = _working[symbol]!;
    final ref = _prevClose[symbol]!;
    // Per-tick volatility shrinks as the rate grows so that volatility per
    // unit of *time* stays the same at any tick rate.
    final rate = math.max(_tickRate.value, 0.1);
    final sigma = _sigmaPerSqrtSecond / math.sqrt(rate);
    final drift = -_meanReversionPerSecond * (price - ref) / ref / rate;
    final ret = drift + sigma * _gaussian();
    final steps = (price * ret / tickSizePaise).round();
    var next = price + steps * tickSizePaise;

    final lower = _ceilToTick(ref * (100 - _bandPercent) ~/ 100);
    final upper = _floorToTick(ref * (100 + _bandPercent) ~/ 100);
    next = math.min(math.max(next, math.max(lower, tickSizePaise)), upper);
    return next;
  }

  int _ceilToTick(int p) =>
      ((p + tickSizePaise - 1) ~/ tickSizePaise) * tickSizePaise;
  int _floorToTick(int p) => (p ~/ tickSizePaise) * tickSizePaise;

  /// Standard normal sample (Box–Muller).
  double _gaussian() {
    final u1 = 1.0 - _random.nextDouble(); // (0, 1]
    final u2 = _random.nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }

  ValueNotifier<Quote> _notifierFor(String symbol) {
    final n = _notifiers[symbol];
    if (n == null) throw ArgumentError.value(symbol, 'symbol', 'Unknown symbol');
    return n;
  }

  static double _sanitizeRate(double v) =>
      (v.isNaN || v <= 0) ? AppConfig.defaultTicksPerSecondPerStock : math.min(v, 200);
}

class _Signal extends ChangeNotifier {
  void fire() => notifyListeners();
}
