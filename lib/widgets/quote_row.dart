import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/market/quote.dart';
import '../data/market/stocks.dart';
import 'flashing_price.dart';

/// A dense, live-updating row: symbol + name on the left, LTP / change /
/// change % on the right.
///
/// Only the price block listens to the feed, so a tick rebuilds just that
/// subtree. The row is wrapped in a [RepaintBoundary] so a flash repaints
/// only this row.
class QuoteRow extends StatelessWidget {
  const QuoteRow({super.key, required this.symbol, this.onTap, this.trailing});

  final String symbol;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    final theme = Theme.of(context);
    final name = kStocksBySymbol[symbol]?.name ?? '';
    return RepaintBoundary(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(symbol,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              ValueListenableBuilder<Quote>(
                valueListenable: feed.watch(symbol),
                builder: (context, quote, _) => QuotePriceBlock(quote: quote),
              ),
              if (trailing != null) ...[const SizedBox(width: 4), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// LTP (flashing) above "change (change %)".
class QuotePriceBlock extends StatelessWidget {
  const QuotePriceBlock({super.key, required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final change = quote.change;
    final color = AppColors.forChange(change);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FlashingPrice(quote: quote),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Text(
            '${Fmt.price(change, showPlus: true)} (${Fmt.percent(change, quote.prevClose)})',
            style: TextStyle(fontSize: 12, color: color, fontFeatures: AppText.tabular),
          ),
        ),
      ],
    );
  }
}
