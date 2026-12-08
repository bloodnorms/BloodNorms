// ============================================================================
// BloodNorms | bank_console_nav_bar.dart
// Bottom navigation bar for the Bank Staff Console
// ============================================================================

import 'package:flutter/cupertino.dart';
import '../../../shared/widgets/app_nav_bar.dart';

class BankConsoleNavBar extends StatelessWidget {
  final int currentTab;
  final ValueChanged<int> onTabSelected;

  const BankConsoleNavBar({
    super.key,
    required this.currentTab,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return AppNavBar(
      currentIndex: currentTab,
      onTap: onTabSelected,
      items: const [
        NavItem(
          icon: CupertinoIcons.drop,
          activeIcon: CupertinoIcons.drop_fill,
          label: 'Stock',
        ),
        NavItem(
          icon: CupertinoIcons.checkmark_seal,
          activeIcon: CupertinoIcons.checkmark_seal_fill,
          label: 'Confirm',
        ),
        NavItem(
          icon: CupertinoIcons.person_2,
          activeIcon: CupertinoIcons.person_2_fill,
          label: 'Expected',
        ),
        NavItem(
          icon: CupertinoIcons.calendar,
          activeIcon: CupertinoIcons.calendar_today,
          label: 'Camps',
        ),
        NavItem(
          icon: CupertinoIcons.ellipsis_circle,
          activeIcon: CupertinoIcons.ellipsis_circle_fill,
          label: 'More',
        ),
      ],
    );
  }
}

