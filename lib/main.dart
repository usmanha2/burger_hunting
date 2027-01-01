import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'providers/stall_provider.dart';
import 'screens/home_screen.dart';
import 'screens/verify_email_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Web guna DefaultFirebaseOptions.web, manakala Android terus guna google-services.json
  if (kIsWeb) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.web,
    );
  } else {
    await Firebase.initializeApp();
  }

  await NotificationService.init();
  runApp(const BurgerHuntingApp());
}

class BurgerHuntingApp extends StatelessWidget {
  const BurgerHuntingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => StallProvider()),
      ],
      child: MaterialApp(
        title: 'BurgerHunting',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.burntOrange),
          useMaterial3: true,
        ),
        home: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: AppColors.warmCream,
                body: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.vibrantOrange,
                  ),
                ),
              );
            }

            final user = snapshot.data;
            if (user == null) {
              return const WelcomeScreen();
            }
            if (!user.emailVerified) {
              return const VerifyEmailScreen();
            }
            return const HomeScreen();
          },
        ),
      ),
    );
  }
}