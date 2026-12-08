import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wikampus_sopot/features/student/presentation/screens/new_ticket_screen.dart';

void main() {
  testWidgets('empty ticket form shows validation messages', (tester) async {
    // Tall surface so every field is laid out without scrolling.
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: NewTicketScreen()));

    await tester.tap(find.text('Submit Ticket'));
    await tester.pump();

    expect(find.text('Please enter a short title'), findsOneWidget);
    expect(find.text('Please choose a category'), findsOneWidget);
    expect(find.text('Please describe the problem'), findsOneWidget);
  });

  testWidgets('too-short input is rejected before sending', (tester) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: NewTicketScreen()));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'abc');
    await tester.enterText(fields.at(1), 'short');
    await tester.tap(find.text('Submit Ticket'));
    await tester.pump();

    expect(
      find.text('The title must be at least 5 characters'),
      findsOneWidget,
    );
    expect(
      find.text('Please add a little more detail (at least 10 characters)'),
      findsOneWidget,
    );
  });
}
