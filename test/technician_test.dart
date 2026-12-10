import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wikampus_sopot/features/student/domain/appointment.dart';
import 'package:wikampus_sopot/features/student/domain/ticket.dart';
import 'package:wikampus_sopot/features/technician/data/technician_repository.dart';
import 'package:wikampus_sopot/features/technician/domain/technician_actions.dart';
import 'package:wikampus_sopot/features/technician/presentation/widgets/notes_dialog.dart';

const me = 'tech-me';
const other = 'tech-other';

Ticket ticket({
  String status = 'submitted',
  String? assignee,
  String priority = 'medium',
  String createdAt = '2026-12-08T09:00:00Z',
}) =>
    Ticket.fromMap({
      'id': 't-$status-$priority-$createdAt',
      'ticket_number': 'TKT-1',
      'user_id': 'requester',
      'assigned_technician_id': assignee,
      'title': 'Printer jam',
      'description': 'Paper stuck in tray 2',
      'category': 'printer',
      'priority': priority,
      'status': status,
      'resolution_notes': null,
      'created_at': createdAt,
      'updated_at': createdAt,
    });

Appointment appointment(String status, DateTime date, {String? technician}) =>
    Appointment.fromMap({
      'id': 'a1',
      'user_id': 'requester',
      'technician_id': technician,
      'ticket_id': null,
      'appointment_date': date.toUtc().toIso8601String(),
      'duration_minutes': 30,
      'reason': 'Laptop repair',
      'status': status,
      'notes': null,
      'created_at': '2026-12-01T08:00:00Z',
    });

void main() {
  group('ticket actions', () {
    test('unassigned new and reopen-requested tickets can be claimed', () {
      expect(ticketActionFor(ticket(), me), TicketAction.claim);
      expect(
        ticketActionFor(ticket(status: 'reopen_requested'), me),
        TicketAction.claim,
      );
    });

    test('my assigned ticket can be started, then resolved', () {
      expect(
        ticketActionFor(ticket(status: 'assigned', assignee: me), me),
        TicketAction.start,
      );
      expect(
        ticketActionFor(ticket(status: 'in_progress', assignee: me), me),
        TicketAction.resolve,
      );
    });

    test("another technician's ticket offers no action", () {
      for (final status in ['assigned', 'in_progress', 'resolved']) {
        expect(
          ticketActionFor(ticket(status: status, assignee: other), me),
          TicketAction.none,
          reason: status,
        );
      }
    });

    test('finished tickets offer no action', () {
      expect(
        ticketActionFor(ticket(status: 'resolved', assignee: me), me),
        TicketAction.none,
      );
      expect(
        ticketActionFor(ticket(status: 'closed', assignee: me), me),
        TicketAction.none,
      );
    });
  });

  group('appointment actions', () {
    final now = DateTime(2026, 12, 8, 12);
    final later = now.add(const Duration(hours: 3));
    final earlier = now.subtract(const Duration(hours: 1));

    test('only future pending requests can be decided', () {
      expect(canDecideAppointment(appointment('pending', later), now), isTrue);
      expect(
        canDecideAppointment(appointment('pending', earlier), now),
        isFalse,
      );
      expect(
        canDecideAppointment(appointment('confirmed', later), now),
        isFalse,
      );
    });

    test('only my confirmed appointments can be rescheduled', () {
      expect(
        canRescheduleAppointment(
          appointment('confirmed', later, technician: me),
          me,
        ),
        isTrue,
      );
      expect(
        canRescheduleAppointment(
          appointment('confirmed', later, technician: other),
          me,
        ),
        isFalse,
      );
      expect(
        canRescheduleAppointment(
          appointment('completed', later, technician: me),
          me,
        ),
        isFalse,
      );
    });

    test('only my started confirmed appointments can be completed', () {
      expect(
        canCompleteAppointment(
          appointment('confirmed', earlier, technician: me),
          me,
          now,
        ),
        isTrue,
      );
      expect(
        canCompleteAppointment(
          appointment('confirmed', later, technician: me),
          me,
          now,
        ),
        isFalse,
      );
      expect(
        canCompleteAppointment(
          appointment('confirmed', earlier, technician: other),
          me,
          now,
        ),
        isFalse,
      );
    });
  });

  test('queue puts urgent first, then oldest first', () {
    final sorted = sortForQueue([
      ticket(priority: 'low', createdAt: '2026-12-01T08:00:00Z'),
      ticket(priority: 'urgent', createdAt: '2026-12-08T08:00:00Z'),
      ticket(priority: 'high', createdAt: '2026-12-07T08:00:00Z'),
      ticket(priority: 'urgent', createdAt: '2026-12-05T08:00:00Z'),
    ]);
    expect(
      sorted.map((t) => '${t.priority.value} ${t.createdAt.toUtc().day}'),
      ['urgent 5', 'urgent 8', 'high 7', 'low 1'],
    );
  });

  group('resolution notes', () {
    test('validator', () {
      expect(validateResolutionNotes(''), isNotNull);
      expect(validateResolutionNotes('  done  '), isNotNull);
      expect(validateResolutionNotes('Replaced the toner cartridge'), isNull);
      expect(validateResolutionNotes('x' * 2001), isNotNull);
    });

    Future<String?> openDialog(
      WidgetTester tester, {
      required bool required,
      String? input,
    }) async {
      String? result = 'not closed';
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<String>(
                  context: context,
                  builder: (_) => NotesDialog(
                    title: 'Resolve ticket',
                    message: 'Explain what you did.',
                    confirmLabel: 'Resolve',
                    required: required,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      if (input != null) {
        await tester.enterText(find.byType(TextFormField), input);
      }
      await tester.tap(find.text('Resolve'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('resolve dialog will not close without notes', (tester) async {
      final result = await openDialog(tester, required: true);
      expect(result, 'not closed');
      expect(
        find.text('Please describe what you did to fix it'),
        findsOneWidget,
      );
    });

    testWidgets('resolve dialog returns trimmed notes', (tester) async {
      final result = await openDialog(
        tester,
        required: true,
        input: '  Replaced the toner cartridge  ',
      );
      expect(result, 'Replaced the toner cartridge');
    });

    testWidgets('optional notes may be left empty', (tester) async {
      final result = await openDialog(tester, required: false);
      expect(result, '');
    });
  });
}
