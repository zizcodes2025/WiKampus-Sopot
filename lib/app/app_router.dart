import 'package:go_router/go_router.dart';

import '../features/auth/application/auth_session.dart';
import '../features/auth/presentation/screens/account_issue_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/pending_approval_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/auth/presentation/screens/splash_screen.dart';
import '../features/student/presentation/screens/appointments_screen.dart';
import '../features/student/presentation/screens/book_appointment_screen.dart';
import '../features/student/presentation/screens/my_tickets_screen.dart';
import '../features/student/presentation/screens/new_ticket_screen.dart';
import '../features/student/presentation/screens/notifications_screen.dart';
import '../features/student/presentation/screens/profile_screen.dart';
import '../features/student/presentation/screens/self_help_screen.dart';
import '../features/student/presentation/screens/student_dashboard_screen.dart';
import '../features/student/presentation/screens/ticket_detail_screen.dart';
import '../features/student/presentation/student_shell.dart';
import '../features/technician/presentation/screens/my_work_screen.dart';
import '../features/technician/presentation/screens/tech_appointments_screen.dart';
import '../features/technician/presentation/screens/tech_ticket_detail_screen.dart';
import '../features/technician/presentation/screens/technician_dashboard_screen.dart';
import '../features/technician/presentation/screens/ticket_queue_screen.dart';
import '../features/technician/presentation/technician_shell.dart';
import 'route_guard.dart';

GoRouter createAppRouter(AuthSession session) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: session,
    redirect: (context, state) => resolveRedirect(
      status: session.status,
      role: session.profile?.role,
      location: state.uri.path,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),

      // Requester tabs, shown with the bottom navigation bar.
      ShellRoute(
        builder: (context, state, child) =>
            StudentShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: AppRoutes.studentDashboard,
            builder: (context, state) => const StudentDashboardScreen(),
          ),
          GoRoute(
            path: AppRoutes.myTickets,
            builder: (context, state) => const MyTicketsScreen(),
          ),
          GoRoute(
            path: AppRoutes.appointments,
            builder: (context, state) => const AppointmentsScreen(),
          ),
          GoRoute(
            path: AppRoutes.profile,
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),

      // Requester screens opened on top of the tabs. "new" is declared
      // before ":ticketId" so it is not read as a ticket ID.
      GoRoute(
        path: AppRoutes.newTicket,
        builder: (context, state) => const NewTicketScreen(),
      ),
      GoRoute(
        path: '${AppRoutes.myTickets}/:ticketId',
        builder: (context, state) => TicketDetailScreen(
          ticketId: state.pathParameters['ticketId']!,
        ),
      ),
      GoRoute(
        path: AppRoutes.newAppointment,
        builder: (context, state) => const BookAppointmentScreen(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.selfHelp,
        builder: (context, state) => const SelfHelpScreen(),
      ),

      // Technician tabs, shown with their own bottom navigation bar.
      ShellRoute(
        builder: (context, state, child) =>
            TechnicianShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: AppRoutes.technicianDashboard,
            builder: (context, state) => const TechnicianDashboardScreen(),
          ),
          GoRoute(
            path: AppRoutes.techQueue,
            builder: (context, state) => const TicketQueueScreen(),
          ),
          GoRoute(
            path: AppRoutes.techWork,
            builder: (context, state) => const MyWorkScreen(),
          ),
          GoRoute(
            path: AppRoutes.techAppointments,
            builder: (context, state) => const TechAppointmentsScreen(),
          ),
          GoRoute(
            path: AppRoutes.techProfile,
            builder: (context, state) => const ProfileScreen(
              notificationsRoute: AppRoutes.techNotifications,
              selfHelpRoute: null,
            ),
          ),
        ],
      ),

      // Technician screens opened on top of the tabs.
      GoRoute(
        path: '${AppRoutes.techTickets}/:ticketId',
        builder: (context, state) => TechTicketDetailScreen(
          ticketId: state.pathParameters['ticketId']!,
        ),
      ),
      GoRoute(
        path: AppRoutes.techNotifications,
        builder: (context, state) => const NotificationsScreen(
          ticketRoute: AppRoutes.techTicketDetail,
          appointmentsRoute: AppRoutes.techAppointments,
        ),
      ),

      GoRoute(
        path: AppRoutes.pendingApproval,
        builder: (context, state) => const PendingApprovalScreen(),
      ),
      GoRoute(
        path: AppRoutes.accountIssue,
        builder: (context, state) => const AccountIssueScreen(),
      ),
    ],
  );
}
