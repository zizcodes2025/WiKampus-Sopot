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

  final authSession = AuthSession(AuthRepository(Supabase.instance.client))
    ..start();

  runApp(WiKampusApp(authSession: authSession));
}

class WiKampusApp extends StatefulWidget {
  const WiKampusApp({super.key, required this.authSession});

  final AuthSession authSession;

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
      child: MaterialApp.router(
        title: 'WiKampus Sɔpɔt',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: _router,
      ),
    );
  }
}
