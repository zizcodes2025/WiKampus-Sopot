import 'package:flutter_test/flutter_test.dart';
import 'package:wikampus_sopot/app/route_guard.dart';
import 'package:wikampus_sopot/features/auth/application/auth_session.dart';
import 'package:wikampus_sopot/features/auth/domain/user_profile.dart';

String? redirect(AuthStatus status, UserRole? role, String location) =>
    resolveRedirect(status: status, role: role, location: location);

void main() {
  group('while loading', () {
    for (final status in [AuthStatus.initializing, AuthStatus.loadingProfile]) {
      test('$status keeps the user on the splash screen', () {
        expect(redirect(status, null, AppRoutes.splash), isNull);
        expect(
          redirect(status, null, AppRoutes.studentDashboard),
          AppRoutes.splash,
        );
      });
    }
  });

  group('signed out', () {
    test('may open login and register', () {
      expect(redirect(AuthStatus.signedOut, null, AppRoutes.login), isNull);
      expect(redirect(AuthStatus.signedOut, null, AppRoutes.register), isNull);
    });

    test('is sent to login from protected screens', () {
      for (final route in [
        AppRoutes.splash,
        AppRoutes.studentDashboard,
        AppRoutes.technicianDashboard,
        AppRoutes.pendingApproval,
      ]) {
        expect(
          redirect(AuthStatus.signedOut, null, route),
          AppRoutes.login,
          reason: route,
        );
      }
    });
  });

  group('signed in', () {
    test('students and approved staff reach the requester dashboard', () {
      for (final role in [UserRole.student, UserRole.staff]) {
        expect(
          redirect(AuthStatus.ready, role, AppRoutes.studentDashboard),
          isNull,
        );
        expect(
          redirect(AuthStatus.ready, role, AppRoutes.login),
          AppRoutes.studentDashboard,
        );
        expect(
          redirect(AuthStatus.ready, role, AppRoutes.technicianDashboard),
          AppRoutes.studentDashboard,
        );
      }
    });

    test('pending staff can only see the pending approval screen', () {
      for (final route in [
        AppRoutes.studentDashboard,
        AppRoutes.technicianDashboard,
        AppRoutes.login,
        AppRoutes.splash,
      ]) {
        expect(
          redirect(AuthStatus.ready, UserRole.pendingStaff, route),
          AppRoutes.pendingApproval,
          reason: route,
        );
      }
      expect(
        redirect(AuthStatus.ready, UserRole.pendingStaff,
            AppRoutes.pendingApproval),
        isNull,
      );
    });

    test('technicians reach only the technician dashboard', () {
      expect(
        redirect(AuthStatus.ready, UserRole.technician,
            AppRoutes.technicianDashboard),
        isNull,
      );
      expect(
        redirect(AuthStatus.ready, UserRole.technician,
            AppRoutes.studentDashboard),
        AppRoutes.technicianDashboard,
      );
    });

    test('students and approved staff can open every requester screen', () {
      final routes = [
        AppRoutes.myTickets,
        AppRoutes.newTicket,
        AppRoutes.ticketDetail('3f1c2b9e-0000-4000-8000-000000000001'),
        AppRoutes.appointments,
        AppRoutes.newAppointment,
        AppRoutes.notifications,
        AppRoutes.profile,
        AppRoutes.selfHelp,
      ];
      for (final role in [UserRole.student, UserRole.staff]) {
        for (final route in routes) {
          expect(
            redirect(AuthStatus.ready, role, route),
            isNull,
            reason: '$role $route',
          );
        }
      }
    });

    test('requester area does not match look-alike paths', () {
      for (final route in ['/studentx', '/student-tickets', '/students/1']) {
        expect(
          redirect(AuthStatus.ready, UserRole.student, route),
          AppRoutes.studentDashboard,
          reason: route,
        );
      }
    });

    test('pending staff and technicians cannot open requester screens', () {
      for (final route in [
        AppRoutes.myTickets,
        AppRoutes.newTicket,
        AppRoutes.ticketDetail('abc'),
        AppRoutes.appointments,
        AppRoutes.profile,
      ]) {
        expect(
          redirect(AuthStatus.ready, UserRole.pendingStaff, route),
          AppRoutes.pendingApproval,
          reason: route,
        );
        expect(
          redirect(AuthStatus.ready, UserRole.technician, route),
          AppRoutes.technicianDashboard,
          reason: route,
        );
        expect(
          redirect(AuthStatus.signedOut, null, route),
          AppRoutes.login,
          reason: route,
        );
      }
    });

    test('technicians can open every technician screen', () {
      for (final route in [
        AppRoutes.techQueue,
        AppRoutes.techWork,
        AppRoutes.techAppointments,
        AppRoutes.techProfile,
        AppRoutes.techNotifications,
        AppRoutes.techTicketDetail('3f1c2b9e-0000-4000-8000-000000000001'),
      ]) {
        expect(
          redirect(AuthStatus.ready, UserRole.technician, route),
          isNull,
          reason: route,
        );
      }
    });

    test('only technicians can open the technician area', () {
      final routes = [
        AppRoutes.techQueue,
        AppRoutes.techWork,
        AppRoutes.techTicketDetail('abc'),
        AppRoutes.techAppointments,
      ];
      for (final route in routes) {
        for (final role in [UserRole.student, UserRole.staff]) {
          expect(
            redirect(AuthStatus.ready, role, route),
            AppRoutes.studentDashboard,
            reason: '$role $route',
          );
        }
        expect(
          redirect(AuthStatus.ready, UserRole.pendingStaff, route),
          AppRoutes.pendingApproval,
          reason: route,
        );
        expect(
          redirect(AuthStatus.ready, UserRole.unknown, route),
          AppRoutes.accountIssue,
          reason: route,
        );
        expect(
          redirect(AuthStatus.signedOut, null, route),
          AppRoutes.login,
          reason: route,
        );
      }
    });

    test('technician area does not match look-alike paths', () {
      for (final route in ['/technicianx', '/technicians/queue']) {
        expect(
          redirect(AuthStatus.ready, UserRole.technician, route),
          AppRoutes.technicianDashboard,
          reason: route,
        );
      }
    });

    test('unknown or missing roles fail closed', () {
      expect(
        redirect(AuthStatus.ready, UserRole.unknown, AppRoutes.studentDashboard),
        AppRoutes.accountIssue,
      );
      expect(
        redirect(AuthStatus.ready, null, AppRoutes.studentDashboard),
        AppRoutes.accountIssue,
      );
    });

    test('profile errors go to the account issue screen', () {
      expect(
        redirect(AuthStatus.profileError, null, AppRoutes.studentDashboard),
        AppRoutes.accountIssue,
      );
      expect(
        redirect(AuthStatus.profileError, null, AppRoutes.accountIssue),
        isNull,
      );
    });
  });
}
