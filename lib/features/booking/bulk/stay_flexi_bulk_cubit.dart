import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants.dart';
import '../../../shared/models/room.dart';
import '../booking_group_input.dart';
import '../booking_repository.dart';
import '../wizard/sf_booking_prefill.dart';

enum BulkItemStatus { pending, processing, success, skipped, failed }

class BulkItemResult extends Equatable {
  const BulkItemResult({
    required this.sfId,
    this.status = BulkItemStatus.pending,
    this.message,
  });

  final String sfId;
  final BulkItemStatus status;
  final String? message;

  BulkItemResult copyWith({BulkItemStatus? status, String? message}) =>
      BulkItemResult(
        sfId: sfId,
        status: status ?? this.status,
        message: message,
      );

  @override
  List<Object?> get props => [sfId, status, message];
}

class StayFlexiBulkState extends Equatable {
  const StayFlexiBulkState({this.items = const [], this.running = false});

  final List<BulkItemResult> items;
  final bool running;

  bool get hasStarted => items.isNotEmpty;
  bool get isDone => hasStarted && !running;

  int count(BulkItemStatus s) => items.where((i) => i.status == s).length;

  @override
  List<Object?> get props => [items, running];
}

/// Imports many Stay Flexi bookings in one run. Each ID goes through the same
/// steps as the single-ID flow (duplicate check → SF lookup → prefill →
/// conflict check → save) and produces its own success / skipped / failed
/// result. Conflicts are skipped (never overwritten); unmatched sources fail.
class StayFlexiBulkCubit extends Cubit<StayFlexiBulkState> {
  StayFlexiBulkCubit(this._repository) : super(const StayFlexiBulkState());

  final BookingRepository _repository;

  static const int maxBatch = 50;

  /// Splits pasted text on whitespace / commas / semicolons, trims, drops empties.
  /// Duplicates are preserved (reported later as skipped) so the user sees every ID.
  static List<String> parseIds(String raw) => raw
      .split(RegExp(r'[\s,;]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Future<void> import(
    List<String> ids, {
    required List<Room> rooms,
    required List<dynamic> activeSources,
    required List<dynamic> activeDestinations,
  }) async {
    if (state.running || ids.isEmpty) return;
    // Capture the property up front so a mid-run switch can't mix properties.
    final propertyId = AppConstants.propertyId;
    emit(StayFlexiBulkState(
      items: [for (final id in ids) BulkItemResult(sfId: id)],
      running: true,
    ));
    await _run(
      List.generate(ids.length, (i) => i),
      propertyId,
      rooms,
      activeSources,
      activeDestinations,
    );
  }

  /// Re-runs only the failed items, keeping earlier results intact.
  Future<void> retryFailed({
    required List<Room> rooms,
    required List<dynamic> activeSources,
    required List<dynamic> activeDestinations,
  }) async {
    if (state.running) return;
    final propertyId = AppConstants.propertyId;
    final indexes = <int>[
      for (var i = 0; i < state.items.length; i++)
        if (state.items[i].status == BulkItemStatus.failed) i,
    ];
    if (indexes.isEmpty) return;
    final items = [...state.items];
    for (final i in indexes) {
      items[i] = BulkItemResult(sfId: items[i].sfId);
    }
    emit(StayFlexiBulkState(items: items, running: true));
    await _run(indexes, propertyId, rooms, activeSources, activeDestinations);
  }

  Future<void> _run(
    List<int> indexes,
    String propertyId,
    List<Room> rooms,
    List<dynamic> activeSources,
    List<dynamic> activeDestinations,
  ) async {
    final seen = <String>{
      for (final it in state.items)
        if (it.status == BulkItemStatus.success) it.sfId,
    };
    for (final i in indexes) {
      if (isClosed) return;
      final sfId = state.items[i].sfId;

      if (AppConstants.propertyId != propertyId) {
        _set(i, BulkItemStatus.failed, 'Property changed — import stopped');
        continue;
      }
      if (!seen.add(sfId)) {
        _set(i, BulkItemStatus.skipped, 'Duplicate ID in the pasted list');
        continue;
      }

      _set(i, BulkItemStatus.processing, null);
      final result = await _processOne(
        sfId,
        rooms: rooms,
        activeSources: activeSources,
        activeDestinations: activeDestinations,
      );
      if (isClosed) return;
      // Allow a failed ID to be retried later within the same pasted list.
      if (result.status != BulkItemStatus.success) seen.remove(sfId);
      _set(i, result.status, result.message);
    }
    if (!isClosed) emit(StayFlexiBulkState(items: state.items, running: false));
  }

  Future<({BulkItemStatus status, String? message})> _processOne(
    String sfId, {
    required List<Room> rooms,
    required List<dynamic> activeSources,
    required List<dynamic> activeDestinations,
  }) async {
    ({BulkItemStatus status, String? message}) r(
            BulkItemStatus s, String? m) =>
        (status: s, message: m);

    try {
      if (await _repository.stayFlexiBookingExists(sfId)) {
        return r(BulkItemStatus.skipped, 'Already added');
      }

      final json = await _repository.fetchStayFlexiBooking(sfId);
      if (json == null || json['error'] != null) {
        return r(BulkItemStatus.failed,
            json?['error']?.toString() ?? 'No booking found for this ID');
      }

      final prefill = SfBookingPrefill.fromJson(
        {...json, 'sfBookingId': json['sfBookingId'] ?? sfId},
        activeSources: activeSources,
        activeDestinations: activeDestinations,
      );

      final problem = _validate(prefill, json, rooms);
      if (problem != null) return r(BulkItemStatus.failed, problem);

      final input = BookingGroupInput(
        roomId: prefill.roomId!,
        checkIn: DateTime(prefill.checkIn!.year, prefill.checkIn!.month,
            prefill.checkIn!.day, 12),
        checkOut: DateTime(prefill.checkOut!.year, prefill.checkOut!.month,
            prefill.checkOut!.day, 11),
        totalAmount: prefill.grossAmount ?? 0,
        paymentReceived: false,
        bookingDate: prefill.bookingDate ?? DateTime.now(),
        bookingTypeId: prefill.bookingTypeId,
        bookingSourceId: prefill.bookingSourceId,
        paymentDestinationId: prefill.paymentDestinationId,
        customerName: prefill.customerName,
        stayFlexiBookingId: sfId,
        otaBookingId: prefill.otaBookingId,
        taxAmount: prefill.taxAmount,
        commissionInclTax: prefill.commissionInclTax,
        taxDeduction: prefill.taxDeduction,
        netAmountOverride: prefill.netAmount,
      );

      final conflicts = await _repository.checkConflicts(
        input.roomId,
        input.checkInDatetime,
        input.checkOutDatetime,
      );
      if (conflicts.isNotEmpty) {
        final c = conflicts.first;
        final who = (c.customerName?.isNotEmpty ?? false)
            ? c.customerName!
            : 'another booking';
        final extra = conflicts.length > 1 ? ' (+${conflicts.length - 1} more)' : '';
        return r(BulkItemStatus.skipped,
            'Conflicts with $who in ${c.roomName}$extra — add it individually to overwrite');
      }

      await _repository.saveBookingGroup(input);
      final room = rooms.firstWhere((x) => x.id == input.roomId);
      return r(BulkItemStatus.success,
          '${prefill.customerName ?? 'Booking'} · ${room.name}');
    } on FunctionException catch (e) {
      return r(BulkItemStatus.failed,
          e.details?.toString() ?? 'Failed to fetch booking from Stay Flexi');
    } catch (e) {
      return r(BulkItemStatus.failed, 'Error: $e');
    }
  }

  /// Returns a human-readable reason when the prefill can't be saved as-is.
  String? _validate(
      SfBookingPrefill p, Map<String, dynamic> json, List<Room> rooms) {
    if (p.roomId == null) return 'Room not mapped in Stay Flexi';
    if (!rooms.any((r) => r.id == p.roomId && r.isActive)) {
      return 'Room not found or inactive in this property';
    }
    if (p.checkIn == null || p.checkOut == null) {
      return 'Check-in / check-out dates missing';
    }
    if (p.checkOut!.isBefore(p.checkIn!)) return 'Check-out is before check-in';
    if (p.bookingSourceId == null) {
      final name = json['booking_source'] as String?;
      return name == null || name.isEmpty
          ? 'Booking source missing'
          : 'Booking source "$name" not found in settings';
    }
    if ((p.grossAmount ?? 0) <= 0 && (p.netAmount ?? 0) <= 0) {
      return 'Amount missing';
    }
    return null;
  }

  void _set(int index, BulkItemStatus status, String? message) {
    final items = [...state.items];
    items[index] = items[index].copyWith(status: status, message: message);
    emit(StayFlexiBulkState(items: items, running: state.running));
  }
}
