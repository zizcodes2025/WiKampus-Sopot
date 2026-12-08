import '../../../core/formatting.dart';

/// Values allowed by `tickets_status_check`.
enum TicketStatus {
  submitted('submitted', 'Submitted'),
  assigned('assigned', 'Assigned'),
  inProgress('in_progress', 'In progress'),
  resolved('resolved', 'Resolved'),
  reopenRequested('reopen_requested', 'Reopen requested'),
  closed('closed', 'Closed'),
  unknown('', 'Unknown');

  const TicketStatus(this.value, this.label);

  final String value;
  final String label;

  static TicketStatus fromDatabase(Object? value) {
    return values.firstWhere(
      (status) => status != unknown && status.value == value,
      orElse: () => unknown,
    );
  }

  /// Waiting for a technician to start work.
  bool get isOpen =>
      this == submitted || this == assigned || this == reopenRequested;

  /// Finished from the requester's point of view.
  bool get isDone => this == resolved || this == closed;
}

/// Values allowed by `tickets_category_check`.
enum TicketCategory {
  network('network', 'Network & Wi-Fi'),
  hardware('hardware', 'Hardware'),
  software('software', 'Software'),
  account('account', 'Account & login'),
  printer('printer', 'Printing'),
  other('other', 'Other');

  const TicketCategory(this.value, this.label);

  final String value;
  final String label;

  static TicketCategory fromDatabase(Object? value) {
    return values.firstWhere(
      (category) => category.value == value,
      orElse: () => other,
    );
  }
}

/// Values allowed by `tickets_priority_check`.
enum TicketPriority {
  low('low', 'Low'),
  medium('medium', 'Medium'),
  high('high', 'High'),
  urgent('urgent', 'Urgent');

  const TicketPriority(this.value, this.label);

  final String value;
  final String label;

  static TicketPriority fromDatabase(Object? value) {
    return values.firstWhere(
      (priority) => priority.value == value,
      orElse: () => medium,
    );
  }
}

class Ticket {
  const Ticket({
    required this.id,
    required this.ticketNumber,
    required this.userId,
    required this.title,
    required this.description,
    required this.category,
    required this.priority,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.assignedTechnicianId,
    this.resolutionNotes,
  });

  factory Ticket.fromMap(Map<String, dynamic> map) {
    return Ticket(
      id: map['id'] as String,
      ticketNumber: (map['ticket_number'] as String?) ?? '',
      userId: map['user_id'] as String,
      assignedTechnicianId: map['assigned_technician_id'] as String?,
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      category: TicketCategory.fromDatabase(map['category']),
      priority: TicketPriority.fromDatabase(map['priority']),
      status: TicketStatus.fromDatabase(map['status']),
      resolutionNotes: map['resolution_notes'] as String?,
      createdAt: parseTimestamp(map['created_at']),
      updatedAt: parseTimestamp(map['updated_at']),
    );
  }

  final String id;
  final String ticketNumber;
  final String userId;
  final String? assignedTechnicianId;
  final String title;
  final String description;
  final TicketCategory category;
  final TicketPriority priority;
  final TicketStatus status;
  final String? resolutionNotes;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasTechnician => assignedTechnicianId != null;

  bool get canRequestReopen => status == TicketStatus.resolved;

  /// Messages are not offered on closed tickets.
  bool get acceptsMessages => status != TicketStatus.closed;
}

/// Ticket counts shown on the dashboard.
class TicketSummary {
  const TicketSummary({
    required this.open,
    required this.inProgress,
    required this.done,
  });

  factory TicketSummary.of(Iterable<Ticket> tickets) {
    var open = 0;
    var inProgress = 0;
    var done = 0;
    for (final ticket in tickets) {
      if (ticket.status.isOpen) {
        open++;
      } else if (ticket.status == TicketStatus.inProgress) {
        inProgress++;
      } else if (ticket.status.isDone) {
        done++;
      }
    }
    return TicketSummary(open: open, inProgress: inProgress, done: done);
  }

  final int open;
  final int inProgress;
  final int done;
}
