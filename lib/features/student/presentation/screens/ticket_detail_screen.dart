import 'package:flutter/material.dart';

import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../../../core/formatting.dart';
import '../../application/helpdesk_scope.dart';
import '../../domain/ticket.dart';
import '../../domain/ticket_message.dart';
import '../widgets/common_widgets.dart';
import '../widgets/status_styles.dart';

class _TicketDetails {
  const _TicketDetails(this.ticket, this.messages);

  /// Null when the ticket does not exist or is not visible to this user.
  final Ticket? ticket;
  final List<TicketMessage> messages;
}

/// One ticket with its conversation. RLS only returns the requester's own
/// tickets and hides internal technician notes.
class TicketDetailScreen extends StatefulWidget {
  const TicketDetailScreen({super.key, required this.ticketId});

  final String ticketId;

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final _messageController = TextEditingController();

  Future<_TicketDetails>? _future;
  bool _isSending = false;
  bool _isRequestingReopen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<_TicketDetails> _load() async {
    final repository = HelpdeskScope.of(context);
    final ticket = await repository.fetchTicket(widget.ticketId);
    if (ticket == null) return const _TicketDetails(null, []);
    final messages = await repository.fetchMessages(widget.ticketId);
    return _TicketDetails(ticket, messages);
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

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    final repository = HelpdeskScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    FocusScope.of(context).unfocus();

    setState(() => _isSending = true);
    try {
      await repository.sendMessage(ticketId: widget.ticketId, message: text);
      _messageController.clear();
      if (mounted) await _refresh();
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _requestReopen() async {
    final repository = HelpdeskScope.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await confirmAction(
      context,
      title: 'Problem not fixed?',
      message: 'We will ask IT Support to reopen this ticket. You can add '
          'a message below explaining what is still wrong.',
      confirmLabel: 'Request reopen',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isRequestingReopen = true);
    try {
      await repository.requestReopen(widget.ticketId);
      showAppSnackBar(messenger, 'Reopen requested. IT Support will review it.');
      if (mounted) await _refresh();
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    } finally {
      if (mounted) setState(() => _isRequestingReopen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_TicketDetails>(
      future: _future,
      builder: (context, snapshot) {
        final ticket = snapshot.data?.ticket;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              ticket?.ticketNumber.isNotEmpty == true
                  ? ticket!.ticketNumber
                  : 'Ticket',
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: AsyncContent<_TicketDetails>(
                      snapshot: snapshot,
                      onRetry: _refresh,
                      scrollable: true,
                      builder: (context, details) => _buildBody(details),
                    ),
                  ),
                ),
                if (ticket != null && ticket.acceptsMessages) _buildComposer(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(_TicketDetails details) {
    final ticket = details.ticket;
    if (ticket == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          EmptyView(
            icon: Icons.search_off,
            title: 'Ticket not found',
            message: 'It may have been removed, or it belongs to '
                'another account.',
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _TicketHeader(ticket: ticket),
        const SizedBox(height: 12),
        _StatusNote(ticket: ticket),
        if (ticket.canRequestReopen) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: _isRequestingReopen ? null : _requestReopen,
              icon: _isRequestingReopen
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.replay),
              label: const Text('Problem not fixed? Request reopen'),
            ),
          ),
        ],
        const SizedBox(height: 24),
        const SectionTitle('Messages'),
        const SizedBox(height: 12),
        if (details.messages.isEmpty)
          Text(
            ticket.acceptsMessages
                ? 'No messages yet. You can add more detail or ask a '
                    'question below.'
                : 'No messages on this ticket.',
            style: const TextStyle(color: AppColors.textSecondary),
          )
        else
          for (final message in details.messages)
            _MessageBubble(
              message: message,
              isMine: message.senderId == ticket.userId,
            ),
      ],
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              enabled: !_isSending,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Write a message to IT Support',
                counterText: '',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton.filled(
            tooltip: 'Send',
            onPressed: _isSending ? null : _sendMessage,
            icon: _isSending
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}

class _TicketHeader extends StatelessWidget {
  const _TicketHeader({required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusChip(
                label: ticket.status.label,
                color: ticketStatusColor(ticket.status),
              ),
              StatusChip(
                label: '${ticket.priority.label} priority',
                color: priorityColor(ticket.priority),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            ticket.title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                categoryIcon(ticket.category),
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                ticket.category.label,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Submitted ${formatDateTime(ticket.createdAt)}',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          if (ticket.updatedAt.isAfter(ticket.createdAt))
            Text(
              'Last updated ${formatDateTime(ticket.updatedAt)}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          const Divider(height: 28),
          Text(
            ticket.description,
            style: const TextStyle(color: AppColors.textPrimary, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// Plain-language explanation of where the ticket is.
class _StatusNote extends StatelessWidget {
  const _StatusNote({required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String text) = switch (ticket.status) {
      TicketStatus.submitted => (
          Icons.hourglass_empty,
          'Waiting for a technician to be assigned.',
        ),
      TicketStatus.assigned => (
          Icons.person_outline,
          'A technician has been assigned and will start soon.',
        ),
      TicketStatus.inProgress => (
          Icons.build_outlined,
          'A technician is working on this.',
        ),
      TicketStatus.resolved => (
          Icons.check_circle_outline,
          'IT Support marked this as resolved.',
        ),
      TicketStatus.reopenRequested => (
          Icons.replay,
          'You asked for this ticket to be reopened. IT Support will '
              'review it.',
        ),
      TicketStatus.closed => (
          Icons.lock_outline,
          'This ticket is closed. Submit a new ticket if you still need help.',
        ),
      TicketStatus.unknown => (Icons.info_outline, 'Status unavailable.'),
    };
    final color = ticketStatusColor(ticket.status);
    final notes = ticket.resolutionNotes?.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
          if (notes != null && notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Resolution notes',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(notes, style: const TextStyle(color: AppColors.textPrimary)),
          ],
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.isMine});

  final TicketMessage message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isMine ? AppColors.actionBlue : AppColors.surface,
            border: isMine ? null : Border.all(color: AppColors.border),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(isMine ? 14 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isMine ? 'You' : 'IT Support',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isMine ? Colors.white70 : AppColors.actionBlue,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message.message,
                style: TextStyle(
                  color: isMine ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatDateTime(message.createdAt),
                style: TextStyle(
                  fontSize: 11,
                  color: isMine ? Colors.white70 : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
