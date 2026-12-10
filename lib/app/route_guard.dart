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

  // Requester area (students and approved staff).
  static const studentArea = '/student';
  static const myTickets = '/student/tickets';
  static const newTicket = '/student/tickets/new';
  static const appointments = '/student/appointments';
  static const newAppointment = '/student/appointments/new';
  static const notifications = '/student/notifications';
  static const profile = '/student/profile';
  static const selfHelp = '/student/help';

  static String ticketDetail(String ticketId) => '$myTickets/$ticketId';

  // Technician area. The home screen stays at [technicianDashboard].
  static const technicianArea = '/technician';
  static const techQueue = '/technician/queue';
  static const techWork = '/technician/work';
  static const techTickets = '/technician/tickets';
  static const techAppointments = '/technician/appointments';
  static const techNotifications = '/technician/notifications';
  static const techProfile = '/technician/profile';

  static String techTicketDetail(String ticketId) => '$techTickets/$ticketId';
}

/// The areas each role may open. A location is allowed if it equals an
/// area or lies beneath it (for example `/student/tickets/<id>` under
/// `/student`). Anything else redirects to the role's home screen.
const Map<UserRole, Set<String>> _allowedAreas = {
  UserRole.student: {AppRoutes.studentDashboard, AppRoutes.studentArea},
  UserRole.staff: {AppRoutes.studentDashboard, AppRoutes.studentArea},
  UserRole.pendingStaff: {AppRoutes.pendingApproval},
  UserRole.technician: {
    AppRoutes.technicianDashboard,
    AppRoutes.technicianArea,
  },
};

bool _isWithin(String location, String area) =>
    location == area || location.startsWith('$area/');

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
      final areas = _allowedAreas[effectiveRole] ?? const <String>{};
      if (areas.any((area) => _isWithin(location, area))) return null;
      return goTo(homeRouteFor(effectiveRole));
  }
}
