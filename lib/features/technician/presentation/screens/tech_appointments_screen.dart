import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../../../core/formatting.dart';
import '../../../auth/domain/user_profile.dart';
import '../../../student/domain/appointment.dart';
import '../../../student/domain/form_validators.dart';
import '../../../student/presentation/widgets/common_widgets.dart';
import '../../../student/presentation/widgets/status_styles.dart';
import '../../application/technician_scope.dart';
import '../../domain/technician_actions.dart';
import '../widgets/notes_dialog.dart';

class _Data {
  const _Data(this.pending, this.mine, this.requesters);

  final List<Appointment> pending;
  final List<Appointment> mine;
  final Map<String, UserProfile> requesters;
}

/// Appointment requests to confirm or decline, and the technician's own
/// schedule with reschedule and complete actions.
class TechAppointmentsScreen extends StatefulWidget {
  const TechAppointmentsScreen({super.key});

  @override
  State<TechAppointmentsScreen> createState() =>
      _TechAppointmentsScreenState();
}

class _TechAppointmentsScreenState extends State<TechAppointmentsScreen> {
  Future<_Data>? _future;
  String? _busyId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<_Data> _load() async {
    final repository = TechnicianScope.of(context);
    final results = await Future.wait([
      repository.fetchPendingAppointments(),
      repository.fetchMyAppointments(),
    ]);
    final requesters = await repository.fetchProfiles([
      for (final list in results)
        for (final appointment in list) appointment.userId,
    ]);
    return _Data(results[0], results[1], requesters);
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _future = future);
    try {
      await future;
    } catch (_) {
      // Shown by the error view.
    }
  }

  Future<void> _run(
    Appointment appointment,
    Future<void> Function() step,
    String success,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyId = appointment.id);
    try {
      await step();
      showAppSnackBar(messenger, success);
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
        await _refresh();
      }
    }
  }

  Future<void> _confirm(Appointment appointment) {
    final repository = TechnicianScope.of(context);
    return _run(
      appointment,
      () => repository.decideAppointment(
        appointmentId: appointment.id,
        confirm: true,
      ),
      'Appointment confirmed. The requester has been notified.',
    );
  }

  Future<void> _decline(Appointment appointment) async {
    final repository = TechnicianScope.of(context);
    final confirmed = await confirmAction(
      context,
      title: 'Decline this request?',
      message: 'The requester will be told it was declined and can book '
          'another time.',
      confirmLabel: 'Decline',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _run(
      appointment,
      () => repository.decideAppointment(
        appointmentId: appointment.id,
        confirm: false,
      ),
      'Request declined.',
    );
  }

  Future<void> _reschedule(Appointment appointment) async {
    final repository = TechnicianScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final current = appointment.appointmentDate;
    final today = DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: current.isAfter(today) ? current : today,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 90)),
      helpText: 'New day',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: 'New time',
    );
    if (time == null || !mounted) return;

    final newDate =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    final problem = validateAppointmentTime(newDate);
    if (problem != null) {
      showAppSnackBar(messenger, problem, isError: true);
      return;
    }

    await _run(
      appointment,
      () => repository.rescheduleAppointment(
        appointmentId: appointment.id,
        newDate: newDate,
      ),
      'Moved to ${formatDateTime(newDate)}.',
    );
  }

  Future<void> _complete(Appointment appointment) async {
    final repository = TechnicianScope.of(context);
    final notes = await showDialog<String>(
      context: context,
      builder: (_) => const NotesDialog(
        title: 'Complete appointment',
        message: 'Optional: add a short note about what was done.',
        confirmLabel: 'Mark completed',
        hintText: 'Notes (optional)',
        required: false,
      ),
    );
    if (notes == null || !mounted) return;
    await _run(
      appointment,
      () => repository.completeAppointment(
        appointmentId: appointment.id,
        notes: notes,
      ),
      'Appointment completed.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      body: FutureBuilder<_Data>(
        future: _future,
        builder: (context, snapshot) => RefreshIndicator(
          onRefresh: _refresh,
          child: AsyncContent<_Data>(
            snapshot: snapshot,
            onRetry: _refresh,
            scrollable: true,
            builder: (context, data) => _buildList(data),
          ),
        ),
      ),
    );
  }

  Widget _buildList(_Data data) {
    final now = DateTime.now();
    final myId = TechnicianScope.of(context).currentUserId;

    final requests =
        data.pending.where((a) => canDecideAppointment(a, now)).toList();
    final toComplete = data.mine
        .where((a) => canCompleteAppointment(a, myId, now))
        .toList();
    final upcoming = data.mine
        .where(
          (a) =>
              a.status == AppointmentStatus.confirmed &&
              a.appointmentDate.isAfter(now),
        )
        .toList();
    final history = data.mine
        .where((a) => a.status != AppointmentStatus.confirmed)
        .toList()
        .reversed
        .toList();

    if (requests.isEmpty &&
        toComplete.isEmpty &&
        upcoming.isEmpty &&
        history.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          EmptyView(
            icon: Icons.event_outlined,
            title: 'No appointments',
            message: 'Requests from students and staff will appear here.',
          ),
        ],
      );
    }

    Widget card(Appointment a, List<Widget> actions) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _AppointmentCard(
            appointment: a,
            requester: data.requesters[a.userId],
            busy: _busyId == a.id,
            actions: _busyId == null ? actions : const [],
          ),
        );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        SectionTitle('Requests', trailing: _count(requests.length)),
        const SizedBox(height: 10),
        if (requests.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'No pending requests.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        for (final a in requests)
          card(a, [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: () => _decline(a),
              child: const Text('Decline'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => _confirm(a),
              child: const Text('Confirm'),
            ),
          ]),
        if (toComplete.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionTitle('Ready to complete', trailing: _count(toComplete.length)),
          const SizedBox(height: 10),
          for (final a in toComplete)
            card(a, [
              FilledButton.icon(
                onPressed: () => _complete(a),
                icon: const Icon(Icons.task_alt),
                label: const Text('Complete'),
              ),
            ]),
        ],
        const SizedBox(height: 14),
        SectionTitle('My upcoming', trailing: _count(upcoming.length)),
        const SizedBox(height: 10),
        if (upcoming.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'Nothing confirmed yet.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        for (final a in upcoming)
          card(a, [
            if (canRescheduleAppointment(a, myId))
              TextButton.icon(
                onPressed: () => _reschedule(a),
                icon: const Icon(Icons.edit_calendar_outlined),
                label: const Text('Reschedule'),
              ),
          ]),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 14),
          const SectionTitle('History'),
          const SizedBox(height: 10),
          for (final a in history) card(a, const []),
        ],
      ],
    );
  }

  Widget _count(int value) => Text(
        '$value',
        style: const TextStyle(color: AppColors.textSecondary),
      );
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.requester,
    required this.busy,
    required this.actions,
  });

  final Appointment appointment;
  final UserProfile? requester;
  final bool busy;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final date = appointment.appointmentDate;
    final notes = appointment.notes?.trim();
    final name = requester?.fullName.trim();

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
                      '${formatRelativeDay(date)}, ${formatTime(date)} – '
                      '${formatTime(appointment.endsAt)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (name == null || name.isEmpty) ? 'Requester' : name,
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
          const SizedBox(height: 10),
          Text(
            appointment.reason,
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          if (appointment.ticketId != null) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () => context.push(
                AppRoutes.techTicketDetail(appointment.ticketId!),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      size: 16,
                      color: AppColors.actionBlue,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'View linked ticket',
                      style: TextStyle(color: AppColors.actionBlue),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (notes != null && notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Notes: $notes',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          if (busy)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: LinearProgressIndicator(),
            )
          else if (actions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
          ],
        ],
      ),
    );
  }
}
