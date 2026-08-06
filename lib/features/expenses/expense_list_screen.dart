import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/expense.dart';
import '../../shared/models/expense_category.dart';
import '../config/config_cubit.dart';
import 'expense_cubit.dart';
import 'expense_repository.dart';

enum _ExpensePeriod { today, monthToDate, lastMonth, yearToDate, custom }

extension _ExpensePeriodLabel on _ExpensePeriod {
  String get label {
    switch (this) {
      case _ExpensePeriod.today:
        return 'Today';
      case _ExpensePeriod.monthToDate:
        return 'Month to Date';
      case _ExpensePeriod.lastMonth:
        return 'Last Month';
      case _ExpensePeriod.yearToDate:
        return 'Year to Date';
      case _ExpensePeriod.custom:
        return 'Custom';
    }
  }
}

class ExpenseListScreen extends StatelessWidget {
  const ExpenseListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ExpenseCubit(ExpenseRepository()),
      child: const _ExpenseListView(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _ExpenseListView extends StatefulWidget {
  const _ExpenseListView();

  @override
  State<_ExpenseListView> createState() => _ExpenseListViewState();
}

class _ExpenseListViewState extends State<_ExpenseListView> {
  _ExpensePeriod _period = _ExpensePeriod.monthToDate;
  DateTimeRange? _customRange;
  List<String>? _categoryIds;

  static final _dateFmt = DateFormat('d MMM');
  static final _amountFmt = NumberFormat('#,##0.##');

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTimeRange _computeRange(_ExpensePeriod period, DateTimeRange? custom) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (period) {
      case _ExpensePeriod.today:
        return DateTimeRange(start: today, end: today);
      case _ExpensePeriod.monthToDate:
        return DateTimeRange(
          start: DateTime(today.year, today.month, 1),
          end: today,
        );
      case _ExpensePeriod.lastMonth:
        final first = DateTime(today.year, today.month - 1, 1);
        final last = DateTime(today.year, today.month, 0);
        return DateTimeRange(start: first, end: last);
      case _ExpensePeriod.yearToDate:
        return DateTimeRange(start: DateTime(today.year, 1, 1), end: today);
      case _ExpensePeriod.custom:
        return custom ??
            DateTimeRange(
              start: DateTime(today.year, today.month, 1),
              end: today,
            );
    }
  }

  void _load() {
    final dateRange = _computeRange(_period, _customRange);
    context.read<ExpenseCubit>().load(
          dateRange: dateRange,
          categoryIds: _categoryIds,
        );
  }

  void _showPeriodSheet(BuildContext context, AppColors colors) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text(
                  'Select Period',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              ..._ExpensePeriod.values.map((p) => ListTile(
                    title: Text(
                      p.label,
                      style: TextStyle(
                        color:
                            _period == p ? colors.accent : colors.textPrimary,
                        fontWeight:
                            _period == p ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    trailing: _period == p
                        ? Icon(Icons.check_rounded,
                            color: colors.accent, size: 18)
                        : null,
                    onTap: () {
                      Navigator.pop(context);
                      if (p == _ExpensePeriod.custom) {
                        setState(() => _period = p);
                        _pickCustomRange(context);
                      } else {
                        setState(() {
                          _period = p;
                          _customRange = null;
                        });
                        _load();
                      }
                    },
                  )),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickCustomRange(BuildContext context) async {
    final colors = Theme.of(context).extension<AppColors>()!;
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: DateTime(now.year, now.month, now.day),
          ),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: colors.accent,
              ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = DateTimeRange(
          start:
              DateTime(picked.start.year, picked.start.month, picked.start.day),
          end: DateTime(picked.end.year, picked.end.month, picked.end.day),
        );
      });
      _load();
    }
  }

  Future<void> _openAddEdit(BuildContext context, [Expense? expense]) async {
    final saved = await context.push<bool>('/expense/edit', extra: expense);
    if ((saved ?? false) && mounted) _load();
  }

  int get _activeFilterCount => _categoryIds != null ? 1 : 0;

  Future<void> _openFiltersSheet(
    BuildContext context, {
    required AppColors colors,
    required List<ExpenseCategory> categories,
  }) async {
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FiltersSheet(
        colors: colors,
        categories: categories,
        selectedCategoryIds: _categoryIds ?? [],
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _categoryIds = result.isEmpty ? null : result;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final configState = context.watch<ConfigCubit>().state;
    final categories =
        configState is ConfigLoaded ? configState.expenseCategories : <ExpenseCategory>[];
    final categoryNames = {for (final c in categories) c.id: c.name};

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.nav,
        elevation: 0,
        title: Text(
          'Expenses',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: colors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: _PeriodChip(
                    colors: colors,
                    label: _period == _ExpensePeriod.custom &&
                            _customRange != null
                        ? '${_dateFmt.format(_customRange!.start)} – ${_dateFmt.format(_customRange!.end)}'
                        : _period.label,
                    onTap: () => _showPeriodSheet(context, colors),
                  ),
                ),
                const SizedBox(width: 8),
                _FiltersPill(
                  activeCount: _activeFilterCount,
                  colors: colors,
                  onTap: () => _openFiltersSheet(
                    context,
                    colors: colors,
                    categories: categories,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.border),
          Expanded(
            child: BlocBuilder<ExpenseCubit, ExpenseState>(
              builder: (context, state) {
                if (state is ExpenseLoading || state is ExpenseInitial) {
                  return _ShimmerSkeleton(colors: colors);
                }
                if (state is ExpenseError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        state.message,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (state is ExpenseLoaded) {
                  if (state.expenses.isEmpty) {
                    return Center(
                      child: Text(
                        'No expenses found for the selected filters.',
                        style: TextStyle(
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: colors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  final total = state.expenses
                      .fold<double>(0, (sum, e) => sum + e.amount);
                  return Column(
                    children: [
                      Container(
                        color: colors.surface,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        child: Row(
                          children: [
                            Text(
                              '${state.expenses.length} expense${state.expenses.length == 1 ? '' : 's'}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: colors.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Total ₹${_amountFmt.format(total)}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: colors.border),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: state.expenses.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                _openAddEdit(context, state.expenses[i]),
                            child: _ExpenseCard(
                              expense: state.expenses[i],
                              categoryName:
                                  categoryNames[state.expenses[i].categoryId],
                              colors: colors,
                              amountFmt: _amountFmt,
                              dateFmt: _dateFmt,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: colors.accent,
        onPressed: () => _openAddEdit(context),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({
    required this.colors,
    required this.categories,
    required this.selectedCategoryIds,
  });

  final AppColors colors;
  final List<ExpenseCategory> categories;
  final List<String> selectedCategoryIds;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late List<String> _categoryIds;

  @override
  void initState() {
    super.initState();
    _categoryIds = List.from(widget.selectedCategoryIds);
  }

  void _toggle(String id) {
    setState(() {
      if (_categoryIds.contains(id)) {
        _categoryIds.remove(id);
      } else {
        _categoryIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 28,
                height: 3,
                decoration: BoxDecoration(
                  color: colors.sheetHandle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Text(
                      'Filters',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() => _categoryIds.clear()),
                      child: Text(
                        'Clear All',
                        style: TextStyle(color: colors.accent),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: colors.border),
              Expanded(
                child: widget.categories.isEmpty
                    ? Center(
                        child: Text(
                          'No expense categories configured.',
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.textSecondary,
                          ),
                        ),
                      )
                    : ListView(
                        controller: scrollController,
                        children: [
                          Padding(
                            padding:
                                const EdgeInsets.fromLTRB(16, 14, 16, 4),
                            child: Text(
                              'CATEGORY',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                          for (final c in widget.categories)
                            CheckboxListTile(
                              value: _categoryIds.contains(c.id),
                              activeColor: colors.accent,
                              dense: true,
                              title: Text(
                                c.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: colors.textPrimary,
                                ),
                              ),
                              onChanged: (_) => _toggle(c.id),
                            ),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context)
                        .pop<List<String>>(List<String>.from(_categoryIds)),
                    child: const Text('Apply'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.colors,
    required this.label,
    required this.onTap,
  });

  final AppColors colors;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.date_range_rounded, size: 15, color: colors.accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.arrow_drop_down_rounded,
                size: 18, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _FiltersPill extends StatelessWidget {
  const _FiltersPill({
    required this.activeCount,
    required this.colors,
    required this.onTap,
  });

  final int activeCount;
  final AppColors colors;
  final VoidCallback onTap;

  String get _label => activeCount == 0 ? 'Filters' : 'Filters ($activeCount)';

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colors.accentSubtle,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _label,
              style: TextStyle(
                fontSize: 13,
                color: colors.accent,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.tune, size: 14, color: colors.accent),
          ],
        ),
      ),
    );
  }
}

class _ExpenseCard extends StatelessWidget {
  const _ExpenseCard({
    required this.expense,
    required this.categoryName,
    required this.colors,
    required this.amountFmt,
    required this.dateFmt,
  });

  final Expense expense;
  final String? categoryName;
  final AppColors colors;
  final NumberFormat amountFmt;
  final DateFormat dateFmt;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${dateFmt.format(expense.expenseDate)}  ·  ${categoryName ?? 'Not specified'}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '₹${amountFmt.format(expense.amount)}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.accent,
                ),
              ),
            ],
          ),
          if (expense.description != null &&
              expense.description!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              expense.description!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ],
          if (expense.attachments.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.attach_file_rounded,
                    size: 14, color: colors.textSecondary),
                const SizedBox(width: 4),
                Text(
                  '${expense.attachments.length}',
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ShimmerSkeleton extends StatelessWidget {
  const _ShimmerSkeleton({required this.colors});
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: List.generate(
        5,
        (i) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            height: 72,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border),
            ),
          ),
        ),
      ),
    );
  }
}
