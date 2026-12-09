// ============================================================================
// BloodNorms | shared/widgets/rapido_motion.dart
//
// Reusable Rapido-inspired motion, tactile press feedback, icon badge,
// live GPS/status pulse beacon, skeleton shimmer, and smooth route transitions.
// Respects platform reduced-motion settings automatically.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';

/// Builds a smooth Rapido-style horizontal slide + fade route transition page.
CustomTransitionPage<T> buildRapidoTransitionPage<T>({
  required GoRouterState state,
  required Widget child,
  bool slideUp = false,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final beginOffset = slideUp
          ? const Offset(0.0, 0.06)
          : const Offset(0.06, 0.0);
      return FadeTransition(
        opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curved),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Tactile press-scale card wrapper with crisp Rapido tap response.
class RapidoTapBounce extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;
  final BorderRadius? borderRadius;
  final bool enableHaptics;

  const RapidoTapBounce({
    super.key,
    required this.child,
    this.onTap,
    this.scaleDown = 0.97,
    this.borderRadius,
    this.enableHaptics = true,
  });

  @override
  State<RapidoTapBounce> createState() => _RapidoTapBounceState();
}

class _RapidoTapBounceState extends State<RapidoTapBounce> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final radius =
        widget.borderRadius ?? BorderRadius.circular(BrandColors.radiusCard);
    return AnimatedScale(
      scale: _pressed ? widget.scaleDown : 1.0,
      duration: BrandColors.motionFast,
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onTap == null
              ? null
              : () {
                  if (widget.enableHaptics) HapticFeedback.lightImpact();
                  widget.onTap!();
                },
          onHighlightChanged: (p) {
            if (mounted && widget.onTap != null) setState(() => _pressed = p);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// Smooth staggered entrance animation (fade + subtle upward glide).
class RapidoEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration delayStep;

  const RapidoEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.delayStep = const Duration(milliseconds: 35),
  });

  @override
  State<RapidoEntrance> createState() => _RapidoEntranceState();
}

class _RapidoEntranceState extends State<RapidoEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: BrandColors.motionBase,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }
    final delay = widget.delayStep * widget.index.clamp(0, 8);
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      Future.delayed(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Signature Rapido animated concentric pulse beacon for live GPS & emergency status.
class RapidoPulseBeacon extends StatefulWidget {
  final Color color;
  final double size;
  final Widget? centerChild;

  const RapidoPulseBeacon({
    super.key,
    this.color = BrandColors.iosBlue,
    this.size = 38,
    this.centerChild,
  });

  @override
  State<RapidoPulseBeacon> createState() => _RapidoPulseBeaconState();
}

class _RapidoPulseBeaconState extends State<RapidoPulseBeacon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!reduceMotion)
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = Curves.easeOut.transform(_controller.value);
                return Transform.scale(
                  scale: 0.45 + (0.6 * t),
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withValues(alpha: 0.28 * (1.0 - t)),
                    ),
                  ),
                );
              },
            ),
          widget.centerChild ??
              Container(
                width: widget.size * 0.46,
                height: widget.size * 0.46,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
              ),
        ],
      ),
    );
  }
}

/// Standardized Rapido squircle vector icon badge for clean visual consistency.
class RapidoIconBadge extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final Color? borderColor;
  final double size;
  final double iconSize;
  final double radius;

  const RapidoIconBadge({
    super.key,
    required this.icon,
    this.iconColor = BrandColors.primaryAction,
    this.bgColor = BrandColors.primaryTint,
    this.borderColor,
    this.size = 40,
    this.iconSize = 20,
    this.radius = BrandColors.radiusBadge,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(radius),
        border: borderColor != null
            ? Border.all(color: borderColor!, width: 1.0)
            : null,
      ),
      child: Center(
        child: Icon(icon, size: iconSize, color: iconColor),
      ),
    );
  }
}

/// Subtle Rapido shimmer placeholder box for async loading surfaces.
class RapidoSkeletonBox extends StatefulWidget {
  final double width;
  final double height;
  final double radius;

  const RapidoSkeletonBox({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.radius = 10,
  });

  @override
  State<RapidoSkeletonBox> createState() => _RapidoSkeletonBoxState();
}

class _RapidoSkeletonBoxState extends State<RapidoSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          BrandColors.surfaceMuted,
          BrandColors.surfaceSoft,
          _controller.value,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Crisp Rapido-style step tracker banner for multi-step emergency requests.
class RapidoStepTracker extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final String label;

  const RapidoStepTracker({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final progress = (currentStep / totalSteps).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      decoration: const BoxDecoration(
        color: BrandColors.background,
        border: Border(
          bottom: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: BrandColors.primaryTint,
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                ),
                child: Text(
                  'STEP $currentStep OF $totalSteps',
                  style: BrandTypography.sectionHeader(
                    color: BrandColors.primaryDark,
                  ).copyWith(fontSize: 10.5),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BrandTypography.label(
                    color: BrandColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(BrandColors.radiusPill),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: BrandColors.surfaceMuted,
              valueColor: const AlwaysStoppedAnimation<Color>(
                BrandColors.primaryAction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Smooth iOS-style curved bottom sheet with drag handle pill, dimmed backdrop,
/// safe-area insets, and responsive tablet/web max-width centering.
Future<T?> showIosBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 280),
      reverseDuration: Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (ctx) {
      final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
      return Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            width: double.infinity,
            margin: EdgeInsets.only(bottom: bottomInset),
            decoration: const BoxDecoration(
              color: BrandColors.background,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(
                top: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x1E000000),
                  blurRadius: 24,
                  offset: Offset(0, -6),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4.5,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: BrandColors.borderStrong,
                          borderRadius: BorderRadius.circular(
                            BrandColors.radiusPill,
                          ),
                        ),
                      ),
                    ),
                    builder(ctx),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
