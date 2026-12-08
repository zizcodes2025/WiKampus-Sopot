import '../features/auth/application/auth_session.dart';
import '../features/auth/domain/user_profile.dart';

class AppRoutes {
  AppRoutes._();

  static const splash = '/';
  static const login = '/login';
  static const register = '/register';
  static const studentDashboard = '/student-dashboard';
  static const technicianDashboard = '/technician-dashboard';
  static const pendingApproval = '/pending-approval';
  static const accountIssue = '/account-issue';

  static const publicRoutes = {login, register};
}

/// The screens each role may open. Anything else redirects to the role's
/// home screen. Phases 3 and 4 add their routes here.
const Map<UserRole, Set<String>> _allowedRoutes = {
  UserRole.student: {AppRoutes.studentDashboard},
  UserRole.staff: {AppRoutes.studentDashboard},
  UserRole.pendingStaff: {AppRoutes.pendingApproval},
  UserRole.technician: {AppRoutes.technicianDashboard},
};

String homeRouteFor(UserRole role) {
  return switch (role) {
    UserRole.student || UserRole.staff => AppRoutes.studentDashboard,
    UserRole.pendingStaff => AppRoutes.pendingApproval,
    UserRole.technician => AppRoutes.technicianDashboard,
    UserRole.unknown => AppRoutes.accountIssue,
  };
}

/// Decides where a navigation to [location] should go. Returns null to
/// allow it.
///
/// This controls which screens are shown. The database RLS policies are
/// what actually protect the data.
String? resolveRedirect({
  required AuthStatus status,
  required UserRole? role,
  required String location,
}) {
  String? goTo(String target) => location == target ? null : target;

  switch (status) {
    case AuthStatus.initializing:
    case AuthStatus.loadingProfile:
      return goTo(AppRoutes.splash);

    case AuthStatus.signedOut:
      return AppRoutes.publicRoutes.contains(location)
          ? null
          : AppRoutes.login;

    case AuthStatus.profileError:
      return goTo(AppRoutes.accountIssue);

    case AuthStatus.ready:
      final effectiveRole = role ?? UserRole.unknown;
      final allowed = _allowedRoutes[effectiveRole] ?? const <String>{};
      if (allowed.contains(location)) return null;
      return goTo(homeRouteFor(effectiveRole));
  }
}
