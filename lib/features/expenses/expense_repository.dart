import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants.dart';
import '../../shared/models/expense.dart';

class ExpenseRepository {
  final _client = Supabase.instance.client;

  static const _selectWithAttachments =
      '*,expense_attachments(attachments(*))';

  Future<List<Expense>> fetchExpenses({
    required DateTimeRange dateRange,
    List<String>? categoryIds,
  }) async {
    final startStr = _dateOnly(dateRange.start);
    final endStr = _dateOnly(dateRange.end);

    var query = _client
        .from('expenses')
        .select(_selectWithAttachments)
        .eq('property_id', AppConstants.propertyId)
        .eq('is_active', true)
        .gte('expense_date', startStr)
        .lte('expense_date', endStr);

    if (categoryIds != null && categoryIds.isNotEmpty) {
      query = query.inFilter('category_id', categoryIds);
    }

    final response = await query
        .order('expense_date', ascending: false)
        .order('created_at', ascending: false);

    return (response as List)
        .map((e) => Expense.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Expense> insertExpense(Expense expense) async {
    final response = await _client
        .from('expenses')
        .insert(expense.toJson())
        .select()
        .single();
    return Expense.fromJson(response);
  }

  Future<void> updateExpense(String id, Expense expense) async {
    final data = expense.toJson()
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
    await _client.from('expenses').update(data).eq('id', id);
  }

  Future<void> softDeleteExpense(String id) async {
    await _client.from('expenses').update({
      'is_active': false,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> linkAttachment(String expenseId, String attachmentId) async {
    await _client.from('expense_attachments').insert({
      'expense_id': expenseId,
      'attachment_id': attachmentId,
    });
  }

  Future<void> unlinkAttachment(String expenseId, String attachmentId) async {
    await _client
        .from('expense_attachments')
        .delete()
        .eq('expense_id', expenseId)
        .eq('attachment_id', attachmentId);
  }

  String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
