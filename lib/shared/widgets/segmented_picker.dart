// ============================================================================
// BloodNorms | shared/widgets/segmented_picker.dart
//
// Apple iOS sliding segmented control with crisp elevated white thumb
// and crimson active icon/label styling.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

class SegmentItem<T> {
  final T value;
  final String label;
  final IconData? icon;

  const SegmentItem({required this.value, required this.label, this.icon});
}

/// Backward compatibility alias
typedef DuoSegmentItem<T> = SegmentItem<T>;

class SegmentedPicker<T> extends StatelessWidget {
  final List<SegmentItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onValueChanged;
  final Color activeColor;
  final Color activeShadowColor;

  const SegmentedPicker({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onValueChanged,
    this.activeColor = BrandColors.primaryAction,
    this.activeShadowColor = Colors.transparent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: BrandColors.surfaceMuted,
        borderRadius: BorderRadius.circular(BrandColors.radiusInput),
        border: Border.all(color: BrandColors.borderSubtle, width: 0.75),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.max,
        children: items.map((item) {
          final isSelected = item.value == selectedValue;

          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: item.label,
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  BrandColors.radiusInput - 2,
                ),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onValueChanged(item.value);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  constraints: const BoxConstraints(minHeight: 38),
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? BrandColors.background
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(
                      BrandColors.radiusInput - 2,
                    ),
                    border: isSelected
                        ? Border.all(
                            color: BrandColors.borderSubtle,
                            width: 1.0,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (item.icon != null) ...[
                        Icon(
                          item.icon,
                          size: 16,
                          color: isSelected
                              ? activeColor
                              : BrandColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          item.label,
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontFamilyFallback: BrandTypography.fontFallbacks,
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: isSelected
                                ? activeColor
                                : BrandColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
