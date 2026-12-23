import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/onboarding_screen.dart';
import '../features/home/presentation/app_shell.dart';
import '../features/scripture/presentation/scripture_screen.dart';
import '../features/devotionals/presentation/devotional_screen.dart';
import '../features/devotionals/domain/devotional.dart';
import '../features/sessions/presentation/session_screen.dart';
import '../features/sessions/presentation/session_history_screen.dart';
import '../features/prayer/presentation/prayer_screen.dart';
import '../features/testimonies/presentation/testimony_screen.dart';
import '../features/reflections/presentation/gratitude_screen.dart';
import '../features/partnership/presentation/partnership_screen.dart';
import '../features/notifications/presentation/notification_settings_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(path: '/app', builder: (context, state) => const AppShell()),
      GoRoute(
        path: '/app/scripture',
        builder: (context, state) => ScriptureScreen(
          initialTranslationId: state.uri.queryParameters['translation'],
          initialBookId: state.uri.queryParameters['book'],
          initialChapter: int.tryParse(
            state.uri.queryParameters['chapter'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/app/devotional',
        builder: (context, state) => const DevotionalScreen(),
      ),
      GoRoute(
        path: '/app/sessions/:type',
        builder: (context, state) {
          final extra = state.extra;
          return SessionScreen(
            sessionType: state.pathParameters['type'] ?? 'morning',
            devotional: extra is DailyDevotional ? extra : null,
          );
        },
      ),
      GoRoute(
        path: '/app/history',
        builder: (context, state) => const SessionHistoryScreen(),
      ),
      GoRoute(
        path: '/app/prayer',
        builder: (context, state) => const PrayerScreen(),
      ),
      GoRoute(
        path: '/app/testimonies',
        builder: (context, state) => const TestimonyScreen(),
      ),
      GoRoute(
        path: '/app/gratitude',
        builder: (context, state) => const GratitudeScreen(),
      ),
      GoRoute(
        path: '/app/partnership',
        builder: (context, state) => const PartnershipScreen(),
      ),
      GoRoute(
        path: '/app/notifications',
        builder: (context, state) => const NotificationSettingsScreen(),
      ),
    ],
  );
});
