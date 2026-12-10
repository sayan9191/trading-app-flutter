import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/models/order.dart';
import '../home_shell.dart';

class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final color = order.side == OrderSide.buy ? AppColors.up : AppColors.down;

    return Scaffold(
      appBar: AppBar(title: const Text('Order executed'), automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Icon(Icons.check_circle, size: 72, color: color),
          const SizedBox(height: 12),
          Text(
            '${order.side.label} ${Fmt.quantity(order.quantity)} ${order.symbol}',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text('Market order filled', textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  _row('Fill price', Fmt.inr(order.price)),
                  _row('Quantity', Fmt.quantity(order.quantity)),
                  _row(order.side == OrderSide.buy ? 'Amount debited' : 'Amount credited',
                      Fmt.inr(order.value)),
                  _row('Wallet balance', Fmt.inr(scope.portfolio.balance)),
                  _row('Time', Fmt.dateTime(order.timestamp)),
                  _row('Order ID', order.id),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () {
              scope.tabIndex.value = HomeTab.holdings.index;
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
            child: const Text('View holdings'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontFeatures: AppText.tabular)),
          ],
        ),
      );
}
