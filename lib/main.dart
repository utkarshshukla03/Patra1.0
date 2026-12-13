import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'services/config_service.dart';
import 'theme/theme.dart';
import 'theme/theme_controller.dart';
import 'utils/api_logger.dart';
import 'widgets/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  print('🚀 Starting Patra Dating App...');

  try {
    // Initialize configuration first
    await ConfigService.initialize();
    print('✅ Configuration loaded successfully!');

    // Initialize Firebase
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      print('🔥 Firebase initialized successfully!');
    } else {
      print('🔥 Firebase already initialized!');
    }

    // Log every sign-in / sign-out (debug builds only).
    if (ApiLogger.enabled) {
      FirebaseAuth.instance.authStateChanges().listen((user) => ApiLogger.write(
          '● Auth › state: ${user == null ? 'signed out' : 'signed in as ${user.uid}'}'));
    }

    // Validate configuration
    ConfigService.validateConfiguration();

    // Light / dark / same as phone, as chosen in Settings.
    await ThemeController.instance.load();

    // Expired stories are filtered out by queries; deleting them is a
    // server-side job (Firestore TTL policy on `expiresAt`).

    runApp(const MyApp());
  } catch (e) {
    print('❌ Error during app initialization: $e');
    runApp(MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: Scaffold(
        appBar: AppBar(title: Text('Configuration Error')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error, size: 64, color: AppColors.error),
              SizedBox(height: 16),
              Text('Failed to start Patra'),
              SizedBox(height: 8),
              Text('Please check your connection and try again.'),
            ],
          ),
        ),
      ),
    ));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance,
      builder: (context, themeMode, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Patra',
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        // Settings → Appearance; follows the phone by default.
        themeMode: themeMode,
        // AuthGate picks login / verify email / profile setup / main app.
        home: const AuthGate(),
      ),
    );
  }
}
