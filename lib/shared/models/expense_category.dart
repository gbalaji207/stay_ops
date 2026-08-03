import 'package:equatable/equatable.dart';

class ExpenseCategory extends Equatable {
  const ExpenseCategory({
    required this.id,
    required this.propertyId,
    required this.name,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String propertyId;
  final String name;
  final int sortOrder;
  final bool isActive;

  factory ExpenseCategory.fromJson(Map<String, dynamic> json) {
    return ExpenseCategory(
      id: json['id'] as String,
      propertyId: json['property_id'] as String,
      name: json['name'] as String,
      sortOrder: json['sort_order'] as int,
      isActive: json['is_active'] as bool,
    );
  }

  @override
  List<Object?> get props => [id, propertyId, name, sortOrder, isActive];
}
