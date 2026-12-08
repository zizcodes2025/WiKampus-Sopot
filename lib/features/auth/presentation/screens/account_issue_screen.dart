import 'package:flutter/material.dart';

import '../../../../core/app_colors.dart';
import '../../application/auth_scope.dart';

/// Shown when a signed-in user's profile is missing or unreadable.
class AccountIssueScreen extends StatelessWidget {
  const AccountIssueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = AuthScope.of(context);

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
                  const Icon(
                    Icons.error_outline,
                    size: 56,
                    color: AppColors.error,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'We could not open your account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    session.errorMessage ?? 'Something went wrong.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => session.refreshProfile(),
                      child: const Text('Try again'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: session.signOut,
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
