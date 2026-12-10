import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../../auth/domain/user_profile.dart';
import '../../../student/domain/ticket.dart';
import '../../../student/presentation/widgets/common_widgets.dart';
import '../../application/technician_scope.dart';
import '../widgets/tech_ticket_card.dart';

class _QueueData {
  const _QueueData(this.tickets, this.requesters);

  final List<Ticket> tickets;
  final Map<String, UserProfile> requesters;
}

/// Unassigned tickets waiting for a technician, urgent first.
class TicketQueueScreen extends StatefulWidget {
  const TicketQueueScreen({super.key});

  @override
  State<TicketQueueScreen> createState() => _TicketQueueScreenState();
}

const _allCategories = 'all';

class _TicketQueueScreenState extends State<TicketQueueScreen> {
  Future<_QueueData>? _future;
  TicketPriority? _priority;
  TicketCategory? _category;
  String? _claimingId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<_QueueData> _load() async {
    final repository = TechnicianScope.of(context);
    final tickets = await repository.fetchQueue();
    final requesters =
        await repository.fetchProfiles(tickets.map((t) => t.userId));
    return _QueueData(tickets, requesters);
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

  Future<void> _claim(Ticket ticket) async {
    final repository = TechnicianScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    setState(() => _claimingId = ticket.id);
    try {
      await repository.claimTicket(ticket.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text('${ticket.ticketNumber} is now assigned to you.'),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () =>
                router.push(AppRoutes.techTicketDetail(ticket.id)),
          ),
        ),
      );
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    } finally {
      if (mounted) {
        setState(() => _claimingId = null);
        await _refresh();
      }
    }
  }

  bool _matches(Ticket ticket) =>
      (_priority == null || ticket.priority == _priority) &&
      (_category == null || ticket.category == _category);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ticket Queue'),
        actions: [
          // A null menu value counts as "cancelled", so "All" uses a
          // sentinel string and categories use their database value.
          PopupMenuButton<String>(
            tooltip: 'Filter by category',
            icon: Icon(
              _category == null ? Icons.filter_list : Icons.filter_list_alt,
            ),
            onSelected: (value) => setState(
              () => _category = value == _allCategories
                  ? null
                  : TicketCategory.fromDatabase(value),
            ),
            itemBuilder: (_) => [
              CheckedPopupMenuItem<String>(
                value: _allCategories,
                checked: _category == null,
                child: const Text('All categories'),
              ),
              for (final category in TicketCategory.values)
                CheckedPopupMenuItem<String>(
                  value: category.value,
                  checked: _category == category,
                  child: Text(category.label),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _priority == null,
                  onSelected: (_) => setState(() => _priority = null),
                ),
                for (final priority in TicketPriority.values.reversed) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(priority.label),
                    selected: _priority == priority,
                    onSelected: (_) => setState(() => _priority = priority),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<_QueueData>(
              future: _future,
              builder: (context, snapshot) => RefreshIndicator(
                onRefresh: _refresh,
                child: AsyncContent<_QueueData>(
                  snapshot: snapshot,
                  onRetry: _refresh,
                  scrollable: true,
                  builder: (context, data) => _buildList(data),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(_QueueData data) {
    final visible = data.tickets.where(_matches).toList();

    if (visible.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmptyView(
            icon: Icons.inbox_outlined,
            title: data.tickets.isEmpty
                ? 'The queue is empty'
                : 'No tickets match these filters',
            message: data.tickets.isEmpty
                ? 'New tickets and reopen requests will appear here.'
                : null,
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: visible.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            '${visible.length} waiting',
            style: const TextStyle(color: AppColors.textSecondary),
          );
        }
        final ticket = visible[index - 1];
        final claiming = _claimingId == ticket.id;
        return TechTicketCard(
          ticket: ticket,
          requesterName: data.requesters[ticket.userId]?.fullName,
          onTap: () => _open(ticket),
          action: FilledButton.icon(
            onPressed: _claimingId == null ? () => _claim(ticket) : null,
            icon: claiming
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.assignment_ind_outlined),
            label: const Text('Claim'),
          ),
        );
      },
    );
  }
}
