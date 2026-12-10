import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../../../core/formatting.dart';
import '../../application/helpdesk_scope.dart';
import '../../domain/app_notification.dart';
import '../widgets/common_widgets.dart';

/// Updates about the user's tickets and appointments, newest first.
/// Shared by requesters and technicians; the routes it opens differ by
/// role area.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    this.ticketRoute = AppRoutes.ticketDetail,
    this.appointmentsRoute = AppRoutes.appointments,
  });

  final String Function(String ticketId) ticketRoute;
  final String appointmentsRoute;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Future<List<AppNotification>>? _future;
  bool _isMarkingAll = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= HelpdeskScope.of(context).fetchNotifications();
  }

  Future<void> _refresh() async {
    final future = HelpdeskScope.of(context).fetchNotifications();
    setState(() => _future = future);
    try {
      await future;
    } catch (_) {
      // Shown by the error view.
    }
  }

  Future<void> _open(AppNotification notification) async {
    final repository = HelpdeskScope.of(context);
    final router = GoRouter.of(context);

    if (!notification.isRead) {
      try {
        await repository.markNotificationRead(notification.id);
      } catch (_) {
        // Not worth blocking navigation; it stays unread.
      }
    }
    if (!mounted) return;

    final ticketId = notification.ticketId;
    if (ticketId != null) {
      await router.push<Object?>(widget.ticketRoute(ticketId));
    } else if (notification.appointmentId != null) {
      router.go(widget.appointmentsRoute);
      return;
    }
    if (mounted) await _refresh();
  }

  Future<void> _markAllRead() async {
    final repository = HelpdeskScope.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isMarkingAll = true);
    try {
      await repository.markAllNotificationsRead();
      if (mounted) await _refresh();
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    } finally {
      if (mounted) setState(() => _isMarkingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AppNotification>>(
      future: _future,
      builder: (context, snapshot) {
        final hasUnread =
            snapshot.data?.any((notification) => !notification.isRead) ??
                false;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (hasUnread)
                TextButton(
                  onPressed: _isMarkingAll ? null : _markAllRead,
                  child: const Text('Mark all read'),
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: AsyncContent<List<AppNotification>>(
              snapshot: snapshot,
              onRetry: _refresh,
              scrollable: true,
              builder: (context, notifications) => _buildList(notifications),
            ),
          ),
        );
      },
    );
  }

  Widget _buildList(List<AppNotification> notifications) {
    if (notifications.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          EmptyView(
            icon: Icons.notifications_none,
            title: 'No notifications',
            message: 'Updates about your tickets and appointments '
                'will appear here.',
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: notifications.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final notification = notifications[index];
        return _NotificationTile(
          notification: notification,
          onTap: () => _open(notification),
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  IconData get _icon {
    if (notification.appointmentId != null) return Icons.event_outlined;
    if (notification.ticketId != null) {
      return Icons.confirmation_number_outlined;
    }
    return Icons.notifications_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final unread = !notification.isRead;
    return SurfaceCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: unread ? AppColors.lightBlue : AppColors.background,
            child: Icon(
              _icon,
              size: 20,
              color: unread ? AppColors.actionBlue : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notification.title,
                  style: TextStyle(
                    fontWeight: unread ? FontWeight.bold : FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (notification.message.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    notification.message,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '${formatRelativeDay(notification.createdAt)}, '
                  '${formatTime(notification.createdAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (unread)
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 6, left: 8),
              decoration: const BoxDecoration(
                color: AppColors.actionBlue,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}
