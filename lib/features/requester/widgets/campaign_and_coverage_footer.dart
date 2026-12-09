// ============================================================================
// BloodNorms | campaign_and_coverage_footer.dart
// Voluntary Blood Donation Campaign Banner & Pan-India Coverage Footer
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class _CampaignSlide {
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color iconColor;
  final String title;
  final String subtitle;

  const _CampaignSlide({
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });
}

class CampaignAndCoverageFooter extends StatefulWidget {
  const CampaignAndCoverageFooter({super.key});

  @override
  State<CampaignAndCoverageFooter> createState() =>
      _CampaignAndCoverageFooterState();
}

class _CampaignAndCoverageFooterState extends State<CampaignAndCoverageFooter> {
  final PageController _pageController = PageController();
  int _activeSlide = 0;

  static const List<_CampaignSlide> _slides = [
    _CampaignSlide(
      icon: Iconsax.heart5,
      bgColor: BrandColors.primaryTint,
      borderColor: BrandColors.primaryBorderTint,
      iconColor: BrandColors.primaryAction,
      title: 'National Voluntary Blood Donation',
      subtitle: 'One drop of humanity. Give blood voluntarily, save lives.',
    ),
    _CampaignSlide(
      icon: Iconsax.shield_tick5,
      bgColor: BrandColors.accentTint,
      borderColor: Color(0x33007AFF),
      iconColor: BrandColors.accent,
      title: 'Privacy-First Masked Matching',
      subtitle:
          'Phones stay masked until a volunteer explicitly accepts your alert.',
    ),
    _CampaignSlide(
      icon: Iconsax.activity5,
      bgColor: BrandColors.statusSuccessTint,
      borderColor: Color(0x3334C759),
      iconColor: BrandColors.statusSuccess,
      title: 'Blood Banks + Verified Donors',
      subtitle:
          'Check nearby public & partner blood banks first, then alert donors.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 92,
          child: PageView.builder(
            controller: _pageController,
            itemCount: _slides.length,
            onPageChanged: (index) => setState(() => _activeSlide = index),
            itemBuilder: (context, index) {
              final slide = _slides[index];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: slide.bgColor,
                  borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                  border: Border.all(color: slide.borderColor, width: 1.0),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: BrandColors.background,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          slide.icon,
                          size: 20,
                          color: slide.iconColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slide.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: BrandColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            slide.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 11.5,
                              color: BrandColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_slides.length, (i) {
            final isActive = i == _activeSlide;
            return GestureDetector(
              onTap: () {
                _pageController.animateToPage(
                  i,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: isActive ? 18 : 6,
                height: 5,
                decoration: BoxDecoration(
                  color: isActive
                      ? BrandColors.brandInk
                      : BrandColors.borderStrong,
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),
        Center(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: BrandColors.background,
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                  border: Border.all(
                    color: BrandColors.borderSubtle,
                    width: 1.0,
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Iconsax.global,
                      size: 14,
                      color: BrandColors.primaryAction,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Pan-India Live Emergency Network · Instant WhatsApp & Call',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: BrandTypography.fontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: BrandColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                '#BloodNorms',
                style: BrandTypography.display(color: BrandColors.textDisabled)
                    .copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Made for India  •  Voluntary & 100% Free',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: BrandTypography.fontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: BrandColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
