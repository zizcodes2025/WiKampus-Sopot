import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../application/helpdesk_scope.dart';
import '../../domain/ticket.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ticket_card.dart';

enum _TicketFilter {
  all('All'),
  open('Open'),
  inProgress('In progress'),
  done('Resolved');

  const _TicketFilter(this.label);

  final String label;

  bool matches(Ticket ticket) {
    return switch (this) {
      _TicketFilter.all => true,
      _TicketFilter.open => ticket.status.isOpen,
      _TicketFilter.inProgress => ticket.status == TicketStatus.inProgress,
      _TicketFilter.done => ticket.status.isDone,
    };
  }
}

/// Tickets tab: every ticket the signed-in user has submitted.
class MyTicketsScreen extends StatefulWidget {
  const MyTicketsScreen({super.key});

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  Future<List<Ticket>>? _future;
  _TicketFilter _filter = _TicketFilter.all;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= HelpdeskScope.of(context).fetchMyTickets();
  }

  Future<void> _refresh() async {
    final future = HelpdeskScope.of(context).fetchMyTickets();
    setState(() => _future = future);
    try {
      await future;
    } catch (_) {
      // Shown by the error view.
    }
  }

  Future<void> _open(String location) async {
    await context.push<Object?>(location);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Tickets')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(AppRoutes.newTicket),
        icon: const Icon(Icons.add),
        label: const Text('New ticket'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                for (final filter in _TicketFilter.values) ...[
                  ChoiceChip(
                    label: Text(filter.label),
                    selected: _filter == filter,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Ticket>>(
              future: _future,
              builder: (context, snapshot) => RefreshIndicator(
                onRefresh: _refresh,
                child: AsyncContent<List<Ticket>>(
                  snapshot: snapshot,
                  onRetry: _refresh,
                  scrollable: true,
                  builder: (context, tickets) => _buildList(tickets),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<Ticket> tickets) {
    final visible = tickets.where(_filter.matches).toList();

    if (visible.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmptyView(
            icon: Icons.confirmation_number_outlined,
            title: tickets.isEmpty
                ? 'No tickets yet'
                : 'No ${_filter.label.toLowerCase()} tickets',
            message: tickets.isEmpty
                ? 'Tap "New ticket" to report an IT problem.'
                : null,
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      // Bottom padding keeps the last card clear of the button.
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: visible.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            '${visible.length} ticket${visible.length == 1 ? '' : 's'}',
            style: const TextStyle(color: AppColors.textSecondary),
          );
        }
        final ticket = visible[index - 1];
        return TicketCard(
          ticket: ticket,
          onTap: () => _open(AppRoutes.ticketDetail(ticket.id)),
        );
      },
    );
  }
}
