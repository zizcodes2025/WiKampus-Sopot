import 'package:flutter_test/flutter_test.dart';
import 'package:wikampus_sopot/features/auth/domain/user_profile.dart';

void main() {
  group('UserRole.fromDatabase', () {
    test('maps every database role', () {
      expect(UserRole.fromDatabase('student'), UserRole.student);
      expect(UserRole.fromDatabase('staff'), UserRole.staff);
      expect(UserRole.fromDatabase('pending_staff'), UserRole.pendingStaff);
      expect(UserRole.fromDatabase('technician'), UserRole.technician);
    });

    test('treats unrecognised values as unknown', () {
      expect(UserRole.fromDatabase(null), UserRole.unknown);
      expect(UserRole.fromDatabase('admin'), UserRole.unknown);
      expect(UserRole.fromDatabase('Technician'), UserRole.unknown);
    });

    test('only students and approved staff are requesters', () {
      expect(UserRole.student.isRequester, isTrue);
      expect(UserRole.staff.isRequester, isTrue);
      expect(UserRole.pendingStaff.isRequester, isFalse);
      expect(UserRole.technician.isRequester, isFalse);
      expect(UserRole.unknown.isRequester, isFalse);
    });
  });

  group('UserProfile.fromMap', () {
    test('reads a pending staff profile', () {
      final profile = UserProfile.fromMap({
        'id': 'abc',
        'full_name': 'Aminata Kamara',
        'email': 'a.kamara@example.edu',
        'role': 'pending_staff',
        'student_id': null,
        'department': 'Registry',
        'staff_approval_status': 'pending',
      });

      expect(profile.role, UserRole.pendingStaff);
      expect(profile.staffApprovalStatus, StaffApprovalStatus.pending);
      expect(profile.department, 'Registry');
      expect(profile.displayName, 'Aminata');
    });

    test('works before the staff approval column exists', () {
      final profile = UserProfile.fromMap({
        'id': 'abc',
        'full_name': '',
        'email': 'student@example.edu',
        'role': 'student',
      });

      expect(profile.staffApprovalStatus, StaffApprovalStatus.none);
      expect(profile.displayName, 'student');
    });
  });
}
