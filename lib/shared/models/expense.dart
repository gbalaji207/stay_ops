import 'package:equatable/equatable.dart';

import 'attachment.dart';

class Expense extends Equatable {
  const Expense({
    required this.id,
    required this.propertyId,
    required this.expenseDate,
    this.categoryId,
    this.description,
    required this.amount,
    required this.isActive,
    required this.createdAt,
    this.updatedAt,
    this.attachments = const [],
  });

  final String id;
  final String propertyId;
  final DateTime expenseDate;
  final String? categoryId;
  final String? description;
  final double amount;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final List<Attachment> attachments;

  factory Expense.fromJson(Map<String, dynamic> json) {
    final attachmentRows = json['expense_attachments'] as List<dynamic>?;
    return Expense(
      id: json['id'] as String,
      propertyId: json['property_id'] as String,
      expenseDate: DateTime.parse(json['expense_date'] as String),
      categoryId: json['category_id'] as String?,
      description: json['description'] as String?,
      amount: (json['amount'] as num).toDouble(),
      isActive: json['is_active'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toLocal()
          : null,
      attachments: attachmentRows
              ?.map((e) => Attachment.fromJson(
                  (e as Map<String, dynamic>)['attachments']
                      as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'property_id': propertyId,
      'expense_date':
          '${expenseDate.year.toString().padLeft(4, '0')}-${expenseDate.month.toString().padLeft(2, '0')}-${expenseDate.day.toString().padLeft(2, '0')}',
      'category_id': categoryId,
      'description': description,
      'amount': amount,
      'is_active': isActive,
    };
  }

  Expense copyWith({
    DateTime? expenseDate,
    String? categoryId,
    String? description,
    double? amount,
    bool? isActive,
  }) {
    return Expense(
      id: id,
      propertyId: propertyId,
      expenseDate: expenseDate ?? this.expenseDate,
      categoryId: categoryId ?? this.categoryId,
      description: description ?? this.description,
      amount: amount ?? this.amount,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt,
      attachments: attachments,
    );
  }

  @override
  List<Object?> get props => [
        id,
        propertyId,
        expenseDate,
        categoryId,
        description,
        amount,
        isActive,
        createdAt,
        updatedAt,
        attachments,
      ];
}
