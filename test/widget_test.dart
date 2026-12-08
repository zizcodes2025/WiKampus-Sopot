import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wikampus_sopot/app/configuration_error_app.dart';
import 'package:wikampus_sopot/features/auth/presentation/screens/login_screen.dart';

void main() {
  testWidgets('configuration error screen shows the message', (tester) async {
    await tester.pumpWidget(
      const ConfigurationErrorApp(message: 'Supabase settings are missing.'),
    );

    expect(find.text('App configuration error'), findsOneWidget);
    expect(find.text('Supabase settings are missing.'), findsOneWidget);
  });

  testWidgets('login validates empty fields before contacting Supabase',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pump();

    expect(find.text('Please enter your email address'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
  });

  testWidgets('login rejects a malformed email', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
    await tester.enterText(find.byType(TextFormField).last, 'password123');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pump();

    expect(find.text('Please enter a valid email address'), findsOneWidget);
  });
}
