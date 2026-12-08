import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_guard.dart';
import '../../../../core/app_colors.dart';
import '../widgets/common_widgets.dart';

class _HelpTopic {
  const _HelpTopic(this.icon, this.title, this.steps);

  final IconData icon;
  final String title;
  final List<String> steps;
}

/// General fixes to try before submitting a ticket. The wording avoids
/// campus-specific names and addresses that the IT office has not supplied.
const _topics = [
  _HelpTopic(Icons.wifi, 'Cannot connect to campus Wi-Fi', [
    'Turn Wi-Fi off and on again, then reconnect.',
    'Choose "Forget network" and sign in again with your university '
        'account.',
    'Check that your device date and time are set automatically.',
    'Restart your device.',
    'If other students nearby also have no connection, report it as a '
        'Network & Wi-Fi ticket and say where you are.',
  ]),
  _HelpTopic(Icons.lock_reset, 'Forgotten password or locked account', [
    'Wait 15 minutes if you have entered a wrong password several times; '
        'some systems lock accounts temporarily.',
    'Use the "Forgot password" option on the sign-in page, if there is '
        'one.',
    'Never share your password, even with IT staff.',
    'If you are still locked out, submit an Account & login ticket.',
  ]),
  _HelpTopic(Icons.school_outlined, 'Cannot sign in to the learning portal', [
    'Check that you are using your university email, not a personal one.',
    'Try a private or incognito browser window.',
    'Clear the browser cache and cookies for the portal site.',
    'Try another browser or device to see if the problem follows you.',
  ]),
  _HelpTopic(Icons.email_outlined, 'University email problems', [
    'Check the Junk or Spam folder for missing messages.',
    'Make sure your mailbox is not full; delete large old attachments.',
    'Sign out of the mail app and sign in again.',
  ]),
  _HelpTopic(Icons.print_outlined, 'Printing does not work', [
    'Check the printer has paper and shows no error light.',
    'Make sure you selected the correct printer.',
    'Cancel stuck jobs in the print queue and try again.',
    'If the printer shows an error code, include it in your ticket.',
  ]),
  _HelpTopic(Icons.apps_outlined, 'Software will not open or install', [
    'Restart the computer and try again.',
    'Check for updates to the operating system and the program.',
    'Note any error message exactly; a photo of the screen helps.',
    'University computers may need IT staff to install software.',
  ]),
  _HelpTopic(Icons.computer_outlined, 'Computer is slow or freezing', [
    'Close programs and browser tabs you are not using.',
    'Restart the computer, not just sleep.',
    'Make sure there is free storage space.',
    'Run a virus scan if you have antivirus software.',
  ]),
];

class SelfHelpScreen extends StatelessWidget {
  const SelfHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Self Help')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Quick things to try first. Many problems are fixed in a '
            'few minutes.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          for (final topic in _topics) ...[
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Theme(
                // Removes the default divider lines of ExpansionTile.
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Icon(topic.icon, color: AppColors.actionBlue),
                  title: Text(
                    topic.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < topic.steps.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i + 1}.',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.actionBlue,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(topic.steps[i])),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 14),
          SurfaceCard(
            child: Column(
              children: [
                const Text(
                  'Still need help?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Submit a ticket and a technician will look into it.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => context.push(AppRoutes.newTicket),
                  icon: const Icon(Icons.add),
                  label: const Text('Submit a Ticket'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
