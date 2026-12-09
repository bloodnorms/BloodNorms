// ============================================================================
// BloodNorms | shared/widgets/app_search_field.dart
//
// Rapido-inspired geometric search input with active focus ring, crisp Iconsax
// vector icon, live clear control, and 46px accessible height.
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

/// Accessible Rapido-style search input.
class AppSearchField extends StatefulWidget {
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
    this.height = 46.0,
  });

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted) setState(() => _isFocused = _focusNode.hasFocus);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveHeight = widget.height < BrandColors.minTouchTarget
        ? BrandColors.minTouchTarget
        : widget.height;

    return AnimatedContainer(
      duration: BrandColors.motionFast,
      height: effectiveHeight,
      decoration: BoxDecoration(
        color: _isFocused ? BrandColors.background : BrandColors.surfaceSoft,
        borderRadius: BorderRadius.circular(BrandColors.radiusInput),
        border: Border.all(
          color: _isFocused
              ? BrandColors.primaryAction
              : BrandColors.borderSubtle,
          width: _isFocused ? 1.5 : 1.0,
        ),
        boxShadow: _isFocused ? BrandColors.shadowSubtle : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Icon(
            Iconsax.search_normal_1,
            size: 18,
            color: _isFocused
                ? BrandColors.primaryAction
                : BrandColors.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              style: BrandTypography.body(color: BrandColors.brandInk),
              decoration: InputDecoration(
                hintText: widget.hintText,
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
          if (widget.controller != null)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.controller!,
              builder: (_, value, _) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return InkWell(
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                  onTap: () {
                    widget.controller?.clear();
                    widget.onChanged?.call('');
                    widget.onClear?.call();
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Iconsax.close_circle5,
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
