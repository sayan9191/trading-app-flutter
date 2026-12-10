import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/config.dart';
import '../../core/money.dart';
import '../market/stocks.dart';
import '../models/watchlist.dart';
import '../storage/key_value_store.dart';

/// Owns all watchlists and persists every change.
class WatchlistRepository extends ChangeNotifier {
  WatchlistRepository(this._store, {Set<String>? validSymbols})
      : _validSymbols = validSymbols ?? kStocksBySymbol.keys.toSet();

  static const storageKey = 'watchlists.v1';

  final KeyValueStore _store;
  final Set<String> _validSymbols;
  List<Watchlist> _lists = const [];
  String? _selectedId;
  int _idCounter = 0;

  List<Watchlist> get watchlists => _lists;

  Watchlist? get selected {
    for (final w in _lists) {
      if (w.id == _selectedId) return w;
    }
    return _lists.isEmpty ? null : _lists.first;
  }

  Watchlist? byId(String id) {
    for (final w in _lists) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Restores saved state. Corrupt data falls back to a default watchlist
  /// instead of crashing the app.
  void load() {
    final raw = _store.getString(storageKey);
    if (raw == null) {
      _lists = [
        Watchlist(
          id: _newId(),
          name: 'My Watchlist',
          symbols: const ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK'],
        ),
      ];
      _selectedId = _lists.first.id;
      _save();
      notifyListeners();
      return;
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final lists = (json['lists'] as List)
          .map((e) => Watchlist.fromJson(e as Map<String, dynamic>))
          .map((w) => w.copyWith(symbols: _sanitize(w.symbols)))
          .toList();
      _lists = List.unmodifiable(lists);
      _selectedId = json['selectedId'] as String?;
    } catch (e, st) {
      debugPrint('Watchlists corrupted, resetting: $e\n$st');
      _lists = const [];
      _store.remove(storageKey);
    }
    notifyListeners();
  }

  void select(String id) {
    if (_selectedId == id || byId(id) == null) return;
    _selectedId = id;
    _commit(_lists);
  }

  /// Returns an error message, or null if [name] is acceptable.
  String? validateName(String name, {String? excludingId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Name cannot be empty';
    if (trimmed.length > AppConfig.maxWatchlistNameLength) {
      return 'Max ${AppConfig.maxWatchlistNameLength} characters';
    }
    final clash = _lists.any((w) =>
        w.id != excludingId && w.name.toLowerCase() == trimmed.toLowerCase());
    if (clash) return 'A watchlist with this name already exists';
    return null;
  }

  Watchlist create(String name) {
    _checkName(name);
    final list = Watchlist(id: _newId(), name: name.trim(), symbols: const []);
    _selectedId = list.id;
    _commit([..._lists, list]);
    return list;
  }

  void rename(String id, String name) {
    _checkName(name, excludingId: id);
    _update(id, (w) => w.copyWith(name: name.trim()));
  }

  void delete(String id) {
    final index = _lists.indexWhere((w) => w.id == id);
    if (index < 0) return;
    final next = [..._lists]..removeAt(index);
    if (_selectedId == id) {
      _selectedId = next.isEmpty ? null : next[clampInt(index, 0, next.length - 1)].id;
    }
    _commit(next);
  }

  /// Appends symbols, ignoring duplicates and unknown symbols.
  void addSymbols(String id, Iterable<String> symbols) {
    _update(id, (w) {
      final next = [...w.symbols];
      for (final s in symbols) {
        if (_validSymbols.contains(s) && !next.contains(s)) next.add(s);
      }
      return w.copyWith(symbols: next);
    });
  }

  /// Inserts [symbol] at [index] (used for "undo remove").
  void insertSymbol(String id, String symbol, int index) {
    _update(id, (w) {
      if (w.symbols.contains(symbol) || !_validSymbols.contains(symbol)) return w;
      final next = [...w.symbols]..insert(clampInt(index, 0, w.symbols.length), symbol);
      return w.copyWith(symbols: next);
    });
  }

  void removeSymbol(String id, String symbol) {
    _update(id, (w) => w.copyWith(symbols: [...w.symbols]..remove(symbol)));
  }

  /// Moves the item at [from] so that it ends up at index [to].
  void move(String id, int from, int to) {
    _update(id, (w) {
      if (from < 0 || from >= w.symbols.length) return w;
      final next = [...w.symbols];
      final item = next.removeAt(from);
      next.insert(clampInt(to, 0, next.length), item);
      return w.copyWith(symbols: next);
    });
  }

  void _checkName(String name, {String? excludingId}) {
    final error = validateName(name, excludingId: excludingId);
    if (error != null) throw ArgumentError(error);
  }

  void _update(String id, Watchlist Function(Watchlist) change) {
    final index = _lists.indexWhere((w) => w.id == id);
    if (index < 0) return;
    final next = [..._lists];
    next[index] = change(next[index]);
    _commit(next);
  }

  void _commit(List<Watchlist> next) {
    _lists = List.unmodifiable(next);
    notifyListeners();
    _save();
  }

  Future<void> _save() async {
    try {
      await _store.setString(
        storageKey,
        jsonEncode({
          'selectedId': _selectedId,
          'lists': _lists.map((w) => w.toJson()).toList(),
        }),
      );
    } catch (e) {
      debugPrint('Failed to save watchlists: $e');
    }
  }

  List<String> _sanitize(List<String> symbols) {
    final seen = <String>{};
    return [
      for (final s in symbols)
        if (_validSymbols.contains(s) && seen.add(s)) s,
    ];
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';
}
