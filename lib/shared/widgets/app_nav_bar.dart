// ============================================================================
// BloodNorms | app_nav_bar.dart
// Rapido-inspired crisp bottom navigation bar with active top bar pill,
// bold/outlined Iconsax pairs, and tactile micro-scale bounce.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../features/donor/services/donor_auth_service.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

class DuoNavItem {
  final IconData icon;
  final IconData? activeIcon;
  final String label;

  const DuoNavItem({required this.icon, this.activeIcon, required this.label});
}

class AppNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<DuoNavItem> items;

  const AppNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BrandColors.background,
        border: Border(
          top: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = currentIndex == index;
              final displayIcon = isSelected
                  ? (item.activeIcon ?? item.icon)
                  : item.icon;

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: isSelected,
                  label: item.label,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onTap(index);
                    },
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: BrandColors.motionFast,
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? BrandColors.primaryTint
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(
                                BrandColors.radiusPill,
                              ),
                            ),
                            child: AnimatedScale(
                              scale: isSelected ? 1.06 : 1.0,
                              duration: BrandColors.motionFast,
                              curve: Curves.easeOutCubic,
                              child: Icon(
                                displayIcon,
                                size: 22,
                                color: isSelected
                                    ? BrandColors.primaryAction
                                    : BrandColors.textDisabled,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontFamilyFallback: BrandTypography.fontFallbacks,
                              fontSize: 11.5,
                              letterSpacing: -0.1,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? BrandColors.primaryAction
                                  : BrandColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Shared 4-tab Rapido-style primary bottom navigation bar used across
/// Find (/), Banks (/b), Camps (/donor/camps), and Donor (/donor | /donor/login).
class MainAppNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onSameTabTap;

  const MainAppNavBar({
    super.key,
    required this.currentIndex,
    this.onSameTabTap,
  });

  static const List<DuoNavItem> primaryItems = [
    DuoNavItem(
      icon: Icons.near_me_rounded,
      activeIcon: Icons.near_me_rounded,
      label: 'Find',
    ),
    DuoNavItem(
      icon: Icons.local_hospital_rounded,
      activeIcon: Icons.local_hospital_rounded,
      label: 'Banks',
    ),
    DuoNavItem(
      icon: Icons.calendar_month_rounded,
      activeIcon: Icons.calendar_month_rounded,
      label: 'Camps',
    ),
    DuoNavItem(
      icon: Icons.person_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Donor',
    ),
  ];

  Future<void> _handleTap(BuildContext context, int index) async {
    if (index == currentIndex) {
      onSameTabTap?.call(index);
      return;
    }
    switch (index) {
      case 0:
        context.go('/');
        break;
      case 1:
        context.go('/b');
        break;
      case 2:
        context.go('/donor/camps');
        break;
      case 3:
        final isAuthed = await DonorAuthService.isAuthenticated();
        if (!context.mounted) return;
        context.go(isAuthed ? '/donor' : '/donor/login');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppNavBar(
      currentIndex: currentIndex,
      onTap: (index) => _handleTap(context, index),
      items: primaryItems,
    );
  }
}

/// Backward compatibility aliases
typedef DuoBottomNavBar = AppNavBar;
typedef NavItem = DuoNavItem;
typedef AppNavItem = DuoNavItem;
