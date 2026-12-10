import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/market/market_feed.dart';
import '../../data/market/quote.dart';
import '../../data/models/holding.dart';
import '../../data/repositories/portfolio_repository.dart';
import '../../domain/portfolio_totals.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/flashing_price.dart';
import '../home_shell.dart';
import '../ticket/order_ticket_screen.dart';
import 'holdings_sort.dart';

/// Feature 4: portfolio with live P&L.
class HoldingsScreen extends StatefulWidget {
  const HoldingsScreen({super.key});

  @override
  State<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends State<HoldingsScreen> {
  HoldingsSort _sort = HoldingsSort.pnl;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Holdings'),
        actions: [
          PopupMenuButton<HoldingsSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => [
              for (final s in HoldingsSort.values)
                CheckedPopupMenuItem(value: s, checked: s == _sort, child: Text(s.label)),
            ],
          ),
        ],
      ),
      // Rebuilds only when holdings change (orders), not on ticks.
      body: ListenableBuilder(
        listenable: scope.portfolio,
        builder: (context, _) {
          if (scope.portfolio.holdings.isEmpty) {
            return EmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: 'No holdings yet',
              message: 'Stocks you buy will appear here with live P&L.',
              actionLabel: 'Browse markets',
              onAction: () => scope.tabIndex.value = HomeTab.markets.index,
            );
          }
          return Column(
            children: [
              _SummaryCard(feed: scope.feed, portfolio: scope.portfolio),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Row(
                  children: [
                    Text('${scope.portfolio.holdings.length} holdings',
                        style: Theme.of(context).textTheme.labelMedium),
                    const Spacer(),
                    Text('Sorted by ${_sort.label}',
                        style: Theme.of(context).textTheme.labelMedium),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _HoldingsList(
                    feed: scope.feed, portfolio: scope.portfolio, sort: _sort),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Totals at the top. Recomputed once per published price batch from the
/// same quote snapshot the rows use, so it always equals the sum of rows.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.feed, required this.portfolio});

  final MarketFeed feed;
  final PortfolioRepository portfolio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ListenableBuilder(
          listenable: feed.onBatch,
          builder: (context, _) {
            final totals = PortfolioTotals.compute(portfolio.holdings, feed.quoteOf);
            final color = AppColors.forChange(totals.pnl);
            final muted = theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _Stat(label: 'Invested', value: Fmt.inr(totals.invested))),
                    Expanded(
                      child: _Stat(
                        label: 'Current value',
                        value: Fmt.inr(totals.current),
                        alignEnd: true,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    Text('Total P&L', style: theme.textTheme.titleSmall),
                    const Spacer(),
                    Text(
                      '${Fmt.inr(totals.pnl, showPlus: true)}  '
                      '(${Fmt.percent(totals.pnl, totals.invested)})',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppText.tabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Wallet balance ${Fmt.inr(portfolio.balance)}', style: muted),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.alignEnd = false});

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(value,
            style: theme.textTheme.titleMedium?.copyWith(fontFeatures: AppText.tabular)),
      ],
    );
  }
}

/// The list re-sorts on every price batch but only rebuilds when the order
/// of rows actually changes. Row contents update through their own
/// per-symbol subscriptions.
class _HoldingsList extends StatefulWidget {
  const _HoldingsList({required this.feed, required this.portfolio, required this.sort});

  final MarketFeed feed;
  final PortfolioRepository portfolio;
  final HoldingsSort sort;

  @override
  State<_HoldingsList> createState() => _HoldingsListState();
}

class _HoldingsListState extends State<_HoldingsList> {
  late List<String> _order = _computeOrder();

  @override
  void initState() {
    super.initState();
    widget.feed.onBatch.addListener(_onPricesChanged);
  }

  @override
  void didUpdateWidget(_HoldingsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.feed != widget.feed) {
      oldWidget.feed.onBatch.removeListener(_onPricesChanged);
      widget.feed.onBatch.addListener(_onPricesChanged);
    }
    // Sort mode or holdings may have changed.
    _order = _computeOrder();
  }

  @override
  void dispose() {
    widget.feed.onBatch.removeListener(_onPricesChanged);
    super.dispose();
  }

  List<String> _computeOrder() =>
      sortHoldings(widget.portfolio.holdings, widget.sort, widget.feed.quoteOf)
          .map((h) => h.symbol)
          .toList(growable: false);

  void _onPricesChanged() {
    final next = _computeOrder();
    if (!listEquals(next, _order)) setState(() => _order = next);
  }

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: _order.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final symbol = _order[i];
        final holding = widget.portfolio.holdingOf(symbol);
        if (holding == null) return const SizedBox.shrink();
        return _HoldingRow(
          key: ValueKey(symbol),
          holding: holding,
          quote: widget.feed.watch(symbol),
        );
      },
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({super.key, required this.holding, required this.quote});

  final Holding holding;
  final ValueListenable<Quote> quote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: AppText.tabular,
    );
    return RepaintBoundary(
      child: InkWell(
        onTap: () => OrderTicketScreen.open(context, holding.symbol),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: ValueListenableBuilder<Quote>(
            valueListenable: quote,
            builder: (context, q, _) {
              final pnl = holding.pnl(q.ltp);
              final color = AppColors.forChange(pnl);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(holding.symbol,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(
                          '${Fmt.quantity(holding.quantity)} qty · Avg ${Fmt.price(holding.avgCost)}',
                          style: muted,
                        ),
                        const SizedBox(height: 2),
                        Text('Invested ${Fmt.inr(holding.totalCost)}', style: muted),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${Fmt.inr(pnl, showPlus: true)} (${Fmt.percent(pnl, holding.totalCost)})',
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppText.tabular,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('LTP', style: muted),
                          FlashingPrice(
                            quote: q,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      Text('Value ${Fmt.inr(holding.currentValue(q.ltp))}', style: muted),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
