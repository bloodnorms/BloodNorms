// ============================================================================
// BloodNorms | quantity_stepper.dart
// Clean, iOS-inspired stepper component with accessible touch targets
// Physical +/- crimson circular buttons and tabular units counter
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

class QuantityStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const QuantityStepper({
    super.key,
    required this.value,
    this.min = 1,
    this.max = 10,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final canDecrement = value > min;
    final canIncrement = value < max;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _StepperCircleButton(
          icon: Iconsax.minus,
          semanticLabel: 'Decrease units',
          isEnabled: canDecrement,
          onTap: () {
            if (canDecrement) onChanged(value - 1);
          },
        ),
        Flexible(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
            decoration: BoxDecoration(
              color: BrandColors.background,
              borderRadius: BorderRadius.circular(BrandColors.radiusCard),
              border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
              boxShadow: BrandColors.shadowSubtle,
            ),
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: BrandColors.motionFast,
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: Tween<double>(begin: 0.85, end: 1.0).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: Text(
                        '$value',
                        key: ValueKey<int>(value),
                        style: BrandTypography.metric(
                          color: BrandColors.brandInk,
                          fontSize: 42,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Iconsax.drop3,
                      color: BrandColors.primaryAction,
                      size: 28,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  value == 1 ? 'UNIT NEEDED' : 'UNITS NEEDED',
                  style: BrandTypography.sectionHeader(
                    color: BrandColors.textSecondary,
                  ).copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        _StepperCircleButton(
          icon: Iconsax.add,
          semanticLabel: 'Increase units',
          isEnabled: canIncrement,
          onTap: () {
            if (canIncrement) onChanged(value + 1);
          },
        ),
      ],
    );
  }
}

class _StepperCircleButton extends StatefulWidget {
  final IconData icon;
  final String semanticLabel;
  final bool isEnabled;
  final VoidCallback onTap;

  const _StepperCircleButton({
    required this.icon,
    required this.semanticLabel,
    required this.isEnabled,
    required this.onTap,
  });

  @override
  State<_StepperCircleButton> createState() => _StepperCircleButtonState();
}

class _StepperCircleButtonState extends State<_StepperCircleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.isEnabled,
      label: widget.semanticLabel,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 100),
        scale: _pressed ? 0.92 : 1.0,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.isEnabled
                ? () {
                    HapticFeedback.selectionClick();
                    widget.onTap();
                  }
                : null,
            onHighlightChanged: (p) {
              if (mounted) setState(() => _pressed = p);
            },
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 100),
              opacity: !widget.isEnabled ? 0.35 : 1.0,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: widget.isEnabled
                      ? BrandColors.primaryAction
                      : BrandColors.surfaceDisabled,
                  shape: BoxShape.circle,
                  boxShadow: widget.isEnabled
                      ? BrandColors.shadowCrimson
                      : null,
                ),
                child: Center(
                  child: Icon(
                    widget.icon,
                    size: 22,
                    color: widget.isEnabled
                        ? Colors.white
                        : BrandColors.textDisabled,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Backward compatibility alias for existing code.
typedef DuoStepper = QuantityStepper;
