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
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: BrandColors.primaryTint,
                shape: BoxShape.circle,
                border: Border.all(color: BrandColors.primaryBorderTint, width: 1.0),
              ),
              child: Icon(
                icon,
                size: 30,
                color: BrandColors.primaryAction,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: BrandTypography.title(color: BrandColors.textPrimary),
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
              AppPillButton(
                label: actionLabel,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

