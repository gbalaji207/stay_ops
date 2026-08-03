part of 'expense_cubit.dart';

abstract class ExpenseState extends Equatable {
  const ExpenseState();
}

class ExpenseInitial extends ExpenseState {
  const ExpenseInitial();

  @override
  List<Object?> get props => [];
}

class ExpenseLoading extends ExpenseState {
  const ExpenseLoading();

  @override
  List<Object?> get props => [];
}

class ExpenseLoaded extends ExpenseState {
  const ExpenseLoaded(this.expenses);

  final List<Expense> expenses;

  @override
  List<Object?> get props => [expenses];
}

class ExpenseError extends ExpenseState {
  const ExpenseError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
