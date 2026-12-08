// ============================================================================
// BloodNorms | screen_header.dart
// Apple iOS-style navigation header bar with accessible 44x44 back action
// and thin hairline divider.
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

class ScreenHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBackButton;
  final Widget? leading;
  final List<Widget>? trailing;
  final VoidCallback? onBackOverride;
  final bool centerTitle;
  final TextStyle? titleStyle;

  const ScreenHeader({
    super.key,
    required this.title,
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

    final effectiveLeading = leading ??
        (shouldShowBack
            ? Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Semantics(
                  button: true,
                  label: 'Back',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                      onTap: onBackOverride ??
                          () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/');
                            }
                          },
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: BrandColors.surfaceSoft,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: BrandColors.borderSubtle,
                              width: 1.0,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              CupertinoIcons.back,
                              size: 18,
                              color: BrandColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : null);

    return Container(
      decoration: BoxDecoration(
        color: BrandColors.background.withValues(alpha: 0.98),
        border: const Border(
          bottom: BorderSide(
            color: BrandColors.borderSubtle,
            width: 0.75,
          ),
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
                  child: Text(
                    title,
                    textAlign: centerTitle ? TextAlign.center : TextAlign.start,
                    style: titleStyle ??
                        BrandTypography.title(color: BrandColors.textPrimary)
                            .copyWith(fontSize: 18, fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
