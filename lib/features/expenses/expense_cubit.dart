import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../shared/models/expense.dart';
import 'expense_repository.dart';

part 'expense_state.dart';

class ExpenseCubit extends Cubit<ExpenseState> {
  ExpenseCubit(this._repository) : super(const ExpenseInitial());

  final ExpenseRepository _repository;

  Future<void> load({
    required DateTimeRange dateRange,
    List<String>? categoryIds,
  }) async {
    emit(const ExpenseLoading());
    try {
      final expenses = await _repository.fetchExpenses(
        dateRange: dateRange,
        categoryIds: categoryIds,
      );
      emit(ExpenseLoaded(expenses));
    } catch (e) {
      emit(ExpenseError(e.toString()));
    }
  }
}
