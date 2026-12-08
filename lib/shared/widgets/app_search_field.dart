// ============================================================================
// BloodNorms | shared/widgets/app_search_field.dart
//
// iOS-inspired search bar with crisp Cupertino icon, live clear control,
// and accessible 44px minimum height.
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

/// Accessible pill-shaped iOS search input.
class AppSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final String hintText;
  final double height;

  const AppSearchField({
    super.key,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.hintText = 'Search...',
    this.height = 44.0,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveHeight =
        height < BrandColors.minTouchTarget ? BrandColors.minTouchTarget : height;

    return Container(
      height: effectiveHeight,
      decoration: BoxDecoration(
        color: BrandColors.surfaceSoft,
        borderRadius: BorderRadius.circular(BrandColors.radiusInput),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(
            CupertinoIcons.search,
            size: 18,
            color: BrandColors.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: BrandTypography.body(color: BrandColors.textPrimary),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: BrandTypography.body(color: BrandColors.textMuted),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
              ),
            ),
          ),
          if (controller != null)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller!,
              builder: (_, value, _) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return InkWell(
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                  onTap: () {
                    controller?.clear();
                    onChanged?.call('');
                    onClear?.call();
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      CupertinoIcons.clear_circled_solid,
                      size: 18,
                      color: BrandColors.textMuted,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

