import 'package:flutter_test/flutter_test.dart';
import 'package:wikampus_sopot/core/formatting.dart';
import 'package:wikampus_sopot/features/student/domain/app_notification.dart';
import 'package:wikampus_sopot/features/student/domain/appointment.dart';
import 'package:wikampus_sopot/features/student/domain/form_validators.dart';
import 'package:wikampus_sopot/features/student/domain/ticket.dart';
import 'package:wikampus_sopot/features/student/domain/ticket_message.dart';

Map<String, dynamic> ticketRow({String status = 'submitted'}) => {
      'id': 't1',
      'ticket_number': 'TKT-000123',
      'user_id': 'u1',
      'assigned_technician_id': null,
      'title': 'Wi-Fi down',
      'description': 'No connection in the library',
      'category': 'network',
      'priority': 'high',
      'status': status,
      'resolution_notes': null,
      'created_at': '2026-12-08T09:30:00+00:00',
      'updated_at': '2026-12-08T10:00:00+00:00',
    };

Ticket ticketWith(String status) => Ticket.fromMap(ticketRow(status: status));

void main() {
  group('Ticket', () {
    test('parses a database row', () {
      final ticket = Ticket.fromMap(ticketRow());
      expect(ticket.ticketNumber, 'TKT-000123');
      expect(ticket.category, TicketCategory.network);
      expect(ticket.priority, TicketPriority.high);
      expect(ticket.status, TicketStatus.submitted);
      expect(ticket.hasTechnician, isFalse);
      expect(ticket.createdAt.toUtc(), DateTime.utc(2026, 12, 8, 9, 30));
    });

    test('unexpected values fall back safely', () {
      final ticket = Ticket.fromMap({
        ...ticketRow(status: 'something_new'),
        'category': 'mystery',
        'priority': null,
      });
      expect(ticket.status, TicketStatus.unknown);
      expect(ticket.category, TicketCategory.other);
      expect(ticket.priority, TicketPriority.medium);
    });

    test('only resolved tickets can be reopened', () {
      for (final status in TicketStatus.values) {
        if (status == TicketStatus.unknown) continue;
        expect(
          ticketWith(status.value).canRequestReopen,
          status == TicketStatus.resolved,
          reason: status.value,
        );
      }
    });

    test('closed tickets do not accept messages', () {
      expect(ticketWith('closed').acceptsMessages, isFalse);
      expect(ticketWith('resolved').acceptsMessages, isTrue);
      expect(ticketWith('in_progress').acceptsMessages, isTrue);
    });

    test('summary counts open, in progress and done', () {
      final summary = TicketSummary.of([
        ticketWith('submitted'),
        ticketWith('assigned'),
        ticketWith('reopen_requested'),
        ticketWith('in_progress'),
        ticketWith('resolved'),
        ticketWith('closed'),
      ]);
      expect(summary.open, 3);
      expect(summary.inProgress, 1);
      expect(summary.done, 2);
    });
  });

  group('Appointment', () {
    final now = DateTime(2026, 12, 8, 12);

    Appointment appointment(String status, DateTime date) =>
        Appointment.fromMap({
          'id': 'a1',
          'user_id': 'u1',
          'technician_id': null,
          'ticket_id': null,
          'appointment_date': date.toUtc().toIso8601String(),
          'duration_minutes': 45,
          'reason': 'Laptop repair',
          'status': status,
          'notes': null,
          'created_at': '2026-12-01T08:00:00Z',
        });

    test('parses a database row', () {
      final a = appointment('pending', now.add(const Duration(days: 1)));
      expect(a.status, AppointmentStatus.pending);
      expect(a.durationMinutes, 45);
      expect(a.endsAt.difference(a.appointmentDate).inMinutes, 45);
    });

    test('only future pending or confirmed bookings can be cancelled', () {
      final future = now.add(const Duration(hours: 2));
      final past = now.subtract(const Duration(hours: 2));
      expect(appointment('pending', future).isCancellable(now), isTrue);
      expect(appointment('confirmed', future).isCancellable(now), isTrue);
      expect(appointment('confirmed', past).isCancellable(now), isFalse);
      expect(appointment('cancelled', future).isCancellable(now), isFalse);
      expect(appointment('rejected', future).isCancellable(now), isFalse);
      expect(appointment('completed', past).isCancellable(now), isFalse);
    });
  });

  test('AppNotification read state', () {
    final unread = AppNotification.fromMap({
      'id': 'n1',
      'title': 'Ticket updated',
      'message': 'Your ticket is in progress',
      'type': 'ticket_status',
      'ticket_id': 't1',
      'appointment_id': null,
      'read_at': null,
      'created_at': '2026-12-08T09:30:00Z',
    });
    expect(unread.isRead, isFalse);
    expect(unread.ticketId, 't1');
  });

  test('TicketMessage parses a row', () {
    final message = TicketMessage.fromMap({
      'id': 'm1',
      'ticket_id': 't1',
      'sender_id': 'u1',
      'message': 'Still broken',
      'is_internal': false,
      'created_at': '2026-12-08T09:30:00Z',
    });
    expect(message.message, 'Still broken');
    expect(message.isInternal, isFalse);
  });

  group('validators', () {
    test('ticket title', () {
      expect(validateTicketTitle(''), isNotNull);
      expect(validateTicketTitle('  ab  '), isNotNull);
      expect(validateTicketTitle('Wi-Fi down'), isNull);
      expect(validateTicketTitle('x' * 121), isNotNull);
    });

    test('ticket description', () {
      expect(validateTicketDescription(null), isNotNull);
      expect(validateTicketDescription('too short'), isNotNull);
      expect(validateTicketDescription('No connection since 9am'), isNull);
      expect(validateTicketDescription('x' * 2001), isNotNull);
    });

    test('appointment reason', () {
      expect(validateAppointmentReason(''), isNotNull);
      expect(validateAppointmentReason('Fix my laptop'), isNull);
      expect(validateAppointmentReason('x' * 501), isNotNull);
    });

    test('appointment time needs 30 minutes notice', () {
      final now = DateTime(2026, 12, 8, 12);
      expect(validateAppointmentTime(null, now: now), isNotNull);
      expect(
        validateAppointmentTime(now.add(const Duration(minutes: 10)), now: now),
        isNotNull,
      );
      expect(
        validateAppointmentTime(now.subtract(const Duration(days: 1)),
            now: now),
        isNotNull,
      );
      expect(
        validateAppointmentTime(now.add(const Duration(minutes: 30)), now: now),
        isNull,
      );
    });

    test('full name', () {
      expect(validateFullName('   '), isNotNull);
      expect(validateFullName('Aminata Conteh'), isNull);
      expect(validateFullName('x' * 101), isNotNull);
    });
  });

  group('formatting', () {
    final date = DateTime(2026, 12, 8, 14, 5);

    test('dates and times', () {
      expect(formatDate(date), 'Tue 8 Dec 2026');
      expect(formatTime(date), '14:05');
      expect(formatDateTime(date), 'Tue 8 Dec 2026, 14:05');
      expect(formatMonth(date), 'Dec');
    });

    test('relative days', () {
      final now = DateTime(2026, 12, 8, 9);
      expect(formatRelativeDay(date, now: now), 'Today');
      expect(
        formatRelativeDay(DateTime(2026, 12, 7, 23), now: now),
        'Yesterday',
      );
      expect(formatRelativeDay(DateTime(2026, 12, 9), now: now), 'Tomorrow');
      expect(formatRelativeDay(DateTime(2026, 12, 5), now: now), '3 days ago');
      expect(formatRelativeDay(DateTime(2026, 11, 1), now: now), '1 Nov 2026');
    });
  });
}
