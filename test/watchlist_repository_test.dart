import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/data/repositories/watchlist_repository.dart';
import 'package:trading_app/data/storage/key_value_store.dart';

void main() {
  late InMemoryStore store;
  late WatchlistRepository repo;

  setUp(() {
    store = InMemoryStore();
    repo = WatchlistRepository(store)..load();
  });

  test('first launch creates a default watchlist', () {
    expect(repo.watchlists, hasLength(1));
    expect(repo.selected!.symbols, isNotEmpty);
  });

  test('create, rename and delete', () {
    final w = repo.create('Banks');
    expect(repo.selected!.id, w.id);
    repo.rename(w.id, 'PSU Banks');
    expect(repo.byId(w.id)!.name, 'PSU Banks');
    repo.delete(w.id);
    expect(repo.byId(w.id), isNull);
  });

  test('validates names', () {
    expect(repo.validateName('   '), isNotNull);
    expect(repo.validateName('my watchlist'), isNotNull); // duplicate, any case
    expect(repo.validateName('x' * 31), isNotNull);
    expect(repo.validateName('Tech'), isNull);
    expect(() => repo.create(''), throwsArgumentError);
  });

  test('add ignores duplicates and unknown symbols; remove and reorder', () {
    final w = repo.create('Mix');
    repo.addSymbols(w.id, ['SBIN', 'ITC', 'SBIN', 'NOPE', 'LT']);
    expect(repo.byId(w.id)!.symbols, ['SBIN', 'ITC', 'LT']);

    repo.move(w.id, 0, 2); // SBIN to the end
    expect(repo.byId(w.id)!.symbols, ['ITC', 'LT', 'SBIN']);

    repo.removeSymbol(w.id, 'LT');
    expect(repo.byId(w.id)!.symbols, ['ITC', 'SBIN']);

    repo.insertSymbol(w.id, 'LT', 1); // undo
    expect(repo.byId(w.id)!.symbols, ['ITC', 'LT', 'SBIN']);
  });

  test('state is restored after restart', () async {
    final w = repo.create('Restart');
    repo.addSymbols(w.id, ['TCS', 'INFY']);
    repo.move(w.id, 1, 0);
    repo.removeSymbol(w.id, 'TCS');
    await Future<void>.delayed(Duration.zero);

    final restored = WatchlistRepository(store)..load();
    expect(restored.watchlists.map((e) => e.name), repo.watchlists.map((e) => e.name));
    expect(restored.byId(w.id)!.symbols, ['INFY']);
    expect(restored.selected!.id, w.id);
  });

  test('corrupt storage does not crash', () {
    final r = WatchlistRepository(InMemoryStore({WatchlistRepository.storageKey: '[1,2'}))
      ..load();
    expect(r.watchlists, isEmpty);
    expect(r.selected, isNull);
  });
}
