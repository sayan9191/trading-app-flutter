import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../data/models/watchlist.dart';
import '../../data/repositories/watchlist_repository.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/quote_row.dart';
import '../ticket/order_ticket_screen.dart';
import 'watchlist_dialogs.dart';

enum _MenuAction { create, rename, delete }

/// Feature 1: multiple persistent watchlists with live, reorderable rows.
///
/// This screen rebuilds only when watchlists change (create / reorder /
/// remove...), never on price ticks: each row's price block subscribes to the
/// feed for its own symbol.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).watchlists;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final selected = repo.selected;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Watchlists'),
            actions: [
              if (selected != null)
                IconButton(
                  tooltip: 'Add stocks',
                  icon: const Icon(Icons.playlist_add),
                  onPressed: () => _addStocks(context, repo, selected),
                ),
              PopupMenuButton<_MenuAction>(
                onSelected: (a) => _onMenu(context, repo, selected, a),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: _MenuAction.create, child: Text('New watchlist')),
                  if (selected != null) ...[
                    const PopupMenuItem(value: _MenuAction.rename, child: Text('Rename')),
                    const PopupMenuItem(value: _MenuAction.delete, child: Text('Delete')),
                  ],
                ],
              ),
            ],
            bottom: repo.watchlists.isEmpty
                ? null
                : PreferredSize(
                    preferredSize: const Size.fromHeight(52),
                    child: _WatchlistChips(repo: repo, selectedId: selected?.id),
                  ),
          ),
          body: _body(context, repo, selected),
        );
      },
    );
  }

  Widget _body(BuildContext context, WatchlistRepository repo, Watchlist? selected) {
    if (selected == null) {
      return EmptyState(
        icon: Icons.list_alt,
        title: 'No watchlists yet',
        message: 'Create a watchlist to track stocks you care about.',
        actionLabel: 'Create watchlist',
        onAction: () => _create(context, repo),
      );
    }
    if (selected.symbols.isEmpty) {
      return EmptyState(
        icon: Icons.playlist_add,
        title: '${selected.name} is empty',
        message: 'Add stocks to see their live prices here.',
        actionLabel: 'Add stocks',
        onAction: () => _addStocks(context, repo, selected),
      );
    }
    return _WatchlistList(repo: repo, watchlist: selected);
  }

  Future<void> _onMenu(BuildContext context, WatchlistRepository repo, Watchlist? selected,
      _MenuAction action) async {
    switch (action) {
      case _MenuAction.create:
        await _create(context, repo);
      case _MenuAction.rename:
        if (selected == null) return;
        final name = await showWatchlistNameDialog(
          context,
          title: 'Rename watchlist',
          confirmLabel: 'Save',
          initial: selected.name,
          validate: (n) => repo.validateName(n, excludingId: selected.id),
        );
        if (name != null) repo.rename(selected.id, name);
      case _MenuAction.delete:
        if (selected == null) return;
        final ok = await showConfirmDialog(
          context,
          title: 'Delete "${selected.name}"?',
          message: 'This watchlist and its ${selected.symbols.length} stocks will be removed.',
          confirmLabel: 'Delete',
        );
        if (ok) repo.delete(selected.id);
    }
  }

  Future<void> _create(BuildContext context, WatchlistRepository repo) async {
    final name = await showWatchlistNameDialog(
      context,
      title: 'New watchlist',
      confirmLabel: 'Create',
      validate: repo.validateName,
    );
    if (name != null) repo.create(name);
  }

  Future<void> _addStocks(
      BuildContext context, WatchlistRepository repo, Watchlist watchlist) async {
    final picked = await showStockPicker(context, existing: watchlist.symbols.toSet());
    if (picked != null && picked.isNotEmpty) repo.addSymbols(watchlist.id, picked);
  }
}

class _WatchlistChips extends StatelessWidget {
  const _WatchlistChips({required this.repo, required this.selectedId});

  final WatchlistRepository repo;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final w in repo.watchlists)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('${w.name} (${w.symbols.length})'),
                selected: w.id == selectedId,
                onSelected: (_) => repo.select(w.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _WatchlistList extends StatelessWidget {
  const _WatchlistList({required this.repo, required this.watchlist});

  final WatchlistRepository repo;
  final Watchlist watchlist;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final symbols = watchlist.symbols;
    return ReorderableListView.builder(
      // A distinct key per watchlist so switching lists never reuses rows.
      key: PageStorageKey('watchlist-${watchlist.id}'),
      buildDefaultDragHandles: false,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text(
          'Tap to trade · drag ≡ to reorder · swipe left to remove',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
      itemCount: symbols.length,
      // onReorderItem already reports newIndex as the final position.
      onReorderItem: (oldIndex, newIndex) => repo.move(watchlist.id, oldIndex, newIndex),
      itemBuilder: (context, index) {
        final symbol = symbols[index];
        // Keyed by symbol: when rows move, each row's element (and its feed
        // subscription) moves with it, so a row never shows another
        // symbol's ticks.
        return Dismissible(
          key: ValueKey('${watchlist.id}/$symbol'),
          direction: DismissDirection.endToStart,
          background: Container(
            color: theme.colorScheme.errorContainer,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: Icon(Icons.delete_outline, color: theme.colorScheme.onErrorContainer),
          ),
          onDismissed: (_) => _remove(context, symbol, index),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QuoteRow(
                symbol: symbol,
                onTap: () => OrderTicketScreen.open(context, symbol),
                trailing: ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.drag_handle),
                  ),
                ),
              ),
              const Divider(height: 1),
            ],
          ),
        );
      },
    );
  }

  void _remove(BuildContext context, String symbol, int index) {
    final id = watchlist.id;
    repo.removeSymbol(id, symbol);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('$symbol removed from ${watchlist.name}'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => repo.insertSymbol(id, symbol, index),
        ),
      ));
  }
}
