import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app_router.dart';
import 'core/app_theme.dart';
import 'core/constants/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  debugPrint('SUPABASE URL LENGTH: ${SupabaseConfig.url.length}');
  debugPrint('SUPABASE KEY LENGTH: ${SupabaseConfig.publishableKey.length}');

  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.publishableKey,
  );

  debugPrint('SUPABASE INITIALIZED SUCCESSFULLY');

  runApp(const WiKampusApp());
}

class WiKampusApp extends StatelessWidget {
  const WiKampusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'WiKampus Sɔpɔt',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
    );
  }
}