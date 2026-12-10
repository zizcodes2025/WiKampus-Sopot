import 'package:flutter/material.dart';

import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../../../core/formatting.dart';
import '../../../auth/domain/user_profile.dart';
import '../../../student/domain/ticket.dart';
import '../../../student/domain/ticket_message.dart';
import '../../../student/presentation/widgets/common_widgets.dart';
import '../../../student/presentation/widgets/status_styles.dart';
import '../../application/technician_scope.dart';
import '../../domain/technician_actions.dart';
import '../widgets/notes_dialog.dart';

class _Details {
  const _Details(this.ticket, this.messages, this.people);

  final Ticket? ticket;
  final List<TicketMessage> messages;

  /// Requester, assigned technician and message senders, by id.
  final Map<String, UserProfile> people;
}

/// A ticket as a technician sees it: requester details, workflow actions,
/// and the full conversation including internal notes.
class TechTicketDetailScreen extends StatefulWidget {
  const TechTicketDetailScreen({super.key, required this.ticketId});

  final String ticketId;

  @override
  State<TechTicketDetailScreen> createState() => _TechTicketDetailScreenState();
}

class _TechTicketDetailScreenState extends State<TechTicketDetailScreen> {
  final _messageController = TextEditingController();

  Future<_Details>? _future;
  bool _isInternal = false;
  bool _isSending = false;
  bool _isWorking = false;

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

  Future<_Details> _load() async {
    final repository = TechnicianScope.of(context);
    final ticket = await repository.fetchTicket(widget.ticketId);
    if (ticket == null) return const _Details(null, [], {});
    final messages = await repository.fetchMessages(widget.ticketId);
    final people = await repository.fetchProfiles([
      ticket.userId,
      ?ticket.assignedTechnicianId,
      for (final message in messages) message.senderId,
    ]);
    return _Details(ticket, messages, people);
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

  /// Runs a workflow step, then reloads. Errors from the database
  /// functions are shown as friendly messages.
  Future<void> _run(Future<void> Function() step, String success) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isWorking = true);
    try {
      await step();
      showAppSnackBar(messenger, success);
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    } finally {
      if (mounted) {
        setState(() => _isWorking = false);
        await _refresh();
      }
    }
  }

  Future<void> _claim(Ticket ticket) => _run(
        () => TechnicianScope.of(context).claimTicket(ticket.id),
        '${ticket.ticketNumber} is now assigned to you.',
      );

  Future<void> _start(Ticket ticket) => _run(
        () => TechnicianScope.of(context).startWork(ticket.id),
        'Marked as in progress. The requester has been notified.',
      );

  Future<void> _resolve(Ticket ticket) async {
    final repository = TechnicianScope.of(context);
    final notes = await showDialog<String>(
      context: context,
      builder: (_) => const NotesDialog(
        title: 'Resolve ticket',
        message: 'Explain what you did. The requester will see these notes.',
        confirmLabel: 'Resolve',
        hintText: 'For example: Reset the Wi-Fi profile and reconnected '
            'the laptop.',
      ),
    );
    if (notes == null || !mounted) return;
    await _run(
      () => repository.resolveTicket(
        ticketId: ticket.id,
        resolutionNotes: notes,
      ),
      'Ticket resolved. The requester has been notified.',
    );
  }

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    final repository = TechnicianScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    FocusScope.of(context).unfocus();

    setState(() => _isSending = true);
    try {
      await repository.sendMessage(
        ticketId: widget.ticketId,
        message: text,
        isInternal: _isInternal,
      );
      _messageController.clear();
      if (mounted) await _refresh();
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Details>(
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
                    child: AsyncContent<_Details>(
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

  Widget _buildBody(_Details details) {
    final ticket = details.ticket;
    if (ticket == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          EmptyView(icon: Icons.search_off, title: 'Ticket not found'),
        ],
      );
    }

    final myId = TechnicianScope.of(context).currentUserId;
    final requester = details.people[ticket.userId];
    final assignee = ticket.assignedTechnicianId == null
        ? null
        : details.people[ticket.assignedTechnicianId];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _Header(ticket: ticket),
        const SizedBox(height: 12),
        _RequesterCard(profile: requester),
        const SizedBox(height: 12),
        _AssignmentNote(
          ticket: ticket,
          isMine: ticket.assignedTechnicianId == myId,
          assigneeName: assignee?.fullName,
        ),
        _buildAction(ticket, myId),
        const SizedBox(height: 24),
        const SectionTitle('Conversation'),
        const SizedBox(height: 12),
        if (details.messages.isEmpty)
          const Text(
            'No messages yet.',
            style: TextStyle(color: AppColors.textSecondary),
          )
        else
          for (final message in details.messages)
            _MessageBubble(
              message: message,
              isMine: message.senderId == myId,
              senderLabel: _senderLabel(message, ticket, details, myId),
            ),
      ],
    );
  }

  String _senderLabel(
    TicketMessage message,
    Ticket ticket,
    _Details details,
    String myId,
  ) {
    if (message.senderId == myId) return 'You';
    final name = details.people[message.senderId]?.fullName.trim();
    if (message.senderId == ticket.userId) {
      return (name == null || name.isEmpty) ? 'Requester' : name;
    }
    return (name == null || name.isEmpty) ? 'Technician' : '$name (IT)';
  }

  Widget _buildAction(Ticket ticket, String myId) {
    final action = ticketActionFor(ticket, myId);
    if (action == TicketAction.none) return const SizedBox.shrink();

    final (IconData icon, String label, VoidCallback onPressed) =
        switch (action) {
      TicketAction.claim => (
          Icons.assignment_ind_outlined,
          'Claim this ticket',
          () => _claim(ticket),
        ),
      TicketAction.start => (
          Icons.play_arrow,
          'Start work',
          () => _start(ticket),
        ),
      TicketAction.resolve => (
          Icons.check_circle_outline,
          'Resolve with notes',
          () => _resolve(ticket),
        ),
      TicketAction.none => throw StateError('unreachable'),
    };

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: FilledButton.icon(
          onPressed: _isWorking ? null : onPressed,
          icon: _isWorking
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Icon(icon),
          label: Text(label),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
      decoration: BoxDecoration(
        color: _isInternal ? const Color(0xFFFFF8E1) : AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                _isInternal ? Icons.lock_outline : Icons.public,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _isInternal
                      ? "Private note (requester won't see)"
                      : 'Reply to requester',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Switch(
                value: _isInternal,
                onChanged: _isSending
                    ? null
                    : (value) => setState(() => _isInternal = value),
              ),
            ],
          ),
          Row(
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
                  decoration: InputDecoration(
                    hintText: _isInternal
                        ? 'Note for IT staff only'
                        : 'Write a reply',
                    counterText: '',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filled(
                tooltip: 'Send',
                onPressed: _isSending ? null : _send,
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
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final notes = ticket.resolutionNotes?.trim();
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
          const Divider(height: 28),
          Text(
            ticket.description,
            style: const TextStyle(color: AppColors.textPrimary, height: 1.4),
          ),
          if (notes != null && notes.isNotEmpty) ...[
            const Divider(height: 28),
            const Text(
              'Resolution notes',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(notes),
          ],
        ],
      ),
    );
  }
}

class _RequesterCard extends StatelessWidget {
  const _RequesterCard({required this.profile});

  final UserProfile? profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    if (p == null) {
      return const SurfaceCard(
        child: Text(
          'Requester details unavailable.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    final extra = switch (p.role) {
      UserRole.student when (p.studentId?.trim().isNotEmpty ?? false) =>
        'Student ID ${p.studentId}',
      UserRole.staff when (p.department?.trim().isNotEmpty ?? false) =>
        p.department!,
      _ => null,
    };

    return SurfaceCard(
      child: Row(
        children: [
          const CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.lightBlue,
            child: Icon(Icons.person_outline, color: AppColors.actionBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.fullName.trim().isEmpty ? p.email : p.fullName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [p.role.label, ?extra].join(' • '),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (p.email.isNotEmpty)
                  SelectableText(
                    p.email,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.actionBlue,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AssignmentNote extends StatelessWidget {
  const _AssignmentNote({
    required this.ticket,
    required this.isMine,
    required this.assigneeName,
  });

  final Ticket ticket;
  final bool isMine;
  final String? assigneeName;

  @override
  Widget build(BuildContext context) {
    final String text;
    if (ticket.assignedTechnicianId == null) {
      text = ticket.status == TicketStatus.reopenRequested
          ? 'The requester asked to reopen this ticket. Claim it to '
              'continue.'
          : 'Not assigned yet.';
    } else if (isMine) {
      text = 'Assigned to you.';
    } else {
      final name = assigneeName?.trim();
      text = 'Assigned to ${name == null || name.isEmpty ? 'another '
          'technician' : name}.';
    }

    return Row(
      children: [
        const Icon(
          Icons.engineering_outlined,
          size: 18,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.senderLabel,
  });

  final TicketMessage message;
  final bool isMine;
  final String senderLabel;

  @override
  Widget build(BuildContext context) {
    final internal = message.isInternal;
    final Color background;
    final Color textColor;
    if (internal) {
      background = const Color(0xFFFFF8E1);
      textColor = AppColors.textPrimary;
    } else if (isMine) {
      background = AppColors.actionBlue;
      textColor = Colors.white;
    } else {
      background = AppColors.surface;
      textColor = AppColors.textPrimary;
    }
    final subtle = (isMine && !internal)
        ? Colors.white70
        : AppColors.textSecondary;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: background,
            border: (isMine && !internal)
                ? null
                : Border.all(
                    color: internal
                        ? const Color(0xFFFFE082)
                        : AppColors.border,
                  ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (internal) ...[
                    const Icon(
                      Icons.lock_outline,
                      size: 13,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      internal ? '$senderLabel · Internal note' : senderLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: internal ? AppColors.warning : subtle,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(message.message, style: TextStyle(color: textColor)),
              const SizedBox(height: 4),
              Text(
                formatDateTime(message.createdAt),
                style: TextStyle(fontSize: 11, color: subtle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
