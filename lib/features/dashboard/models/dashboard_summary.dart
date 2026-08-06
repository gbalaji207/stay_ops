import 'package:equatable/equatable.dart';

class SourceBreakdown extends Equatable {
  const SourceBreakdown({
    required this.sourceName,
    required this.revenue,
    required this.bookingCount,
  });

  final String sourceName;
  final double revenue;
  final int bookingCount;

  @override
  List<Object?> get props => [sourceName, revenue, bookingCount];
}

class DestinationBreakdown extends Equatable {
  const DestinationBreakdown({
    required this.destinationName,
    required this.revenue,
    required this.bookingCount,
  });

  final String destinationName;
  final double revenue; // net collected (actual_payment_amount where received)
  final int bookingCount;

  @override
  List<Object?> get props => [destinationName, revenue, bookingCount];
}

class DashboardSummary extends Equatable {
  const DashboardSummary({
    required this.occupancyPct,
    required this.revenue,
    required this.pendingReceivables,
    required this.totalBookings,
    required this.totalNights,
    required this.paymentsCollected,
    required this.adr,
    required this.revpar,
    required this.bySource,
    required this.byDestination,
    required this.totalExpenses,
  });

  final double occupancyPct;

  /// Net revenue (total_amount minus commission and TDS/TCS).
  final double revenue;
  final double pendingReceivables;
  final int totalBookings;

  /// Total room nights sold in the period (one per booking_days row).
  final int totalNights;
  final double paymentsCollected;

  /// Average Daily Rate = net revenue / total room nights sold
  final double adr;

  /// Revenue Per Available Room = net revenue / (rooms × days in period)
  final double revpar;

  final List<SourceBreakdown> bySource;
  final List<DestinationBreakdown> byDestination;

  /// Sum of expense amounts within the selected period (not room-scoped).
  final double totalExpenses;

  @override
  List<Object?> get props => [
        occupancyPct,
        revenue,
        pendingReceivables,
        totalBookings,
        totalNights,
        paymentsCollected,
        adr,
        revpar,
        bySource,
        byDestination,
        totalExpenses,
      ];
}
