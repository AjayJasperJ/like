import 'package:equatable/equatable.dart';

/// A shopping list item with optional unit-safe combined measures.
class ShoppingItem extends Equatable {
  final String id;
  final String name;
  final String measure;
  final bool isPurchased;

  const ShoppingItem({
    required this.id,
    required this.name,
    required this.measure,
    this.isPurchased = false,
  });

  ShoppingItem copyWith({
    String? id,
    String? name,
    String? measure,
    bool? isPurchased,
  }) =>
      ShoppingItem(
        id: id ?? this.id,
        name: name ?? this.name,
        measure: measure ?? this.measure,
        isPurchased: isPurchased ?? this.isPurchased,
      );

  factory ShoppingItem.fromJson(Map<String, dynamic> json) => ShoppingItem(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        measure: (json['measure'] ?? '').toString(),
        isPurchased: json['isPurchased'] == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'measure': measure,
        'isPurchased': isPurchased,
      };

  @override
  List<Object?> get props => [id, name, measure, isPurchased];
}
