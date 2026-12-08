import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../../../core/formatting.dart';
import '../../application/helpdesk_scope.dart';
import '../../domain/appointment.dart';
import '../widgets/common_widgets.dart';
import '../widgets/status_styles.dart';

/// Appointments tab: upcoming bookings first, then past and cancelled ones.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  Future<List<Appointment>>? _future;
  String? _cancellingId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= HelpdeskScope.of(context).fetchMyAppointments();
  }

  Future<void> _refresh() async {
    final future = HelpdeskScope.of(context).fetchMyAppointments();
    setState(() => _future = future);
    try {
      await future;
    } catch (_) {
      // Shown by the error view.
    }
  }

  Future<void> _book() async {
    await context.push<Object?>(AppRoutes.newAppointment);
    if (mounted) await _refresh();
  }

  Future<void> _cancel(Appointment appointment) async {
    final repository = HelpdeskScope.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await confirmAction(
      context,
      title: 'Cancel this appointment?',
      message: '${formatDate(appointment.appointmentDate)} at '
          '${formatTime(appointment.appointmentDate)}. '
          'You can book a new one at any time.',
      confirmLabel: 'Cancel appointment',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _cancellingId = appointment.id);
    try {
      await repository.cancelAppointment(appointment.id);
      showAppSnackBar(messenger, 'Appointment cancelled.');
      if (mounted) await _refresh();
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    } finally {
      if (mounted) setState(() => _cancellingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _book,
        icon: const Icon(Icons.event_available),
        label: const Text('Book'),
      ),
      body: FutureBuilder<List<Appointment>>(
        future: _future,
        builder: (context, snapshot) => RefreshIndicator(
          onRefresh: _refresh,
          child: AsyncContent<List<Appointment>>(
            snapshot: snapshot,
            onRetry: _refresh,
            scrollable: true,
            builder: (context, appointments) => _buildList(appointments),
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<Appointment> appointments) {
    if (appointments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          EmptyView(
            icon: Icons.event_outlined,
            title: 'No appointments yet',
            message: 'Book a time to meet a technician in person.',
          ),
        ],
      );
    }

    final now = DateTime.now();
    // Loaded newest first; show the soonest upcoming one at the top.
    final upcoming = appointments.where((a) => a.isUpcoming(now)).toList()
      ..sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));
    final past = appointments.where((a) => !a.isUpcoming(now)).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        const SectionTitle('Upcoming'),
        const SizedBox(height: 12),
        if (upcoming.isEmpty)
          const Text(
            'Nothing booked. Tap "Book" to request a time.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        for (final appointment in upcoming) ...[
          _AppointmentCard(
            appointment: appointment,
            isCancelling: _cancellingId == appointment.id,
            onCancel: _cancellingId == null
                ? () => _cancel(appointment)
                : null,
          ),
          const SizedBox(height: 10),
        ],
        if (past.isNotEmpty) ...[
          const SizedBox(height: 16),
          const SectionTitle('Past & cancelled'),
          const SizedBox(height: 12),
          for (final appointment in past) ...[
            _AppointmentCard(appointment: appointment),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    this.onCancel,
    this.isCancelling = false,
  });

  final Appointment appointment;
  final VoidCallback? onCancel;
  final bool isCancelling;

  @override
  Widget build(BuildContext context) {
    final date = appointment.appointmentDate;
    final notes = appointment.notes?.trim();
    final cancellable = appointment.isCancellable(DateTime.now());

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.lightBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                      '${date.day}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      formatMonth(date),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatRelativeDay(date),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatTime(date)} – ${formatTime(appointment.endsAt)}',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              StatusChip(
                label: appointment.status.label,
                color: appointmentStatusColor(appointment.status),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            appointment.reason,
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          if (appointment.ticketId != null) ...[
            const SizedBox(height: 6),
            const Row(
              children: [
                Icon(
                  Icons.confirmation_number_outlined,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                SizedBox(width: 6),
                Text(
                  'Linked to one of your tickets',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ],
          if (notes != null && notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Note from IT Support: $notes',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          if (cancellable && (onCancel != null || isCancelling)) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                onPressed: isCancelling ? null : onCancel,
                icon: isCancelling
                    ? const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.close),
                label: const Text('Cancel'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
