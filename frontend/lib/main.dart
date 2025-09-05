import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/request_provider.dart';
import 'screens/login_screen.dart';
import 'screens/end_user/home_screen.dart';
import 'screens/receiver/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => RequestProvider()),
      ],
      child: MaterialApp(
        title: 'Request Workflow',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
          useMaterial3: true,
          cardTheme: CardThemeData(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        home: const AppWrapper(),
      ),
    );
  }
}

class AppWrapper extends StatefulWidget {
  const AppWrapper({super.key});

  @override
  State<AppWrapper> createState() => _AppWrapperState();
}

class _AppWrapperState extends State<AppWrapper> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthProvider>().initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        if (authProvider.isLoading || authProvider.isInitializing) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (authProvider.isAuthenticated && authProvider.currentUser != null) {
          final user = authProvider.currentUser!;
          print('=== AppWrapper Navigation Debug ===');
          print('User ID: ${user.id}');
          print('Username: ${user.username}');
          print('Role: "${user.role}"');
          print('Role length: ${user.role.length}');
          print('Role bytes: ${user.role.codeUnits}');
          print('isEndUser: ${user.isEndUser}');
          print('isReceiver: ${user.isReceiver}');
          print('===================================');
          
          // Force explicit string comparison
          if (user.role.trim().toLowerCase() == 'receiver') {
            print('🎯 Navigating to ReceiverHomeScreen');
            return const ReceiverHomeScreen();
          } else {
            print('🎯 Navigating to EndUserHomeScreen (default for role: "${user.role}")');
            return const EndUserHomeScreen();
          }
        }

        return const LoginScreen();
      },
    );
  }
}
