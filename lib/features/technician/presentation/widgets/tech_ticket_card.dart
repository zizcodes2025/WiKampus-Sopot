import 'package:flutter/material.dart';

import '../../../../core/app_colors.dart';
import '../../../../core/formatting.dart';
import '../../../student/domain/ticket.dart';
import '../../../student/presentation/widgets/common_widgets.dart';
import '../../../student/presentation/widgets/status_styles.dart';

/// Ticket summary for technicians: priority, status, requester and age,
/// with an optional action button underneath.
class TechTicketCard extends StatelessWidget {
  const TechTicketCard({
    super.key,
    required this.ticket,
    this.requesterName,
    this.onTap,
    this.action,
  });

  final Ticket ticket;
  final String? requesterName;
  final VoidCallback? onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final details = [
      ticket.ticketNumber,
      ?requesterName,
      formatRelativeDay(ticket.createdAt),
    ].where((part) => part.isNotEmpty).join(' • ');

    return SurfaceCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.lightBlue,
                child: Icon(
                  categoryIcon(ticket.category),
                  color: AppColors.actionBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      details,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusChip(
                          label: ticket.priority.label,
                          color: priorityColor(ticket.priority),
                        ),
                        StatusChip(
                          label: ticket.status.label,
                          color: ticketStatusColor(ticket.status),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ],
      ),
    );
  }
}
