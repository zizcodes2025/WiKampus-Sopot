import '../../../core/formatting.dart';

/// Values allowed by `appointments_status_check`.
enum AppointmentStatus {
  pending('pending', 'Awaiting confirmation'),
  confirmed('confirmed', 'Confirmed'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled'),
  rejected('rejected', 'Declined'),
  unknown('', 'Unknown');

  const AppointmentStatus(this.value, this.label);

  final String value;
  final String label;

  static AppointmentStatus fromDatabase(Object? value) {
    return values.firstWhere(
      (status) => status != unknown && status.value == value,
      orElse: () => unknown,
    );
  }

  bool get isActive => this == pending || this == confirmed;
}

class Appointment {
  const Appointment({
    required this.id,
    required this.userId,
    required this.appointmentDate,
    required this.durationMinutes,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.technicianId,
    this.ticketId,
    this.notes,
  });

  factory Appointment.fromMap(Map<String, dynamic> map) {
    return Appointment(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      technicianId: map['technician_id'] as String?,
      ticketId: map['ticket_id'] as String?,
      appointmentDate: parseTimestamp(map['appointment_date']),
      durationMinutes: (map['duration_minutes'] as num?)?.toInt() ?? 30,
      reason: (map['reason'] as String?) ?? '',
      status: AppointmentStatus.fromDatabase(map['status']),
      notes: map['notes'] as String?,
      createdAt: parseTimestamp(map['created_at']),
    );
  }

  final String id;
  final String userId;
  final String? technicianId;
  final String? ticketId;
  final DateTime appointmentDate;
  final int durationMinutes;
  final String reason;
  final AppointmentStatus status;
  final String? notes;
  final DateTime createdAt;

  DateTime get endsAt =>
      appointmentDate.add(Duration(minutes: durationMinutes));

  /// Matches the rule in `cancel_appointment()`: pending or confirmed,
  /// and not yet started.
  bool isCancellable(DateTime now) =>
      status.isActive && appointmentDate.isAfter(now);

  bool isUpcoming(DateTime now) => isCancellable(now);
}
