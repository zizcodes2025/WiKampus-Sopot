import '../../../core/formatting.dart';

/// A message on a ticket. RLS never returns internal technician notes to
/// requesters, so [isInternal] is only ever true for technicians.
class TicketMessage {
  const TicketMessage({
    required this.id,
    required this.ticketId,
    required this.senderId,
    required this.message,
    required this.isInternal,
    required this.createdAt,
  });

  factory TicketMessage.fromMap(Map<String, dynamic> map) {
    return TicketMessage(
      id: map['id'] as String,
      ticketId: map['ticket_id'] as String,
      senderId: map['sender_id'] as String,
      message: (map['message'] as String?) ?? '',
      isInternal: (map['is_internal'] as bool?) ?? false,
      createdAt: parseTimestamp(map['created_at']),
    );
  }

  final String id;
  final String ticketId;
  final String senderId;
  final String message;
  final bool isInternal;
  final DateTime createdAt;
}
