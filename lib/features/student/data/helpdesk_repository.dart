import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/app_notification.dart';
import '../domain/appointment.dart';
import '../domain/ticket.dart';
import '../domain/ticket_message.dart';

/// Supabase access for requesters (students and approved staff).
///
/// Every query runs as the signed-in user, so the database's grants and
/// RLS policies decide what is allowed. The explicit `user_id` filters
/// only make intent clear; they are not the security boundary.
/// Status changes go through the workflow functions, never direct updates.
class HelpdeskRepository {
  HelpdeskRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('You are signed out. Sign in again.');
    }
    return id;
  }

  // ---------------------------------------------------------------------
  // Tickets
  // ---------------------------------------------------------------------

  Future<List<Ticket>> fetchMyTickets() async {
    final rows = await _client
        .from('tickets')
        .select()
        .eq('user_id', _userId)
        .order('created_at', ascending: false);
    return rows.map(Ticket.fromMap).toList();
  }

  Future<Ticket?> fetchTicket(String ticketId) async {
    final row = await _client
        .from('tickets')
        .select()
        .eq('id', ticketId)
        .maybeSingle();
    return row == null ? null : Ticket.fromMap(row);
  }

  /// Only the columns requesters are granted. Status, assignment and
  /// resolution notes keep their database defaults.
  Future<Ticket> createTicket({
    required String title,
    required String description,
    required TicketCategory category,
    required TicketPriority priority,
  }) async {
    final row = await _client
        .from('tickets')
        .insert({
          'user_id': _userId,
          'title': title.trim(),
          'description': description.trim(),
          'category': category.value,
          'priority': priority.value,
        })
        .select()
        .single();
    return Ticket.fromMap(row);
  }

  Future<List<TicketMessage>> fetchMessages(String ticketId) async {
    final rows = await _client
        .from('ticket_messages')
        .select()
        .eq('ticket_id', ticketId)
        .order('created_at', ascending: true);
    return rows.map(TicketMessage.fromMap).toList();
  }

  /// Requesters can only send public messages; `is_internal` keeps its
  /// default of false.
  Future<void> sendMessage({
    required String ticketId,
    required String message,
  }) async {
    await _client.from('ticket_messages').insert({
      'ticket_id': ticketId,
      'sender_id': _userId,
      'message': message.trim(),
    });
  }

  Future<void> requestReopen(String ticketId) async {
    await _client.rpc(
      'request_ticket_reopen',
      params: {'target_ticket_id': ticketId},
    );
  }

  // ---------------------------------------------------------------------
  // Appointments
  // ---------------------------------------------------------------------

  Future<List<Appointment>> fetchMyAppointments() async {
    final rows = await _client
        .from('appointments')
        .select()
        .eq('user_id', _userId)
        .order('appointment_date', ascending: false);
    return rows.map(Appointment.fromMap).toList();
  }

  /// Technician, status and duration keep their database defaults. The
  /// booking trigger checks the time is in the future and that the caller
  /// is a student or staff member.
  Future<void> bookAppointment({
    required DateTime appointmentDate,
    required String reason,
    String? ticketId,
  }) async {
    await _client.from('appointments').insert({
      'user_id': _userId,
      'appointment_date': appointmentDate.toUtc().toIso8601String(),
      'reason': reason.trim(),
      'ticket_id': ?ticketId,
    });
  }

  Future<void> cancelAppointment(String appointmentId) async {
    await _client.rpc(
      'cancel_appointment',
      params: {'target_appointment_id': appointmentId},
    );
  }

  // ---------------------------------------------------------------------
  // Notifications
  // ---------------------------------------------------------------------

  Future<List<AppNotification>> fetchNotifications() async {
    final rows = await _client
        .from('notifications')
        .select()
        .eq('user_id', _userId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(AppNotification.fromMap).toList();
  }

  Future<int> countUnreadNotifications() async {
    final rows = await _client
        .from('notifications')
        .select('id')
        .eq('user_id', _userId)
        .isFilter('read_at', null);
    return rows.length;
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', notificationId);
  }

  Future<void> markAllNotificationsRead() async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', _userId)
        .isFilter('read_at', null);
  }

  // ---------------------------------------------------------------------
  // Profile
  // ---------------------------------------------------------------------

  /// Only the name is editable in the app. Role and approval fields are
  /// protected by the database.
  Future<void> updateFullName(String fullName) async {
    await _client
        .from('profiles')
        .update({'full_name': fullName.trim()})
        .eq('id', _userId);
  }
}
