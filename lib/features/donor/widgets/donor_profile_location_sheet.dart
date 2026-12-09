// ============================================================================
// BloodNorms | donor_profile_location_sheet.dart
// Location & alert preference configuration sheet for donor profile
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../services/donor_auth_service.dart';
import '../services/donor_profile_api_client.dart';
import 'out_of_station_switch_card.dart';

void showDonorProfileLocationSheet({
  required BuildContext context,
  required String donorId,
  required String currentCity,
  required String currentArea,
  required double currentRadiusKm,
  required bool currentIsAway,
  required void Function({
    required String city,
    required String area,
    required double travelRadiusKm,
    required bool isAway,
  })
  onSaved,
}) {
  final cityController = TextEditingController(
    text: currentCity == 'India' ? '' : currentCity,
  );
  final areaController = TextEditingController(text: currentArea);
  double tempRadius = currentRadiusKm;
  bool tempAway = currentIsAway;
  bool isSaving = false;

  const quickCities = [
    'Hyderabad',
    'Bengaluru',
    'Chennai',
    'Mumbai',
    'Delhi',
    'Visakhapatnam',
    'Vijayawada',
    'Rajahmundry',
    'Tirupati',
    'Pune',
  ];

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: BrandColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 4,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: BrandColors.primaryTint,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusInput,
                            ),
                          ),
                          child: const Icon(
                            Iconsax.location,
                            color: BrandColors.primaryAction,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Location & Alert Preferences',
                            style: BrandTypography.title3(
                              color: BrandColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Iconsax.close_circle5,
                      color: BrandColors.textMuted,
                    ),
                    onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Set your city, neighborhood, and travel radius anywhere across India.',
                style: BrandTypography.caption(
                  color: BrandColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              Text(
                'City / Town',
                style: BrandTypography.fieldLabel(
                  color: BrandColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: cityController,
                onChanged: (_) => setSheetState(() {}),
                decoration: const InputDecoration(
                  hintText:
                      'Type any city in India (e.g. Visakhapatnam, Guntur, Pune)',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                style: BrandTypography.body(color: BrandColors.textPrimary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: quickCities.map((city) {
                  final isSel =
                      cityController.text.trim().toLowerCase() ==
                      city.toLowerCase();
                  return ChoiceChip(
                    label: Text(
                      city,
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12,
                        fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                        color: isSel ? Colors.white : BrandColors.textPrimary,
                      ),
                    ),
                    selected: isSel,
                    selectedColor: BrandColors.primaryAction,
                    backgroundColor: BrandColors.surfaceSoft,
                    checkmarkColor: Colors.white,
                    onSelected: (_) =>
                        setSheetState(() => cityController.text = city),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              Text(
                'Area / Neighborhood',
                style: BrandTypography.fieldLabel(
                  color: BrandColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: areaController,
                decoration: const InputDecoration(
                  hintText: 'e.g. MVP Colony, Banjara Hills, Danavaipeta',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                style: BrandTypography.body(color: BrandColors.textPrimary),
              ),
              const SizedBox(height: 16),

              Text(
                'Maximum Travel Radius',
                style: BrandTypography.fieldLabel(
                  color: BrandColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'You will NOT receive alerts for drives beyond this distance.',
                style: BrandTypography.caption(
                  color: BrandColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [3.0, 5.0, 10.0, 15.0, 25.0, 50.0].map((r) {
                  final isSel = tempRadius == r;
                  return ChoiceChip(
                    label: Text(
                      '${r.toInt()} km',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 12,
                        fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                        color: isSel
                            ? BrandColors.primaryAction
                            : BrandColors.textPrimary,
                      ),
                    ),
                    selected: isSel,
                    selectedColor: BrandColors.primaryTint,
                    backgroundColor: BrandColors.surfaceSoft,
                    side: BorderSide(
                      color: isSel
                          ? BrandColors.primaryAction
                          : BrandColors.borderSubtle,
                    ),
                    onSelected: (_) => setSheetState(() => tempRadius = r),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              OutOfStationSwitchCard(
                isAway: tempAway,
                onChanged: (v) => setSheetState(() => tempAway = v),
              ),
              const SizedBox(height: 20),

              AppPillButton(
                label: 'Save Preferences',
                icon: Iconsax.tick_circle,
                isFullWidth: true,
                isLoading: isSaving,
                onPressed: isSaving
                    ? null
                    : () async {
                        final rawCity = cityController.text.trim();
                        if (rawCity.isEmpty) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Please enter your city or town before saving.',
                              ),
                              backgroundColor: BrandColors.statusWarning,
                            ),
                          );
                          return;
                        }

                        setSheetState(() => isSaving = true);
                        final finalArea = areaController.text.trim().isEmpty
                            ? rawCity
                            : areaController.text.trim();

                        final editToken = await DonorAuthService.getEditToken();
                        bool savedOk = false;
                        if (editToken != null) {
                          final apiRes =
                              await DonorProfileApiClient.saveProfile(
                                token: editToken,
                                updates: {
                                  'city': rawCity,
                                  'area': finalArea,
                                  'travel_radius_km': tempRadius.toInt(),
                                  'is_away': tempAway,
                                },
                              );
                          savedOk = apiRes.ok;
                        }

                        if (!savedOk) {
                          savedOk = await SupabaseService()
                              .updateDonorLocationPreferences(
                                donorId: donorId,
                                city: rawCity,
                                area: finalArea,
                                travelRadiusKm: tempRadius,
                                isAway: tempAway,
                              );
                        }

                        if (!savedOk) {
                          if (ctx.mounted)
                            setSheetState(() => isSaving = false);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not save preferences to database. Please try again.',
                                ),
                                backgroundColor: BrandColors.statusError,
                              ),
                            );
                          }
                          return;
                        }

                        onSaved(
                          city: rawCity,
                          area: finalArea,
                          travelRadiusKm: tempRadius,
                          isAway: tempAway,
                        );
                        if (ctx.mounted && Navigator.canPop(ctx)) {
                          Navigator.pop(ctx);
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Location & regional alert preferences updated!',
                              ),
                              duration: Duration(seconds: 2),
                              backgroundColor: BrandColors.statusSuccess,
                            ),
                          );
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(() {
    cityController.dispose();
    areaController.dispose();
  });
}
