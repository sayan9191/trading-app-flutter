import 'package:flutter/foundation.dart';

@immutable
class Watchlist {
  const Watchlist({required this.id, required this.name, required this.symbols});

  final String id;
  final String name;

  /// Ordered, unique symbols.
  final List<String> symbols;

  Watchlist copyWith({String? name, List<String>? symbols}) => Watchlist(
        id: id,
        name: name ?? this.name,
        symbols: List.unmodifiable(symbols ?? this.symbols),
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'symbols': symbols};

  factory Watchlist.fromJson(Map<String, dynamic> json) => Watchlist(
        id: json['id'] as String,
        name: json['name'] as String,
        symbols: List.unmodifiable((json['symbols'] as List).cast<String>()),
      );
}
