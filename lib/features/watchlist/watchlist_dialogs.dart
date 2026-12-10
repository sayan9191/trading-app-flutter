import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/config.dart';
import '../../core/formatters.dart';
import '../../data/market/quote.dart';
import '../../data/market/stocks.dart';

/// Asks for a watchlist name. Returns the trimmed name, or null if cancelled.
Future<String?> showWatchlistNameDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required String? Function(String) validate,
  String initial = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(
      title: title,
      confirmLabel: confirmLabel,
      validate: validate,
      initial: initial,
    ),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.confirmLabel,
    required this.validate,
    required this.initial,
  });

  final String title;
  final String confirmLabel;
  final String? Function(String) validate;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final error = widget.validate(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: AppConfig.maxWatchlistNameLength,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: 'Name', errorText: _error),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _confirm(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _confirm, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Bottom sheet listing all 10 stocks. Stocks already in the watchlist are
/// shown as checked and disabled. Returns the newly selected symbols.
Future<Set<String>?> showStockPicker(BuildContext context, {required Set<String> existing}) {
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _StockPickerSheet(existing: existing),
  );
}

class _StockPickerSheet extends StatefulWidget {
  const _StockPickerSheet({required this.existing});

  final Set<String> existing;

  @override
  State<_StockPickerSheet> createState() => _StockPickerSheetState();
}

class _StockPickerSheetState extends State<_StockPickerSheet> {
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    final theme = Theme.of(context);
    final allAdded = widget.existing.length >= kStocks.length;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                allAdded ? 'All stocks are already in this watchlist' : 'Add stocks',
                style: theme.textTheme.titleMedium,
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final s in kStocks)
                    CheckboxListTile(
                      value: widget.existing.contains(s.symbol) || _selected.contains(s.symbol),
                      onChanged: widget.existing.contains(s.symbol)
                          ? null
                          : (v) => setState(() {
                                if (v == true) {
                                  _selected.add(s.symbol);
                                } else {
                                  _selected.remove(s.symbol);
                                }
                              }),
                      title: Text(s.symbol),
                      subtitle: Text(
                        widget.existing.contains(s.symbol) ? '${s.name} · added' : s.name,
                      ),
                      secondary: ValueListenableBuilder<Quote>(
                        valueListenable: feed.watch(s.symbol),
                        builder: (_, q, __) => Text(Fmt.price(q.ltp)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed:
                      _selected.isEmpty ? null : () => Navigator.of(context).pop(_selected),
                  child: Text(_selected.isEmpty
                      ? 'Select stocks'
                      : 'Add ${_selected.length} ${_selected.length == 1 ? 'stock' : 'stocks'}'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
