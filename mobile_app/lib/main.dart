import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme.dart';
import 'providers/app_providers.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyBJiKp0Pkx7YyPINhQ20-pIhM_BWyOMySY',
        appId: '1:912456942679:android:68a78dd7847a4655608f12',
        messagingSenderId: '912456942679',
        projectId: 'aquapurex-califnco',
        storageBucket: 'aquapurex-califnco.firebasestorage.app',
      ),
    );
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }
  try {
    await FirebaseMessaging.instance.requestPermission();
  } catch (_) {}
  runApp(const ProviderScope(child: AquaPurexApp()));
}

class AquaPurexApp extends ConsumerWidget {
  const AquaPurexApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final authAsync = ref.watch(firebaseAuthStateProvider);
    final userAsync = ref.watch(appUserProvider);

    return MaterialApp(
      title: 'AquaPurex',
      debugShowCheckedModeBanner: false,
      theme: AquaTheme.light(),
      darkTheme: AquaTheme.dark(),
      themeMode: mode,
      home: authAsync.when(
        data: (fbUser) {
          if (fbUser == null) return const AuthScreen();
          return userAsync.when(
            data: (appUser) {
              if (appUser == null) return const HomeShell();
              if (appUser.dealerStatus == 'pending' || appUser.dealerStatus == 'rejected') {
                return PendingDealerGate(dealerStatus: appUser.dealerStatus);
              }
              return const HomeShell();
            },
            loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
            error: (_, __) => const HomeShell(),
          );
        },
        loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (e, _) => Scaffold(body: Center(child: Text('Init Error: $e'))),
      ),
    );
  }
}
