/// Roles stored in `public.profiles.role`.
///
/// Any value the app does not recognise maps to [unknown], which gets no
/// access (fail closed).
enum UserRole {
  student,
  staff,
  pendingStaff,
  technician,
  unknown;

  static UserRole fromDatabase(Object? value) {
    return switch (value) {
      'student' => UserRole.student,
      'staff' => UserRole.staff,
      'pending_staff' => UserRole.pendingStaff,
      'technician' => UserRole.technician,
      _ => UserRole.unknown,
    };
  }

  /// Students and approved staff can submit tickets and book appointments.
  bool get isRequester => this == UserRole.student || this == UserRole.staff;

  String get label {
    return switch (this) {
      UserRole.student => 'Student',
      UserRole.staff => 'Staff',
      UserRole.pendingStaff => 'Staff (pending approval)',
      UserRole.technician => 'Technician',
      UserRole.unknown => 'Unknown',
    };
  }
}

/// Values stored in `public.profiles.staff_approval_status`.
enum StaffApprovalStatus {
  none,
  pending,
  approved,
  rejected;

  static StaffApprovalStatus fromDatabase(Object? value) {
    return switch (value) {
      'pending' => StaffApprovalStatus.pending,
      'approved' => StaffApprovalStatus.approved,
      'rejected' => StaffApprovalStatus.rejected,
      _ => StaffApprovalStatus.none,
    };
  }
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.studentId,
    this.department,
    this.staffApprovalStatus = StaffApprovalStatus.none,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as String,
      fullName: (map['full_name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      role: UserRole.fromDatabase(map['role']),
      studentId: map['student_id'] as String?,
      department: map['department'] as String?,
      staffApprovalStatus:
          StaffApprovalStatus.fromDatabase(map['staff_approval_status']),
    );
  }

  final String id;
  final String fullName;
  final String email;
  final UserRole role;
  final String? studentId;
  final String? department;
  final StaffApprovalStatus staffApprovalStatus;

  String get displayName {
    final trimmed = fullName.trim();
    if (trimmed.isNotEmpty) return trimmed.split(RegExp(r'\s+')).first;
    return email.split('@').first;
  }
}
