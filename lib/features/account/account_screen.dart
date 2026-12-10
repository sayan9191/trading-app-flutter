import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/config.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/models/order.dart';
import '../watchlist/watchlist_dialogs.dart';

/// Wallet, order history and the feed's debug tick-rate setting.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final portfolio = scope.portfolio;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListenableBuilder(
        listenable: portfolio,
        builder: (context, _) {
          final orders = portfolio.orders;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Card(
                  margin: const EdgeInsets.all(12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Available balance',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Text(
                          Fmt.inr(portfolio.balance),
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontFeatures: AppText.tabular),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Simulated wallet · starts at ${Fmt.inr(AppConfig.initialBalance)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: _TickRateCard()),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
                  child: Row(
                    children: [
                      Text('Order history (${orders.length})',
                          style: theme.textTheme.titleSmall),
                      const Spacer(),
                      TextButton(
                        onPressed: () => _reset(context),
                        child: const Text('Reset portfolio'),
                      ),
                    ],
                  ),
                ),
              ),
              if (orders.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No orders yet')),
                  ),
                )
              else
                SliverList.separated(
                  itemCount: orders.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) => _OrderTile(order: orders[i]),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }

  Future<void> _reset(BuildContext context) async {
    final portfolio = AppScope.of(context).portfolio;
    final ok = await showConfirmDialog(
      context,
      title: 'Reset portfolio?',
      message: 'All holdings and order history will be cleared and the wallet '
          'restored to ${Fmt.inr(AppConfig.initialBalance)}. Watchlists are kept.',
      confirmLabel: 'Reset',
    );
    if (ok) portfolio.reset();
  }
}

class _TickRateCard extends StatelessWidget {
  const _TickRateCard();

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    final theme = Theme.of(context);
    const options = AppConfig.tickRateOptions;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ListenableBuilder(
          listenable: Listenable.merge([feed.tickRate, feed.observedTicksPerSecond]),
          builder: (context, _) {
            final rate = feed.tickRate.value;
            var index = options.indexOf(rate);
            if (index < 0) index = options.indexOf(AppConfig.defaultTicksPerSecondPerStock);
            final total = rate * feed.symbols.length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bug_report_outlined, size: 18),
                    const SizedBox(width: 8),
                    Text('Feed tick rate (debug)', style: theme.textTheme.titleSmall),
                  ],
                ),
                Slider(
                  value: index.toDouble(),
                  min: 0,
                  max: (options.length - 1).toDouble(),
                  divisions: options.length - 1,
                  label: '${_fmt(options[index])}/s per stock',
                  onChanged: (v) => feed.ticksPerSecondPerStock = options[v.round()],
                ),
                Text(
                  '${_fmt(rate)} ticks/s per stock ≈ ${_fmt(total)} ticks/s overall '
                  '· measured ${feed.observedTicksPerSecond.value.toStringAsFixed(0)}/s',
                  style: theme.textTheme.bodySmall?.copyWith(fontFeatures: AppText.tabular),
                ),
                const SizedBox(height: 4),
                Text(
                  'Stress test: set 5+ per stock (50+ overall) and watch Markets / Holdings.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _fmt(double r) =>
      r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final color = order.side == OrderSide.buy ? AppColors.up : AppColors.down;
    return ListTile(
      leading: Container(
        width: 44,
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(40),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          order.side.label.toUpperCase(),
          textAlign: TextAlign.center,
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 11),
        ),
      ),
      title: Text('${order.symbol} · ${Fmt.quantity(order.quantity)} @ ${Fmt.price(order.price)}'),
      subtitle: Text(Fmt.dateTime(order.timestamp)),
      trailing: Text(
        Fmt.inr(order.value),
        style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: AppText.tabular),
      ),
    );
  }
}
