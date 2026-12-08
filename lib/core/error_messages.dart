import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns an exception from Supabase or the network into a message that
/// can be shown to the user. Technical details are never shown.
String friendlyError(Object? error) {
  final text = error.toString();

  if (text.contains('SocketException') ||
      text.contains('Failed host lookup') ||
      text.contains('ClientException') ||
      text.contains('TimeoutException')) {
    return 'No internet connection. Check your connection and try again.';
  }

  if (error is PostgrestException) {
    final message = error.message.trim();

    switch (error.code) {
      // Raised by the workflow functions with a readable message, or by
      // PostgreSQL itself for missing privileges or RLS denials.
      case '42501':
        if (message.isEmpty ||
            message.startsWith('permission denied') ||
            message.startsWith('new row violates')) {
          return 'You do not have permission to do that.';
        }
        return message;

      // RAISE EXCEPTION in the workflow functions, for example
      // "Ticket cannot be reopened. ..."
      case 'P0001':
        return message.isEmpty
            ? 'The request could not be completed.'
            : message;

      case 'PGRST301':
      case 'PGRST303':
        return 'Your session has expired. Sign in again.';
    }

    return 'The request could not be completed. Please try again.';
  }

  if (error is AuthException) return error.message;

  return 'Something went wrong. Please try again.';
}
