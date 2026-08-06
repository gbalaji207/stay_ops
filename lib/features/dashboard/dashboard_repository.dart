import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants.dart';
import '../../shared/models/booking_group.dart';

class DashboardRevenueRow {
  const DashboardRevenueRow({
    required this.amount,
    required this.bookingGroupId,
    required this.bookingSourceId,
  });

  final double amount; // booking_days.amount — net per night
  final String bookingGroupId;
  final String? bookingSourceId;
}

class DashboardRepository {
  final _client = Supabase.instance.client;

  static const _groupSelect =
      '*, booking_types(*), booking_sources(*), rooms(*)';

  /// Fetches booking groups where check_in falls within [range].
  /// Optionally filters to a single [roomId].
  Future<List<BookingGroup>> fetchDashboardGroups(
    DateTimeRange range, {
    String? roomId,
  }) async {
    var query = _client
        .from('booking_groups')
        .select(_groupSelect)
        .eq('property_id', AppConstants.propertyId)
        .eq('is_active', true)
        .gte('check_in', _fmt(range.start))
        .lte('check_in', _fmt(range.end));

    if (roomId != null) {
      query = query.eq('room_id', roomId);
    }

    final rows = await query.order('check_in', ascending: true);
    return (rows as List)
        .map((r) => BookingGroup.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  /// Fetches per-night net revenue rows (booking_days.amount) within [range],
  /// so revenue is attributed to the nights it was actually earned on rather
  /// than lumped onto the booking's check-in date. Optionally filters to a
  /// single [roomId].
  Future<List<DashboardRevenueRow>> fetchRevenueRows(
    DateTimeRange range, {
    String? roomId,
  }) async {
    var query = _client
        .from('booking_days')
        .select(
          'amount, booking_group_id, '
          'booking_groups!inner(booking_source_id, is_active)',
        )
        .eq('property_id', AppConstants.propertyId)
        .eq('is_active', true)
        .gte('booking_date', _fmt(range.start))
        .lte('booking_date', _fmt(range.end));

    if (roomId != null) {
      query = query.eq('room_id', roomId);
    }

    final rows = await query;
    return (rows as List)
        .where((r) {
          final bg = r['booking_groups'] as Map<String, dynamic>;
          return bg['is_active'] == true;
        })
        .map((r) {
          final bg = r['booking_groups'] as Map<String, dynamic>;
          return DashboardRevenueRow(
            amount: (r['amount'] as num).toDouble(),
            bookingGroupId: r['booking_group_id'] as String,
            bookingSourceId: bg['booking_source_id'] as String?,
          );
        })
        .toList();
  }

  /// Counts distinct occupied room-days within [range] for occupancy calculation.
  /// Returns a set of (roomId, date) pairs represented as their count.
  Future<int> fetchOccupiedRoomDays(
    DateTimeRange range, {
    String? roomId,
  }) async {
    var query = _client
        .from('booking_days')
        .select('room_id, booking_date')
        .eq('property_id', AppConstants.propertyId)
        .eq('is_active', true)
        .gte('booking_date', _fmt(range.start))
        .lte('booking_date', _fmt(range.end));

    if (roomId != null) {
      query = query.eq('room_id', roomId);
    }

    final rows = await query;
    // Count distinct (room_id, booking_date) pairs
    final pairs = (rows as List)
        .map((r) => '${r['room_id']}_${r['booking_date']}')
        .toSet();
    return pairs.length;
  }

  /// Sums expense amounts within [range]. Not room-scoped — expenses have
  /// no room association.
  Future<double> fetchTotalExpenses(DateTimeRange range) async {
    final rows = await _client
        .from('expenses')
        .select('amount')
        .eq('property_id', AppConstants.propertyId)
        .eq('is_active', true)
        .gte('expense_date', _fmt(range.start))
        .lte('expense_date', _fmt(range.end));

    return (rows as List).fold<double>(
      0,
      (sum, r) =>
          sum + ((r as Map<String, dynamic>)['amount'] as num).toDouble(),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  String _fmt(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
