import '../../../core/formatting.dart';

/// A row in `public.notifications`. Created only by database triggers.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    this.ticketId,
    this.appointmentId,
    this.readAt,
  });

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? '',
      message: (map['message'] as String?) ?? '',
      type: (map['type'] as String?) ?? 'general',
      ticketId: map['ticket_id'] as String?,
      appointmentId: map['appointment_id'] as String?,
      readAt: parseOptionalTimestamp(map['read_at']),
      createdAt: parseTimestamp(map['created_at']),
    );
  }

  final String id;
  final String title;
  final String message;
  final String type;
  final String? ticketId;
  final String? appointmentId;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isRead => readAt != null;
}
