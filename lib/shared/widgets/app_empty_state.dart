// ============================================================================
// BloodNorms | shared/widgets/app_empty_state.dart
//
// Friendly, calm empty state with soft-tinted circle icon,
// one plain explanation sentence, and a prominent action button.
// ============================================================================

import 'package:flutter/material.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';
import 'app_pill_button.dart';
import 'rapido_motion.dart';

/// Standard empty state container.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return RapidoEntrance(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RapidoIconBadge(
                icon: icon,
                iconColor: BrandColors.primaryAction,
                bgColor: BrandColors.primaryTint,
                borderColor: BrandColors.primaryBorderTint,
                size: 68,
                iconSize: 30,
                radius: 20,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: BrandTypography.title(color: BrandColors.brandInk),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  description,
                  style: BrandTypography.body(color: BrandColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 20),
                AppPillButton(label: actionLabel, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
