import 'package:flutter/material.dart';

import '../../../../core/app_colors.dart';
import '../../domain/appointment.dart';
import '../../domain/ticket.dart';

Color ticketStatusColor(TicketStatus status) {
  return switch (status) {
    TicketStatus.submitted || TicketStatus.assigned => AppColors.actionBlue,
    TicketStatus.inProgress => AppColors.warning,
    TicketStatus.reopenRequested => AppColors.warning,
    TicketStatus.resolved => AppColors.success,
    TicketStatus.closed || TicketStatus.unknown => AppColors.textSecondary,
  };
}

Color appointmentStatusColor(AppointmentStatus status) {
  return switch (status) {
    AppointmentStatus.pending => AppColors.warning,
    AppointmentStatus.confirmed => AppColors.actionBlue,
    AppointmentStatus.completed => AppColors.success,
    AppointmentStatus.rejected => AppColors.error,
    AppointmentStatus.cancelled ||
    AppointmentStatus.unknown =>
      AppColors.textSecondary,
  };
}

Color priorityColor(TicketPriority priority) {
  return switch (priority) {
    TicketPriority.low => AppColors.textSecondary,
    TicketPriority.medium => AppColors.actionBlue,
    TicketPriority.high => AppColors.warning,
    TicketPriority.urgent => AppColors.error,
  };
}

IconData categoryIcon(TicketCategory category) {
  return switch (category) {
    TicketCategory.network => Icons.wifi,
    TicketCategory.hardware => Icons.computer_outlined,
    TicketCategory.software => Icons.apps_outlined,
    TicketCategory.account => Icons.lock_person_outlined,
    TicketCategory.printer => Icons.print_outlined,
    TicketCategory.other => Icons.help_outline,
  };
}
