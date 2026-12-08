/// Validators for the requester forms. The database has the final say;
/// these give quick, friendly feedback before anything is sent.
library;

String? validateTicketTitle(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Please enter a short title';
  if (text.length < 5) return 'The title must be at least 5 characters';
  if (text.length > 120) return 'The title must be 120 characters or fewer';
  return null;
}

String? validateTicketDescription(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Please describe the problem';
  if (text.length < 10) {
    return 'Please add a little more detail (at least 10 characters)';
  }
  if (text.length > 2000) {
    return 'The description must be 2000 characters or fewer';
  }
  return null;
}

String? validateAppointmentReason(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Please say what you need help with';
  if (text.length < 5) return 'The reason must be at least 5 characters';
  if (text.length > 500) return 'The reason must be 500 characters or fewer';
  return null;
}

/// Appointments must start at least this far in the future. The database
/// only requires a future time; the margin avoids a booking failing
/// because it was a few seconds late.
const appointmentMinimumNotice = Duration(minutes: 30);

String? validateAppointmentTime(DateTime? value, {DateTime? now}) {
  if (value == null) return 'Please choose a date and time';
  final earliest = (now ?? DateTime.now()).add(appointmentMinimumNotice);
  if (value.isBefore(earliest)) {
    return 'Choose a time at least 30 minutes from now';
  }
  return null;
}

String? validateFullName(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Please enter your full name';
  if (text.length > 100) return 'The name must be 100 characters or fewer';
  return null;
}
