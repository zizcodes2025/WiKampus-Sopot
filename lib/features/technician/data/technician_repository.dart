import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/domain/user_profile.dart';
import '../../student/domain/appointment.dart';
import '../../student/domain/ticket.dart';
import '../../student/domain/ticket_message.dart';

/// Supabase access for technicians.
///
/// Reads rely on the technician RLS policies. Every state change goes
/// through a SECURITY DEFINER workflow function that checks the caller is
/// a technician and that the transition is allowed; the app never writes
/// status, assignment or resolution notes directly.
class TechnicianRepository {
  TechnicianRepository(this._client);

  final SupabaseClient _client;

  String get currentUserId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('You are signed out. Sign in again.');
    }
    return id;
  }

  // ---------------------------------------------------------------------
  // Tickets
  // ---------------------------------------------------------------------

  /// Unassigned tickets a technician can claim, matching the rule in
  /// `assign_ticket_to_self()`.
  Future<List<Ticket>> fetchQueue() async {
    final rows = await _client
        .from('tickets')
        .select()
        .isFilter('assigned_technician_id', null)
        .inFilter('status', [
          TicketStatus.submitted.value,
          TicketStatus.reopenRequested.value,
        ])
        .order('created_at', ascending: true);
    return sortForQueue(rows.map(Ticket.fromMap));
  }

  /// Tickets assigned to the signed-in technician, most recently updated
  /// first.
  Future<List<Ticket>> fetchMyTickets() async {
    final rows = await _client
        .from('tickets')
        .select()
        .eq('assigned_technician_id', currentUserId)
        .order('updated_at', ascending: false);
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

  /// Includes internal notes, which only technicians can read.
  Future<List<TicketMessage>> fetchMessages(String ticketId) async {
    final rows = await _client
        .from('ticket_messages')
        .select()
        .eq('ticket_id', ticketId)
        .order('created_at', ascending: true);
    return rows.map(TicketMessage.fromMap).toList();
  }

  Future<void> sendMessage({
    required String ticketId,
    required String message,
    required bool isInternal,
  }) async {
    await _client.from('ticket_messages').insert({
      'ticket_id': ticketId,
      'sender_id': currentUserId,
      'message': message.trim(),
      'is_internal': isInternal,
    });
  }

  Future<void> claimTicket(String ticketId) async {
    await _client.rpc(
      'assign_ticket_to_self',
      params: {'target_ticket_id': ticketId},
    );
  }

  Future<void> startWork(String ticketId) async {
    await _client.rpc(
      'update_ticket_status',
      params: {
        'target_ticket_id': ticketId,
        'new_status': TicketStatus.inProgress.value,
      },
    );
  }

  Future<void> resolveTicket({
    required String ticketId,
    required String resolutionNotes,
  }) async {
    await _client.rpc(
      'update_ticket_status',
      params: {
        'target_ticket_id': ticketId,
        'new_status': TicketStatus.resolved.value,
        'technician_notes': resolutionNotes.trim(),
      },
    );
  }

  // ---------------------------------------------------------------------
  // People
  // ---------------------------------------------------------------------

  /// Profiles for the given users, keyed by id. Technicians can read all
  /// profiles under the existing RLS policy.
  Future<Map<String, UserProfile>> fetchProfiles(Iterable<String> ids) async {
    final unique = ids.toSet().toList();
    if (unique.isEmpty) return const {};
    final rows = await _client
        .from('profiles')
        .select('id, full_name, email, role, student_id, department')
        .inFilter('id', unique);
    return {
      for (final row in rows) row['id'] as String: UserProfile.fromMap(row),
    };
  }

  // ---------------------------------------------------------------------
  // Appointments
  // ---------------------------------------------------------------------

  /// Pending requests that can still be confirmed (not yet started),
  /// soonest first.
  Future<List<Appointment>> fetchPendingAppointments() async {
    final rows = await _client
        .from('appointments')
        .select()
        .eq('status', AppointmentStatus.pending.value)
        .gt('appointment_date', DateTime.now().toUtc().toIso8601String())
        .order('appointment_date', ascending: true);
    return rows.map(Appointment.fromMap).toList();
  }

  /// Appointments this technician confirmed, including past ones.
  Future<List<Appointment>> fetchMyAppointments() async {
    final rows = await _client
        .from('appointments')
        .select()
        .eq('technician_id', currentUserId)
        .order('appointment_date', ascending: true);
    return rows.map(Appointment.fromMap).toList();
  }

  Future<void> decideAppointment({
    required String appointmentId,
    required bool confirm,
  }) async {
    await _client.rpc(
      'technician_appointment_decision',
      params: {
        'target_appointment_id': appointmentId,
        'decision': confirm
            ? AppointmentStatus.confirmed.value
            : AppointmentStatus.rejected.value,
      },
    );
  }

  Future<void> rescheduleAppointment({
    required String appointmentId,
    required DateTime newDate,
  }) async {
    await _client.rpc(
      'reschedule_appointment',
      params: {
        'target_appointment_id': appointmentId,
        'new_appointment_date': newDate.toUtc().toIso8601String(),
      },
    );
  }

  Future<void> completeAppointment({
    required String appointmentId,
    String? notes,
  }) async {
    final trimmed = notes?.trim();
    await _client.rpc(
      'complete_appointment',
      params: {
        'target_appointment_id': appointmentId,
        'completion_notes':
            (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      },
    );
  }
}

/// Queue order: urgent first, then high, medium, low; oldest first within
/// a priority so nobody waits forever.
List<Ticket> sortForQueue(Iterable<Ticket> tickets) {
  const rank = {
    TicketPriority.urgent: 0,
    TicketPriority.high: 1,
    TicketPriority.medium: 2,
    TicketPriority.low: 3,
  };
  final sorted = tickets.toList()
    ..sort((a, b) {
      final byPriority = rank[a.priority]!.compareTo(rank[b.priority]!);
      if (byPriority != 0) return byPriority;
      return a.createdAt.compareTo(b.createdAt);
    });
  return sorted;
}
