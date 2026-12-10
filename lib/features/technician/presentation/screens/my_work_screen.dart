import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../../auth/domain/user_profile.dart';
import '../../../student/domain/ticket.dart';
import '../../../student/presentation/widgets/common_widgets.dart';
import '../../application/technician_scope.dart';
import '../widgets/tech_ticket_card.dart';

class _WorkData {
  const _WorkData(this.tickets, this.requesters);

  final List<Ticket> tickets;
  final Map<String, UserProfile> requesters;
}

/// Tickets assigned to the signed-in technician, grouped by stage.
class MyWorkScreen extends StatefulWidget {
  const MyWorkScreen({super.key});

  @override
  State<MyWorkScreen> createState() => _MyWorkScreenState();
}

class _MyWorkScreenState extends State<MyWorkScreen> {
  Future<_WorkData>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<_WorkData> _load() async {
    final repository = TechnicianScope.of(context);
    final tickets = await repository.fetchMyTickets();
    final requesters =
        await repository.fetchProfiles(tickets.map((t) => t.userId));
    return _WorkData(tickets, requesters);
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

  Future<void> _open(Ticket ticket) async {
    await context.push<Object?>(AppRoutes.techTicketDetail(ticket.id));
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Work')),
      body: FutureBuilder<_WorkData>(
        future: _future,
        builder: (context, snapshot) => RefreshIndicator(
          onRefresh: _refresh,
          child: AsyncContent<_WorkData>(
            snapshot: snapshot,
            onRetry: _refresh,
            scrollable: true,
            builder: (context, data) => _buildList(data),
          ),
        ),
      ),
    );
  }

  Widget _buildList(_WorkData data) {
    if (data.tickets.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          EmptyView(
            icon: Icons.build_outlined,
            title: 'Nothing assigned to you',
            message: 'Claim a ticket from the Queue to start working on it.',
          ),
        ],
      );
    }

    final sections = <(String, String, List<Ticket>)>[
      (
        'To start',
        'Claimed but not started yet.',
        data.tickets
            .where((t) => t.status == TicketStatus.assigned)
            .toList(),
      ),
      (
        'In progress',
        'Resolve these with notes when fixed.',
        data.tickets
            .where((t) => t.status == TicketStatus.inProgress)
            .toList(),
      ),
      (
        'Resolved',
        'Finished tickets. The requester can still ask for a reopen.',
        data.tickets.where((t) => t.status.isDone).toList(),
      ),
    ];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        for (final (title, hint, tickets) in sections)
          if (tickets.isNotEmpty) ...[
            SectionTitle(
              title,
              trailing: Text(
                '${tickets.length}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hint,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            for (final ticket in tickets) ...[
              TechTicketCard(
                ticket: ticket,
                requesterName: data.requesters[ticket.userId]?.fullName,
                onTap: () => _open(ticket),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}
