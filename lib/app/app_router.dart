import 'package:go_router/go_router.dart';

import '../features/auth/application/auth_session.dart';
import '../features/auth/presentation/screens/account_issue_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/pending_approval_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/auth/presentation/screens/splash_screen.dart';
import '../features/student/presentation/screens/student_dashboard_screen.dart';
import '../features/technician/presentation/screens/technician_dashboard_screen.dart';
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
      GoRoute(
        path: AppRoutes.studentDashboard,
        builder: (context, state) => const StudentDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.technicianDashboard,
        builder: (context, state) => const TechnicianDashboardScreen(),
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
