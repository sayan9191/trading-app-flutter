import 'package:flutter/foundation.dart';

import '../../core/money.dart';

@immutable
class StockInfo {
  const StockInfo(this.symbol, this.name, this.startPrice);

  final String symbol;
  final String name;

  /// Opening price; also used as the previous close for change / change %.
  final Money startPrice;
}

/// The 10 instruments available throughout the app.
/// Prices are on the NSE tick grid of ₹0.05.
const List<StockInfo> kStocks = [
  StockInfo('RELIANCE', 'Reliance Industries', Money.paise(295055)),
  StockInfo('TCS', 'Tata Consultancy Services', Money.paise(412030)),
  StockInfo('INFY', 'Infosys', Money.paise(187645)),
  StockInfo('HDFCBANK', 'HDFC Bank', Money.paise(171290)),
  StockInfo('ICICIBANK', 'ICICI Bank', Money.paise(128515)),
  StockInfo('SBIN', 'State Bank of India', Money.paise(82340)),
  StockInfo('ITC', 'ITC', Money.paise(46775)),
  StockInfo('LT', 'Larsen & Toubro', Money.paise(364820)),
  StockInfo('BHARTIARTL', 'Bharti Airtel', Money.paise(163005)),
  StockInfo('AXISBANK', 'Axis Bank', Money.paise(117460)),
];

final Map<String, StockInfo> kStocksBySymbol = {
  for (final s in kStocks) s.symbol: s,
};
