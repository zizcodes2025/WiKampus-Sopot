import '../../student/domain/appointment.dart';
import '../../student/domain/ticket.dart';

/// The next workflow step a technician can take on a ticket. Mirrors the
/// rules in `assign_ticket_to_self()` and `update_ticket_status()`; the
/// database still makes the final decision.
enum TicketAction { claim, start, resolve, none }

TicketAction ticketActionFor(Ticket ticket, String technicianId) {
  final unassigned = ticket.assignedTechnicianId == null;
  final mine = ticket.assignedTechnicianId == technicianId;

  if (unassigned &&
      (ticket.status == TicketStatus.submitted ||
          ticket.status == TicketStatus.reopenRequested)) {
    return TicketAction.claim;
  }
  if (mine && ticket.status == TicketStatus.assigned) {
    return TicketAction.start;
  }
  if (mine && ticket.status == TicketStatus.inProgress) {
    return TicketAction.resolve;
  }
  return TicketAction.none;
}

/// Matches `technician_appointment_decision()`: pending and not started.
bool canDecideAppointment(Appointment appointment, DateTime now) =>
    appointment.status == AppointmentStatus.pending &&
    appointment.appointmentDate.isAfter(now);

/// Matches `reschedule_appointment()`: own and confirmed.
bool canRescheduleAppointment(
  Appointment appointment,
  String technicianId,
) =>
    appointment.technicianId == technicianId &&
    appointment.status == AppointmentStatus.confirmed;

/// Matches `complete_appointment()`: own, confirmed and already started.
bool canCompleteAppointment(
  Appointment appointment,
  String technicianId,
  DateTime now,
) =>
    appointment.technicianId == technicianId &&
    appointment.status == AppointmentStatus.confirmed &&
    !appointment.appointmentDate.isAfter(now);
