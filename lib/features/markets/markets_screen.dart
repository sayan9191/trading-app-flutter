import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/theme.dart';
import '../../data/market/stocks.dart';
import '../../widgets/quote_row.dart';
import '../ticket/order_ticket_screen.dart';

/// Feature 2: live market overview of all 10 stocks.
///
/// The list itself is built once; each row's price block subscribes to its own
/// symbol, so a tick rebuilds and repaints only the affected row.
class MarketsScreen extends StatelessWidget {
  const MarketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(28),
          child: _FeedStatusBar(),
        ),
      ),
      body: ListView.separated(
        itemCount: kStocks.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final symbol = kStocks[i].symbol;
          return QuoteRow(
            key: ValueKey(symbol),
            symbol: symbol,
            onTap: () => OrderTicketScreen.open(context, symbol),
          );
        },
      ),
    );
  }
}

/// Shows configured vs measured tick rate; updates once a second.
class _FeedStatusBar extends StatelessWidget {
  const _FeedStatusBar();

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontFeatures: AppText.tabular,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 8, color: AppColors.up),
          const SizedBox(width: 6),
          Text('LIVE (simulated)', style: style),
          const Spacer(),
          ListenableBuilder(
            listenable: Listenable.merge([feed.tickRate, feed.observedTicksPerSecond]),
            builder: (context, _) => Text(
              '${_fmtRate(feed.tickRate.value)}/stock · '
              '${feed.observedTicksPerSecond.value.toStringAsFixed(0)} ticks/s',
              style: style,
            ),
          ),
        ],
      ),
    );
  }

  static String _fmtRate(double r) =>
      r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
}
