import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app_router.dart';
import 'app/configuration_error_app.dart';
import 'core/app_theme.dart';
import 'core/constants/supabase_config.dart';
import 'features/auth/application/auth_scope.dart';
import 'features/auth/application/auth_session.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/student/application/helpdesk_scope.dart';
import 'features/student/data/helpdesk_repository.dart';
import 'features/technician/application/technician_scope.dart';
import 'features/technician/data/technician_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!SupabaseConfig.isConfigured) {
    runApp(
      const ConfigurationErrorApp(
        message: 'Supabase settings are missing. Run the app with '
            '--dart-define-from-file=supabase.json',
      ),
    );
    return;
  }

  if (SupabaseConfig.usesSecretKey) {
    runApp(
      const ConfigurationErrorApp(
        message: 'A Supabase secret key was supplied. Use the publishable '
            'key only.',
      ),
    );
    return;
  }

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  final client = Supabase.instance.client;
  final authSession = AuthSession(AuthRepository(client))..start();

  runApp(
    WiKampusApp(
      authSession: authSession,
      helpdeskRepository: HelpdeskRepository(client),
      technicianRepository: TechnicianRepository(client),
    ),
  );
}

class WiKampusApp extends StatefulWidget {
  const WiKampusApp({
    super.key,
    required this.authSession,
    required this.helpdeskRepository,
    required this.technicianRepository,
  });

  final AuthSession authSession;
  final HelpdeskRepository helpdeskRepository;
  final TechnicianRepository technicianRepository;

  @override
  State<WiKampusApp> createState() => _WiKampusAppState();
}

class _WiKampusAppState extends State<WiKampusApp> {
  late final GoRouter _router = createAppRouter(widget.authSession);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      session: widget.authSession,
      child: HelpdeskScope(
        repository: widget.helpdeskRepository,
        child: TechnicianScope(
          repository: widget.technicianRepository,
          child: MaterialApp.router(
            title: 'WiKampus Sɔpɔt',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            routerConfig: _router,
          ),
        ),
      ),
    );
  }
}
