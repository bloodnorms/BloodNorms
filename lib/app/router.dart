// ============================================================================
// BloodNorms | app_router.dart
// GoRouter navigation and deep linking per TRD §7 & PRD REQ-W16
// Supports /b, /live/:id, /donor, /bank, /admin
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../shared/widgets/not_found_screen.dart';
import '../shared/widgets/rapido_motion.dart';
import '../shared/widgets/staff_access_gate.dart';
import '../../features/admin_console/screens/admin_console_screen.dart';
import '../../features/bank_console/screens/bank_console_screen.dart';
import '../../features/donor/screens/donor_edit_verified_screen.dart';
import '../../features/donor/screens/donor_home_screen.dart';
import '../../features/donor/screens/donor_login_screen.dart';
import '../../features/donor/screens/donor_onboarding_screen.dart';
import '../../features/donor/screens/donor_ticket_screen.dart';
import '../../features/requester/screens/banks_list_screen.dart';
import '../../features/requester/screens/blood_group_screen.dart';
import '../../features/requester/screens/home_screen.dart';
import '../../features/requester/screens/live_tracking_screen.dart';
import '../../features/requester/screens/location_screen.dart';
import '../../features/requester/screens/public_banks_screen.dart';
import '../../features/requester/screens/request_details_screen.dart';
import '../../features/requester/screens/review_send_screen.dart';
import '../../features/requester/screens/units_urgency_screen.dart';

GoRouter createRouter({
  required ValueChanged<Locale> onLocaleChanged,
  required VoidCallback onToggleTheme,
}) {
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final path = state.uri.path;
      if (path.length > 1 && path.endsWith('/')) {
        final cleanPath = path.replaceAll(RegExp(r'/+$'), '');
        return state.uri.hasQuery ? '$cleanPath?${state.uri.query}' : cleanPath;
      }
      return null;
    },
    errorBuilder: (context, state) =>
        NotFoundScreen(error: state.error?.toString()),
    routes: [
      // 1. Requester Journey
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: HomeScreen(
            onLocaleChanged: onLocaleChanged,
            onToggleTheme: onToggleTheme,
          ),
        ),
      ),
      GoRoute(
        path: '/group',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: const BloodGroupScreen(),
        ),
      ),
      GoRoute(
        path: '/units',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: const UnitsUrgencyScreen(),
        ),
      ),
      GoRoute(
        path: '/location',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          slideUp: true,
          child: const LocationPickerScreen(),
        ),
      ),
      GoRoute(
        path: '/banks',
        pageBuilder: (context, state) {
          final q = state.uri.queryParameters;
          return buildRapidoTransitionPage(
            state: state,
            child: BanksListScreen(
              initialLat: double.tryParse(q['lat'] ?? ''),
              initialLng: double.tryParse(q['lng'] ?? ''),
              initialPlace: q['place'],
              initialBloodGroup: q['bg'],
            ),
          );
        },
      ),
      GoRoute(
        path: '/details',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: const RequestDetailsScreen(),
        ),
      ),
      GoRoute(
        path: '/review',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: const ReviewSendScreen(),
        ),
      ),
      GoRoute(
        path: '/live/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? 'live-active';
          return buildRapidoTransitionPage(
            state: state,
            child: LiveTrackingScreen(requestId: id),
          );
        },
      ),
      GoRoute(
        path: '/track/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? 'live-active';
          return buildRapidoTransitionPage(
            state: state,
            child: LiveTrackingScreen(requestId: id),
          );
        },
      ),
      GoRoute(
        path: '/r/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? 'live-active';
          return buildRapidoTransitionPage(
            state: state,
            child: LiveTrackingScreen(requestId: id),
          );
        },
      ),

      // 2. Public Banks Directory (/b)
      GoRoute(
        path: '/b',
        pageBuilder: (context, state) {
          final q = state.uri.queryParameters;
          return buildRapidoTransitionPage(
            state: state,
            child: PublicBanksScreen(
              initialLat: double.tryParse(q['lat'] ?? ''),
              initialLng: double.tryParse(q['lng'] ?? ''),
              initialPlace: q['place'],
              initialBloodGroup: q['bg'],
            ),
          );
        },
      ),

      // 3. Donor App
      GoRoute(
        path: '/donor/login',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          slideUp: true,
          child: DonorLoginScreen(
            initialPhone: state.uri.queryParameters['phone'],
          ),
        ),
      ),
      GoRoute(
        path: '/donor',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: DonorHomeScreen(
            initialTab: 0,
            donorId: state.uri.queryParameters['donorId'],
          ),
        ),
      ),
      GoRoute(
        path: '/donor/alerts',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: DonorHomeScreen(
            initialTab: 1,
            donorId: state.uri.queryParameters['donorId'],
          ),
        ),
      ),
      GoRoute(
        path: '/donor/camps',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: DonorHomeScreen(
            initialTab: 2,
            donorId: state.uri.queryParameters['donorId'],
          ),
        ),
      ),
      GoRoute(
        path: '/donor/profile',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: DonorHomeScreen(
            initialTab: 3,
            donorId: state.uri.queryParameters['donorId'],
          ),
        ),
      ),
      GoRoute(
        path: '/donor/onboarding',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          slideUp: true,
          child: const DonorOnboardingScreen(),
        ),
      ),
      GoRoute(
        path: '/donor/edit',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: const DonorEditVerifiedScreen(),
        ),
      ),
      GoRoute(
        path: '/donor/verify',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: const DonorEditVerifiedScreen(),
        ),
      ),
      GoRoute(
        path: '/donor/ticket/:id',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: DonorTicketScreen(requestId: state.pathParameters['id']),
        ),
      ),

      // 4. Hidden Staff Access Portal & Guarded Consoles (normal users see 404 on /bank & /admin)
      GoRoute(
        path: '/staff-access',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          slideUp: true,
          child: const StaffAccessPortalScreen(),
        ),
      ),
      GoRoute(
        path: '/bank',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: StaffConsoleGuard(
            requiredRole: 'bank_staff',
            builder: () => const BankConsoleScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/admin',
        pageBuilder: (context, state) => buildRapidoTransitionPage(
          state: state,
          child: StaffConsoleGuard(
            requiredRole: 'admin',
            builder: () => const AdminConsoleScreen(),
          ),
        ),
      ),
    ],
  );
}
