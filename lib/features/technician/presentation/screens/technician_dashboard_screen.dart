import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../../../core/formatting.dart';
import '../../../auth/application/auth_scope.dart';
import '../../../student/application/helpdesk_scope.dart';
import '../../../student/domain/appointment.dart';
import '../../../student/domain/ticket.dart';
import '../../../student/presentation/widgets/common_widgets.dart';
import '../../application/technician_scope.dart';

class _DashboardData {
  const _DashboardData({
    required this.queue,
    required this.myTickets,
    required this.pendingAppointments,
    required this.myAppointments,
    required this.unread,
  });

  final List<Ticket> queue;
  final List<Ticket> myTickets;
  final List<Appointment> pendingAppointments;
  final List<Appointment> myAppointments;
  final int unread;
}

/// Technician home: workload at a glance.
class TechnicianDashboardScreen extends StatefulWidget {
  const TechnicianDashboardScreen({super.key});

  @override
  State<TechnicianDashboardScreen> createState() =>
      _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState
    extends State<TechnicianDashboardScreen> {
  Future<_DashboardData>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<_DashboardData> _load() async {
    final repository = TechnicianScope.of(context);
    final helpdesk = HelpdeskScope.of(context);
    final results = await Future.wait<Object>([
      repository.fetchQueue(),
      repository.fetchMyTickets(),
      repository.fetchPendingAppointments(),
      repository.fetchMyAppointments(),
      helpdesk.countUnreadNotifications(),
    ]);
    return _DashboardData(
      queue: results[0] as List<Ticket>,
      myTickets: results[1] as List<Ticket>,
      pendingAppointments: results[2] as List<Appointment>,
      myAppointments: results[3] as List<Appointment>,
      unread: results[4] as int,
    );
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

  Future<void> _push(String location) async {
    await context.push<Object?>(location);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final profile = AuthScope.of(context).profile;

    return SafeArea(
      child: FutureBuilder<_DashboardData>(
        future: _future,
        builder: (context, snapshot) {
          final unread = snapshot.data?.unread ?? 0;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hello, ${profile?.displayName ?? 'Technician'}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Technician Console',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: () => _push(AppRoutes.techNotifications),
                      icon: Badge(
                        isLabelVisible: unread > 0,
                        label: Text(unread > 99 ? '99+' : '$unread'),
                        child: const Icon(Icons.notifications_outlined),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                AsyncContent<_DashboardData>(
                  snapshot: snapshot,
                  onRetry: _refresh,
                  builder: (context, data) => _buildBody(data),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(_DashboardData data) {
    final now = DateTime.now();
    final active = data.myTickets.where((t) => !t.status.isDone).length;
    final urgent = data.queue
        .where((t) => t.priority == TicketPriority.urgent)
        .length;
    final today = data.myAppointments
        .where(
          (a) =>
              a.status == AppointmentStatus.confirmed &&
              DateUtils.isSameDay(a.appointmentDate, now),
        )
        .toList();
    final toComplete = data.myAppointments
        .where(
          (a) =>
              a.status == AppointmentStatus.confirmed &&
              !a.appointmentDate.isAfter(now),
        )
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _StatTile(
              label: 'In queue',
              value: data.queue.length,
              color: AppColors.actionBlue,
              onTap: () => context.go(AppRoutes.techQueue),
            ),
            const SizedBox(width: 10),
            _StatTile(
              label: 'My active',
              value: active,
              color: AppColors.warning,
              onTap: () => context.go(AppRoutes.techWork),
            ),
            const SizedBox(width: 10),
            _StatTile(
              label: 'Requests',
              value: data.pendingAppointments.length,
              color: AppColors.success,
              onTap: () => context.go(AppRoutes.techAppointments),
            ),
          ],
        ),
        if (urgent > 0) ...[
          const SizedBox(height: 14),
          _Alert(
            icon: Icons.priority_high,
            color: AppColors.error,
            text: '$urgent urgent ticket${urgent == 1 ? '' : 's'} '
                'waiting in the queue.',
            onTap: () => context.go(AppRoutes.techQueue),
          ),
        ],
        if (toComplete > 0) ...[
          const SizedBox(height: 10),
          _Alert(
            icon: Icons.task_alt,
            color: AppColors.warning,
            text: '$toComplete appointment${toComplete == 1 ? '' : 's'} '
                'ready to mark as completed.',
            onTap: () => context.go(AppRoutes.techAppointments),
          ),
        ],
        const SizedBox(height: 24),
        const SectionTitle("Today's appointments"),
        const SizedBox(height: 10),
        if (today.isEmpty)
          const Text(
            'No confirmed appointments today.',
            style: TextStyle(color: AppColors.textSecondary),
          )
        else
          for (final appointment in today) ...[
            SurfaceCard(
              onTap: () => context.go(AppRoutes.techAppointments),
              child: Row(
                children: [
                  const Icon(Icons.schedule, color: AppColors.actionBlue),
                  const SizedBox(width: 12),
                  Text(
                    '${formatTime(appointment.appointmentDate)} – '
                    '${formatTime(appointment.endsAt)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      appointment.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Alert extends StatelessWidget {
  const _Alert({
    required this.icon,
    required this.color,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ),
              Icon(Icons.chevron_right, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
