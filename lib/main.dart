import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'pages/auth/loginPage.dart';
import 'services/config_service.dart';
import 'services/story_service.dart';
import 'widgets/match_notification_handler.dart';
import 'widgets/main_navigation_wrapper.dart';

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

    // Validate configuration
    ConfigService.validateConfiguration();

    // Initialize automatic story cleanup
    StoryService.initializeAutoCleanup();

    runApp(const MyApp());
  } catch (e) {
    print('❌ Error during app initialization: $e');
    runApp(MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: Text('Configuration Error')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error, size: 64, color: Colors.red),
              SizedBox(height: 16),
              Text('Failed to initialize app'),
              Text('Error: $e'),
              SizedBox(height: 16),
              Text('Please check your .env and api_keys.env files'),
            ],
          ),
        ),
      ),
    ));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // Hinge-inspired color palette
  static const Color hingePrimary = Color(0xFF1A1A1A);       // Dark charcoal
  static const Color hingeAccent = Color(0xFFB5735A);         // Warm terracotta
  static const Color hingeRose = Color(0xFFD4736E);           // Soft rose
  static const Color hingeBackground = Color(0xFFF5F0E8);     // Warm cream
  static const Color hingeSurface = Color(0xFFFFFFFF);        // Clean white
  static const Color hingeBorder = Color(0xFFE8E0D8);         // Warm gray border
  static const Color hingeTextPrimary = Color(0xFF2D2D2D);    // Dark text
  static const Color hingeTextSecondary = Color(0xFF8A8A8A);  // Muted text

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Patra',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Georgia',
        colorScheme: ColorScheme.fromSeed(
          seedColor: hingeAccent,
          primary: hingePrimary,
          secondary: hingeAccent,
          tertiary: hingeRose,
          surface: hingeSurface,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: hingeBackground,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: hingePrimary,
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 4,
          margin: const EdgeInsets.all(8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: MatchNotificationHandler(
        child: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            // While Firebase Auth is loading/initialising, show a beautiful splash/loading screen
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: Color(0xFFF5F0E8), // Warm cream background
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFB5735A)),
                        strokeWidth: 3,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Restoring session...',
                        style: TextStyle(
                          fontFamily: 'Ginger',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            // If user session exists, route automatically to MainNavigationWrapper (Homepage)
            if (snapshot.hasData && snapshot.data != null) {
              return const MainNavigationWrapper();
            }

            // Otherwise, route to LoginPage so they can authenticate
            return const LoginPage();
          },
        ),
      ),
    );
  }
}
