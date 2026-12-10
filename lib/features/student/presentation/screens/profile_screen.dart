import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../../auth/application/auth_scope.dart';
import '../../../auth/domain/user_profile.dart';
import '../../application/helpdesk_scope.dart';
import '../../domain/form_validators.dart';
import '../widgets/common_widgets.dart';

/// Profile tab, shared by requesters and technicians. Only the name can be
/// edited here; the student ID, department and role are protected by the
/// database.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.notificationsRoute = AppRoutes.notifications,
    this.selfHelpRoute = AppRoutes.selfHelp,
  });

  /// Where the Notifications tile goes; differs per role area.
  final String notificationsRoute;

  /// Where the Self Help tile goes, or null to hide it.
  final String? selfHelpRoute;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isSigningOut = false;

  Future<void> _editName(UserProfile profile) async {
    final repository = HelpdeskScope.of(context);
    final session = AuthScope.read(context);
    final messenger = ScaffoldMessenger.of(context);

    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _EditNameDialog(initialName: profile.fullName),
    );
    if (newName == null || newName.trim() == profile.fullName.trim()) return;

    try {
      await repository.updateFullName(newName);
      await session.refreshProfile(showLoading: false);
      showAppSnackBar(messenger, 'Name updated.');
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
    }
  }

  Future<void> _signOut() async {
    final session = AuthScope.read(context);
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await confirmAction(
      context,
      title: 'Sign out?',
      message: 'You will need your email and password to sign in again.',
      confirmLabel: 'Sign out',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSigningOut = true);
    try {
      // The router sends the user to the welcome screen once signed out.
      await session.signOut();
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = AuthScope.of(context).profile;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: profile == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _ProfileHeader(
                  profile: profile,
                  onEditName: () => _editName(profile),
                ),
                const SizedBox(height: 16),
                SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _InfoTile(
                        icon: Icons.email_outlined,
                        label: 'Email',
                        value: profile.email,
                      ),
                      _InfoTile(
                        icon: Icons.badge_outlined,
                        label: 'Account type',
                        value: profile.role.label,
                      ),
                      if (profile.role == UserRole.student)
                        _InfoTile(
                          icon: Icons.school_outlined,
                          label: 'Student ID',
                          value: _orDash(profile.studentId),
                        ),
                      if (profile.role == UserRole.staff)
                        _InfoTile(
                          icon: Icons.apartment_outlined,
                          label: 'Department',
                          value: _orDash(profile.department),
                        ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    'To correct your student ID or department, contact the '
                    'IT office.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.notifications_outlined),
                        title: const Text('Notifications'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(widget.notificationsRoute),
                      ),
                      if (widget.selfHelpRoute case final selfHelp?)
                        ListTile(
                          leading: const Icon(Icons.help_outline),
                          title: const Text('Self Help'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push(selfHelp),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                    ),
                    onPressed: _isSigningOut ? null : _signOut,
                    icon: _isSigningOut
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.logout),
                    label: const Text('Sign out'),
                  ),
                ),
              ],
            ),
    );
  }

  static String _orDash(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? '—' : text;
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile, required this.onEditName});

  final UserProfile profile;
  final VoidCallback onEditName;

  String get _initials {
    final parts = profile.displayName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: AppColors.primary,
            child: Text(
              _initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  profile.role.label,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit name',
            onPressed: onEditName,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.actionBlue),
      title: Text(
        label,
        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
      ),
    );
  }
}

/// Pops with the new name, or null when cancelled.
class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit your name'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Full name'),
          validator: validateFullName,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
