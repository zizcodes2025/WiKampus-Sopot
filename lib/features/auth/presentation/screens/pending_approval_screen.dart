import 'package:flutter/material.dart';

import '../../../../core/app_colors.dart';
import '../../application/auth_scope.dart';
import '../../domain/user_profile.dart';

/// The only screen a staff account sees until an administrator approves it.
class PendingApprovalScreen extends StatefulWidget {
  const PendingApprovalScreen({super.key});

  @override
  State<PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends State<PendingApprovalScreen> {
  bool _isChecking = false;

  Future<void> _checkAgain() async {
    final session = AuthScope.read(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isChecking = true);
    await session.refreshProfile(showLoading: false);
    if (!mounted) return;
    setState(() => _isChecking = false);

    // If approved, the router has already moved on to the dashboard.
    if (session.profile?.role == UserRole.pendingStaff) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Your account has not been approved yet.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AuthScope.of(context);
    final profile = session.profile;
    final rejected =
        profile?.staffApprovalStatus == StaffApprovalStatus.rejected;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    rejected
                        ? Icons.block_outlined
                        : Icons.hourglass_top_rounded,
                    size: 56,
                    color: rejected ? AppColors.error : AppColors.warning,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    rejected
                        ? 'Staff registration not approved'
                        : 'Staff approval pending',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    rejected
                        ? 'Your staff registration was not approved. '
                            'Contact the IT Support Office if you think '
                            'this is a mistake.'
                        : 'Thanks for registering${profile == null ? '' : ', ${profile.displayName}'}. '
                            'An administrator must approve staff accounts '
                            'before you can use WiKampus Sɔpɔt.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  if (profile != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      profile.email,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  if (!rejected)
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isChecking ? null : _checkAgain,
                        child: _isChecking
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Check approval status'),
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _isChecking ? null : session.signOut,
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
