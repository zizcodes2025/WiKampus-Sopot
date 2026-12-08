import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../../../core/formatting.dart';
import '../../../auth/application/auth_scope.dart';
import '../../application/helpdesk_scope.dart';
import '../../domain/appointment.dart';
import '../../domain/ticket.dart';
import '../widgets/common_widgets.dart';
import '../widgets/status_styles.dart';
import '../widgets/ticket_card.dart';

class _DashboardData {
  const _DashboardData({
    required this.tickets,
    required this.unreadNotifications,
    required this.nextAppointment,
  });

  final List<Ticket> tickets;
  final int unreadNotifications;
  final Appointment? nextAppointment;
}

/// Home tab for students and approved staff.
class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  Future<_DashboardData>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<_DashboardData> _load() async {
    final repository = HelpdeskScope.of(context);
    final results = await Future.wait<Object>([
      repository.fetchMyTickets(),
      repository.countUnreadNotifications(),
      repository.fetchMyAppointments(),
    ]);

    final now = DateTime.now();
    final upcoming = (results[2] as List<Appointment>)
        .where((appointment) => appointment.isUpcoming(now))
        .toList()
      ..sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));

    return _DashboardData(
      tickets: results[0] as List<Ticket>,
      unreadNotifications: results[1] as int,
      nextAppointment: upcoming.isEmpty ? null : upcoming.first,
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

  /// Opens [location] on top of the dashboard and refreshes on return.
  Future<void> _open(String location) async {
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
          final unread = snapshot.data?.unreadNotifications ?? 0;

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
                          const Text(
                            'Good day,',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            profile?.displayName ?? 'there',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (profile != null)
                            Text(
                              profile.role.label,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: () => _open(AppRoutes.notifications),
                      icon: Badge(
                        isLabelVisible: unread > 0,
                        label: Text(unread > 99 ? '99+' : '$unread'),
                        child: const Icon(
                          Icons.notifications_outlined,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SupportBanner(onSubmit: () => _open(AppRoutes.newTicket)),
                const SizedBox(height: 24),
                AsyncContent<_DashboardData>(
                  snapshot: snapshot,
                  onRetry: _refresh,
                  builder: (context, data) => _DashboardBody(
                    data: data,
                    onOpen: _open,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SupportBanner extends StatelessWidget {
  const _SupportBanner({required this.onSubmit});

  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Need IT support?',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Report a problem and our technicians will help you.',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onSubmit,
            icon: const Icon(Icons.add),
            label: const Text('Submit a Ticket'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.data, required this.onOpen});

  final _DashboardData data;
  final Future<void> Function(String location) onOpen;

  @override
  Widget build(BuildContext context) {
    final summary = TicketSummary.of(data.tickets);
    final recent = data.tickets.take(3).toList();
    final next = data.nextAppointment;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('My Tickets'),
        const SizedBox(height: 12),
        Row(
          children: [
            _TicketStat(
              title: 'Open',
              count: summary.open,
              color: AppColors.actionBlue,
            ),
            const SizedBox(width: 10),
            _TicketStat(
              title: 'In Progress',
              count: summary.inProgress,
              color: AppColors.warning,
            ),
            const SizedBox(width: 10),
            _TicketStat(
              title: 'Resolved',
              count: summary.done,
              color: AppColors.success,
            ),
          ],
        ),
        if (next != null) ...[
          const SizedBox(height: 24),
          const SectionTitle('Next Appointment'),
          const SizedBox(height: 12),
          SurfaceCard(
            onTap: () => context.go(AppRoutes.appointments),
            child: Row(
              children: [
                const Icon(
                  Icons.event_available_outlined,
                  color: AppColors.actionBlue,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatDateTime(next.appointmentDate),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        next.reason,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(
                  label: next.status.label,
                  color: appointmentStatusColor(next.status),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        SectionTitle(
          'Recent Tickets',
          trailing: data.tickets.isEmpty
              ? null
              : TextButton(
                  onPressed: () => context.go(AppRoutes.myTickets),
                  child: const Text('View all'),
                ),
        ),
        const SizedBox(height: 8),
        if (recent.isEmpty)
          const SurfaceCard(
            child: Text(
              'You have not submitted any tickets yet.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          for (final ticket in recent) ...[
            TicketCard(
              ticket: ticket,
              onTap: () => onOpen(AppRoutes.ticketDetail(ticket.id)),
            ),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 16),
        const SectionTitle('Quick Services'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuickService(
                icon: Icons.calendar_month_outlined,
                title: 'Book Appointment',
                onTap: () => onOpen(AppRoutes.newAppointment),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickService(
                icon: Icons.lightbulb_outline,
                title: 'Self Help',
                onTap: () => context.push(AppRoutes.selfHelp),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TicketStat extends StatelessWidget {
  const _TicketStat({
    required this.title,
    required this.count,
    required this.color,
  });

  final String title;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              count.toString().padLeft(2, '0'),
              style: TextStyle(
                color: color,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickService extends StatelessWidget {
  const _QuickService({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: AppColors.actionBlue, size: 28),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
