// ============================================================================
// BloodNorms | app_nav_bar.dart
// Apple iOS-style bottom navigation bar with outlined/filled active icon pairs
// and Crimson active pill indicator.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

class DuoNavItem {
  final IconData icon;
  final IconData? activeIcon;
  final String label;

  const DuoNavItem({
    required this.icon,
    this.activeIcon,
    required this.label,
  });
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
          top: BorderSide(
            color: BrandColors.borderSubtle,
            width: 1.0,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = currentIndex == index;
              final displayIcon =
                  isSelected ? (item.activeIcon ?? item.icon) : item.icon;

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
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          displayIcon,
                          size: 22,
                          color: isSelected
                              ? BrandColors.primaryAction
                              : BrandColors.textMuted,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontFamilyFallback: BrandTypography.fontFallbacks,
                            fontSize: 11.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? BrandColors.textPrimary
                                : BrandColors.textMuted,
                          ),
                        ),
                      ],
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

/// Backward compatibility aliases
typedef DuoBottomNavBar = AppNavBar;
typedef NavItem = DuoNavItem;
typedef AppNavItem = DuoNavItem;
