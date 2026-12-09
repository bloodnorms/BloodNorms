// ============================================================================
// BloodNorms | screen_header.dart
// Apple iOS-style navigation header bar with accessible 44x44 back action
// and thin hairline divider.
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';
import 'rapido_motion.dart';

class ScreenHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final bool showBackButton;
  final Widget? leading;
  final List<Widget>? trailing;
  final VoidCallback? onBackOverride;
  final bool centerTitle;
  final TextStyle? titleStyle;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBackButton = true,
    this.leading,
    this.trailing,
    this.onBackOverride,
    this.centerTitle = false,
    this.titleStyle,
  });

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final shouldShowBack = showBackButton && (canPop || onBackOverride != null);

    final effectiveLeading =
        leading ??
        (shouldShowBack
            ? Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Semantics(
                  button: true,
                  label: 'Back',
                  child: RapidoTapBounce(
                    scaleDown: 0.92,
                    borderRadius: BorderRadius.circular(BrandColors.radiusBadge),
                    onTap:
                        onBackOverride ??
                        () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/');
                          }
                        },
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: BrandColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusBadge,
                        ),
                        border: Border.all(
                          color: BrandColors.borderSubtle,
                          width: 1.0,
                        ),
                      ),
                      child: const Icon(
                        Iconsax.arrow_left_2,
                        size: 18,
                        color: BrandColors.brandInk,
                      ),
                    ),
                  ),
                ),
              )
            : null);

    return Container(
      decoration: const BoxDecoration(
        color: BrandColors.background,
        border: Border(
          bottom: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 58,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                ?effectiveLeading,
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: centerTitle
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        textAlign: centerTitle
                            ? TextAlign.center
                            : TextAlign.start,
                        style:
                            titleStyle ??
                            BrandTypography.title(
                              color: BrandColors.brandInk,
                            ).copyWith(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          textAlign: centerTitle
                              ? TextAlign.center
                              : TextAlign.start,
                          style: BrandTypography.caption(
                            color: BrandColors.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                ...?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Backward compatibility alias for existing code.
typedef DuoHeaderBar = ScreenHeader;
