// ============================================================================
// BloodNorms | home_navigation_drawer.dart
// Bottom Sheet Navigation Menu & Localization Language Picker Modal
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_brand_logo.dart';
import 'home_nav_tile.dart';
import 'language_picker_sheet.dart';

export 'home_nav_tile.dart';
export 'language_picker_sheet.dart';

class HomeNavigationDrawer extends StatelessWidget {
  const HomeNavigationDrawer({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: BrandColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const HomeNavigationDrawer(),
    );
  }

  static void showLanguageModal(
    BuildContext context, {
    required ValueChanged<Locale> onLocaleChanged,
  }) =>
      showLanguagePickerModal(context, onLocaleChanged: onLocaleChanged);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: BrandColors.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppBrandLogo(size: 28, borderRadius: 7),
                      SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'BloodNorms Navigation',
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: BrandColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    CupertinoIcons.xmark,
                    size: 18,
                    color: BrandColors.textMuted,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(height: 1, thickness: 1, color: BrandColors.borderSubtle),
            const SizedBox(height: 12),
            const Text(
              'SERVICES',
              style: TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: BrandColors.textMuted,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            const HomeNavTile(
              icon: CupertinoIcons.drop_fill,
              title: 'Request Blood',
              subtitle: 'Emergency multi-wave search',
              route: '/group',
            ),
            const HomeNavTile(
              icon: CupertinoIcons.heart_fill,
              title: 'Donor Portal',
              subtitle: 'OTP sign in, alerts & registration',
              route: '/donor',
            ),
            const HomeNavTile(
              icon: CupertinoIcons.building_2_fill,
              title: 'Blood Banks Directory',
              subtitle: 'Live stock & contact details',
              route: '/b',
            ),
            const HomeNavTile(
              icon: CupertinoIcons.location_solid,
              title: 'Donation Camps',
              subtitle: 'Upcoming local blood drives',
              route: '/donor/camps',
            ),
            const HomeNavTile(
              icon: CupertinoIcons.person_crop_circle_badge_checkmark,
              title: 'My Donor Pass',
              subtitle: 'OTP-verified digital donor card',
              route: '/donor/profile',
            ),
            const HomeNavTile(
              icon: CupertinoIcons.pencil_circle_fill,
              title: 'Edit Donor Details',
              subtitle: 'Verify number & update profile',
              route: '/donor/edit',
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
