import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../shared/models/booking_source.dart';
import '../../shared/models/booking_type.dart';
import '../../shared/models/expense_category.dart';
import '../../shared/models/payment_destination.dart';
import '../../shared/models/room.dart';
import 'config_repository.dart';

part 'config_state.dart';

class ConfigCubit extends Cubit<ConfigState> {
  ConfigCubit(this._repository) : super(const ConfigInitial());

  final ConfigRepository _repository;

  Future<void> loadConfig() async {
    emit(const ConfigLoading());
    try {
      final results = await Future.wait([
        _repository.fetchRooms(),
        _repository.fetchBookingTypes(),
        _repository.fetchBookingSources(),
        _repository.fetchPaymentDestinations(),
        _repository.fetchExpenseCategories(),
      ]);
      emit(ConfigLoaded(
        rooms: results[0] as List<Room>,
        bookingTypes: results[1] as List<BookingType>,
        bookingSources: results[2] as List<BookingSource>,
        paymentDestinations: results[3] as List<PaymentDestination>,
        expenseCategories: results[4] as List<ExpenseCategory>,
      ));
    } catch (e) {
      emit(ConfigError(e.toString()));
    }
  }

  Future<void> reload() async => loadConfig();
}
