// ============================================================================
// BloodNorms | app_router.dart
// GoRouter navigation and deep linking per TRD §7 & PRD REQ-W16
// Supports /b, /live/:id, /donor, /bank, /admin
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../shared/widgets/not_found_screen.dart';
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
    errorBuilder: (context, state) => NotFoundScreen(error: state.error?.toString()),
    routes: [
      // 1. Requester Journey
      GoRoute(
        path: '/',
        builder: (context, state) => HomeScreen(
          onLocaleChanged: onLocaleChanged,
          onToggleTheme: onToggleTheme,
        ),
      ),
      GoRoute(
        path: '/group',
        builder: (context, state) => const BloodGroupScreen(),
      ),
      GoRoute(
        path: '/units',
        builder: (context, state) => const UnitsUrgencyScreen(),
      ),
      GoRoute(
        path: '/location',
        builder: (context, state) => const LocationPickerScreen(),
      ),
      GoRoute(
        path: '/banks',
        builder: (context, state) {
          final q = state.uri.queryParameters;
          return BanksListScreen(
            initialLat: double.tryParse(q['lat'] ?? ''),
            initialLng: double.tryParse(q['lng'] ?? ''),
            initialPlace: q['place'],
            initialBloodGroup: q['bg'],
          );
        },
      ),
      GoRoute(
        path: '/details',
        builder: (context, state) => const RequestDetailsScreen(),
      ),
      GoRoute(
        path: '/review',
        builder: (context, state) => const ReviewSendScreen(),
      ),
      GoRoute(
        path: '/live/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'live-active';
          return LiveTrackingScreen(requestId: id);
        },
      ),
      GoRoute(
        path: '/track/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'live-active';
          return LiveTrackingScreen(requestId: id);
        },
      ),
      GoRoute(
        path: '/r/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'live-active';
          return LiveTrackingScreen(requestId: id);
        },
      ),

      // 2. Public Banks Directory (/b)
      GoRoute(
        path: '/b',
        builder: (context, state) {
          final q = state.uri.queryParameters;
          return PublicBanksScreen(
            initialLat: double.tryParse(q['lat'] ?? ''),
            initialLng: double.tryParse(q['lng'] ?? ''),
            initialPlace: q['place'],
            initialBloodGroup: q['bg'],
          );
        },
      ),

      // 3. Donor App
      GoRoute(
        path: '/donor/login',
        builder: (context, state) => DonorLoginScreen(
          initialPhone: state.uri.queryParameters['phone'],
        ),
      ),
      GoRoute(
        path: '/donor',
        builder: (context, state) => DonorHomeScreen(
          initialTab: 0,
          donorId: state.uri.queryParameters['donorId'],
        ),
      ),
      GoRoute(
        path: '/donor/alerts',
        builder: (context, state) => DonorHomeScreen(
          initialTab: 1,
          donorId: state.uri.queryParameters['donorId'],
        ),
      ),
      GoRoute(
        path: '/donor/camps',
        builder: (context, state) => DonorHomeScreen(
          initialTab: 2,
          donorId: state.uri.queryParameters['donorId'],
        ),
      ),
      GoRoute(
        path: '/donor/profile',
        builder: (context, state) => DonorHomeScreen(
          initialTab: 3,
          donorId: state.uri.queryParameters['donorId'],
        ),
      ),
      GoRoute(
        path: '/donor/onboarding',
        builder: (context, state) => const DonorOnboardingScreen(),
      ),
      GoRoute(
        path: '/donor/edit',
        builder: (context, state) => const DonorEditVerifiedScreen(),
      ),
      GoRoute(
        path: '/donor/verify',
        builder: (context, state) => const DonorEditVerifiedScreen(),
      ),
      GoRoute(
        path: '/donor/ticket/:id',
        builder: (context, state) => DonorTicketScreen(
          requestId: state.pathParameters['id'],
        ),
      ),

      // 4. Hidden Staff Access Portal & Guarded Consoles (normal users see 404 on /bank & /admin)
      GoRoute(
        path: '/staff-access',
        builder: (context, state) => const StaffAccessPortalScreen(),
      ),
      GoRoute(
        path: '/bank',
        builder: (context, state) => StaffConsoleGuard(
          requiredRole: 'bank_staff',
          builder: () => const BankConsoleScreen(),
        ),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => StaffConsoleGuard(
          requiredRole: 'admin',
          builder: () => const AdminConsoleScreen(),
        ),
      ),
    ],
  );
}

