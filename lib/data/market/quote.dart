import 'package:flutter/foundation.dart';

import '../../core/money.dart';

enum TickDirection { up, down, flat }

/// A snapshot of one instrument's price. Immutable: every tick produces a new
/// [Quote], so listeners can never observe a half-updated value.
@immutable
class Quote {
  const Quote({
    required this.symbol,
    required this.ltp,
    required this.previousLtp,
    required this.prevClose,
    required this.sequence,
    required this.timestamp,
  });

  final String symbol;

  /// Last traded price.
  final Money ltp;

  /// The LTP of the previous published quote (drives flash direction).
  final Money previousLtp;

  /// Reference price for change / change %.
  final Money prevClose;

  /// Monotonic per-symbol counter; useful for debugging stale updates.
  final int sequence;

  final DateTime timestamp;

  Money get change => ltp - prevClose;

  TickDirection get direction {
    if (ltp > previousLtp) return TickDirection.up;
    if (ltp < previousLtp) return TickDirection.down;
    return TickDirection.flat;
  }
}
