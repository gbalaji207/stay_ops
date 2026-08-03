import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/models/expense.dart';
import '../../shared/models/expense_category.dart';
import '../../shared/repositories/attachment_repository.dart';
import '../../shared/widgets/app_date_picker.dart';
import '../../shared/widgets/app_dropdown_field.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/attachment_picker.dart';
import '../config/config_cubit.dart';
import 'expense_repository.dart';

class AddEditExpenseScreen extends StatefulWidget {
  const AddEditExpenseScreen({super.key, this.existingExpense});

  final Expense? existingExpense;

  @override
  State<AddEditExpenseScreen> createState() => _AddEditExpenseScreenState();
}

class _AddEditExpenseScreenState extends State<AddEditExpenseScreen> {
  final _expenseRepository = ExpenseRepository();
  final _attachmentRepository = AttachmentRepository();

  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;
  DateTime _expenseDate = DateTime.now();
  String? _categoryId;
  PickedAttachments _picked =
      const PickedAttachments(staged: [], removedExisting: []);

  bool _loading = false;
  String? _error;

  bool get _isEditing => widget.existingExpense != null;

  @override
  void initState() {
    super.initState();
    final expense = widget.existingExpense;
    _amountController =
        TextEditingController(text: expense != null && expense.amount > 0
            ? expense.amount.toStringAsFixed(2)
            : '');
    _descriptionController =
        TextEditingController(text: expense?.description ?? '');
    if (expense != null) {
      _expenseDate = expense.expenseDate;
      _categoryId = expense.categoryId;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  double? get _parsedAmount =>
      double.tryParse(_amountController.text.replaceAll(',', '').trim());

  bool get _canSave => _categoryId != null && (_parsedAmount ?? 0) > 0;

  Future<void> _save() async {
    final amount = _parsedAmount;
    if (amount == null || amount <= 0 || _categoryId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final description = _descriptionController.text.trim();
      final existing = widget.existingExpense;
      final expense = Expense(
        id: existing?.id ?? '',
        propertyId: AppConstants.propertyId,
        expenseDate: _expenseDate,
        categoryId: _categoryId,
        description: description.isEmpty ? null : description,
        amount: amount,
        isActive: true,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );

      final String expenseId;
      if (existing == null) {
        final saved = await _expenseRepository.insertExpense(expense);
        expenseId = saved.id;
      } else {
        await _expenseRepository.updateExpense(existing.id, expense);
        expenseId = existing.id;
      }

      for (final removed in _picked.removedExisting) {
        await _attachmentRepository.deleteAttachment(removed.id);
        await _expenseRepository.unlinkAttachment(expenseId, removed.id);
      }

      for (final file in _picked.staged) {
        final uploaded = await _attachmentRepository.uploadAttachment(
          AppConstants.propertyId,
          'expense/$expenseId',
          file,
        );
        await _expenseRepository.linkAttachment(expenseId, uploaded.id);
      }

      if (mounted) context.pop(true);
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Could not save: $e';
      });
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final colors = Theme.of(context).extension<AppColors>()!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Expense'),
        content: const Text(
          'This will permanently remove this expense. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: colors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    setState(() => _loading = true);
    try {
      await _expenseRepository.softDeleteExpense(widget.existingExpense!.id);
      if (context.mounted) context.pop(true);
    } catch (e) {
      if (context.mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete expense: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final configState = context.watch<ConfigCubit>().state;
    final categories =
        configState is ConfigLoaded ? configState.expenseCategories : <ExpenseCategory>[];

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _isEditing ? 'Edit Expense' : 'Add Expense',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          color: colors.textPrimary,
          onPressed: () => context.pop(false),
        ),
        actions: _isEditing
            ? [
                IconButton(
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: _loading ? null : colors.danger,
                  ),
                  tooltip: 'Delete expense',
                  onPressed: _loading ? null : () => _confirmDelete(context),
                ),
              ]
            : null,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppDatePicker(
                    label: 'Expense date',
                    selectedDate: _expenseDate,
                    lastDate: DateTime.now(),
                    onDateSelected: (d) => setState(() => _expenseDate = d),
                  ),
                  const SizedBox(height: 14),
                  AppDropdownField<String>(
                    label: 'Category *',
                    value: _categoryId,
                    items: categories
                        .map((c) => AppDropdownItem(value: c.id, label: c.name))
                        .toList(),
                    onChanged: (v) => setState(() => _categoryId = v),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Description',
                    controller: _descriptionController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.newline,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Amount',
                    controller: _amountController,
                    prefixText: '₹ ',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d,.]')),
                    ],
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'ATTACHMENTS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AttachmentPicker(
                    existingAttachments:
                        widget.existingExpense?.attachments ?? const [],
                    onChanged: (picked) => setState(() => _picked = picked),
                    fetchExistingBytes: (a) =>
                        _attachmentRepository.downloadAttachment(a.filePath),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: TextStyle(fontSize: 13, color: colors.danger),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton(
                    onPressed: (_loading || !_canSave) ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _loading
                        ? SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          )
                        : const Text(
                            'Save Expense',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
