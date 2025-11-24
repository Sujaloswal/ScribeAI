import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/view/auth_screen.dart';
import 'features/auth/providers/auth_providers.dart';
import 'features/home/view/home_screen.dart';

void main() {
  runApp(const ProviderScope(child: ScribeMobileApp()));
}

class ScribeMobileApp extends ConsumerWidget {
  const ScribeMobileApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'ScribeAI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const AppInitializer(),
    );
  }
}

class AppInitializer extends ConsumerWidget {
  const AppInitializer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionState = ref.watch(sessionProvider);

    print('[AppInitializer] Session state: ${sessionState.value?.email ?? 'null'}');

    return sessionState.when(
      data: (user) {
        print('[AppInitializer] Data state - user: ${user?.email ?? 'null'}');
        if (user != null) {
          print('[AppInitializer] Navigating to HomeScreen');
          return const HomeScreen();
        }
        print('[AppInitializer] Showing AuthScreen');
        return const AuthScreen();
      },
      loading: () {
        print('[AppInitializer] Loading state');
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      },
      error: (error, _) {
        print('[AppInitializer] Error state: $error - showing AuthScreen');
        return const AuthScreen();
      },
    );
  }
}
