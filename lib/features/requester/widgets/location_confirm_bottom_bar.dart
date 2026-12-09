// ============================================================================
// BloodNorms | location_confirm_bottom_bar.dart
// Bottom sheet/bar showing selected place label and Continue CTA
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';

class LocationConfirmBottomBar extends StatelessWidget {
  final String placeLabel;

  const LocationConfirmBottomBar({super.key, required this.placeLabel});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        color: BrandColors.background,
        border: Border(
          top: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF16A34A),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    placeLabel,
                    style: const TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: BrandColors.brandInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppPillButton(
              label: loc.t('cta.continue'),
              variant: AppPillButtonVariant.primary,
              isFullWidth: true,
              onPressed: () {
                final uri = GoRouterState.of(context).uri;
                if (uri.queryParameters['pick'] == '1' && context.canPop()) {
                  context.pop(true);
                } else {
                  context.push('/banks');
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
