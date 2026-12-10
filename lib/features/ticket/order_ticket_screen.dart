import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/market/quote.dart';
import '../../data/market/stocks.dart';
import '../../data/models/order.dart';
import '../../data/repositories/portfolio_repository.dart';
import '../../domain/order_validator.dart';
import '../../widgets/quote_row.dart';
import 'order_confirmation_screen.dart';

/// Simulated market order ticket for a single stock.
class OrderTicketScreen extends StatefulWidget {
  const OrderTicketScreen({super.key, required this.symbol, this.initialSide = OrderSide.buy});

  final String symbol;
  final OrderSide initialSide;

  static Future<void> open(BuildContext context, String symbol,
      {OrderSide side = OrderSide.buy}) {
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OrderTicketScreen(symbol: symbol, initialSide: side),
    ));
  }

  @override
  State<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends State<OrderTicketScreen> {
  final _quantity = TextEditingController();
  late String _symbol = widget.symbol;
  late OrderSide _side = widget.initialSide;
  bool _touched = false;
  bool _submitting = false;
  String? _submitError;
  Listenable? _listenable;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listenable ??= _buildListenable();
  }

  /// Rebuilds the ticket when the LTP of *this* symbol ticks, the portfolio
  /// changes, or the quantity text changes.
  Listenable _buildListenable() {
    final scope = AppScope.of(context);
    return Listenable.merge([scope.feed.watch(_symbol), scope.portfolio, _quantity]);
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  void _changeSymbol(String? symbol) {
    if (symbol == null || symbol == _symbol) return;
    setState(() {
      _symbol = symbol;
      _submitError = null;
      _listenable = _buildListenable();
    });
  }

  void _submit() {
    if (_submitting) return;
    final scope = AppScope.of(context);
    setState(() => _touched = true);

    final parsed = OrderValidator.parseQuantity(_quantity.text);
    final qty = parsed.quantity;
    if (qty == null) return;

    // The fill price is the LTP at the exact moment of submission.
    final ltp = scope.feed.quoteOf(_symbol).ltp;
    setState(() => _submitting = true);
    try {
      final order = scope.portfolio.placeMarketOrder(
        symbol: _symbol,
        side: _side,
        quantity: qty,
        ltp: ltp,
      );
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => OrderConfirmationScreen(order: order),
      ));
    } on OrderRejected catch (e) {
      // e.g. the price moved between the last frame and the tap.
      setState(() {
        _submitError = e.message;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Place order')),
      body: ListenableBuilder(
        listenable: _listenable!,
        builder: (context, _) {
          final quote = scope.feed.quoteOf(_symbol);
          final portfolio = scope.portfolio;
          final held = portfolio.heldQuantity(_symbol);
          final check = OrderValidator.check(
            symbol: _symbol,
            side: _side,
            quantityText: _quantity.text,
            ltp: quote.ltp,
            balance: portfolio.balance,
            heldQuantity: held,
          );
          // Don't nag about an empty field until the user tries to submit.
          final showError =
              check.error != null && (_touched || _quantity.text.trim().isNotEmpty);
          return _buildForm(context, quote, check, held, showError);
        },
      ),
    );
  }

  Widget _buildForm(
      BuildContext context, Quote quote, OrderCheck check, int held, bool showError) {
    final theme = Theme.of(context);
    final balance = AppScope.of(context).portfolio.balance;
    final sideColor = _side == OrderSide.buy ? AppColors.up : AppColors.down;
    final parsedQty = OrderValidator.parseQuantity(_quantity.text).quantity;
    final orderValue = parsedQty == null ? null : quote.ltp.times(parsedQty);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Stock',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: const Key('symbolPicker'),
                    value: _symbol,
                    isExpanded: true,
                    items: [
                      for (final s in kStocks)
                        DropdownMenuItem(value: s.symbol, child: Text(s.symbol)),
                    ],
                    onChanged: _submitting ? null : _changeSymbol,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            QuotePriceBlock(quote: quote),
          ],
        ),
        const SizedBox(height: 4),
        Text(kStocksBySymbol[_symbol]?.name ?? '',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        SegmentedButton<OrderSide>(
          segments: const [
            ButtonSegment(value: OrderSide.buy, label: Text('BUY')),
            ButtonSegment(value: OrderSide.sell, label: Text('SELL')),
          ],
          selected: {_side},
          showSelectedIcon: false,
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith((states) =>
                states.contains(WidgetState.selected) ? sideColor.withAlpha(60) : null),
          ),
          onSelectionChanged: _submitting
              ? null
              : (s) => setState(() {
                    _side = s.first;
                    _submitError = null;
                  }),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('quantityField'),
          controller: _quantity,
          enabled: !_submitting,
          keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
          textInputAction: TextInputAction.done,
          style: const TextStyle(fontFeatures: AppText.tabular),
          decoration: InputDecoration(
            labelText: 'Quantity (shares)',
            border: const OutlineInputBorder(),
            errorText: showError ? check.error : null,
            errorMaxLines: 3,
            helperText: _side == OrderSide.sell
                ? 'You hold ${Fmt.quantity(held)}'
                : 'Whole shares only',
          ),
          onChanged: (_) {
            if (_submitError != null) setState(() => _submitError = null);
          },
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 16),
        _InfoCard(rows: [
          ('Market price (LTP)', Fmt.inr(quote.ltp)),
          ('Order value', orderValue == null ? '—' : Fmt.inr(orderValue)),
          ('Available balance', Fmt.inr(balance)),
          if (_side == OrderSide.buy && orderValue != null && check.isValid)
            ('Balance after order', Fmt.inr(balance - orderValue)),
          if (_side == OrderSide.sell) ('Shares held', Fmt.quantity(held)),
        ]),
        const SizedBox(height: 8),
        Text(
          'Market order · fills at the LTP at the moment you submit.',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (_submitError != null) ...[
          const SizedBox(height: 12),
          Text(_submitError!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 24),
        SizedBox(
          height: 48,
          child: FilledButton(
            key: const Key('submitOrder'),
            style: FilledButton.styleFrom(backgroundColor: sideColor),
            onPressed: check.isValid && !_submitting ? _submit : null,
            child: Text(
              parsedQty == null
                  ? '${_side.label.toUpperCase()} $_symbol'
                  : '${_side.label.toUpperCase()} ${Fmt.quantity(parsedQty)} $_symbol',
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(label,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    ),
                    Text(value,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontFeatures: AppText.tabular)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
