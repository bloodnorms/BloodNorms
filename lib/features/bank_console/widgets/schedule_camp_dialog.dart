// ============================================================================
// BloodNorms | schedule_camp_dialog.dart
// Schedule Blood Drive Dialog for Blood Bank Console
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';

void showScheduleCampDialog({
  required BuildContext context,
  required String selectedBankId,
  required VoidCallback onCampUpdated,
  required void Function(String message) onShowToast,
}) {
  final titleCtrl = TextEditingController();
  final venueCtrl = TextEditingController();
  final areaCtrl = TextEditingController();
  String selectedCity = 'Hyderabad';
  int capacity = 100;
  double radiusKm = 10.0;
  bool isSaving = false;
  String? errorMsg;

  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: BrandColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: BrandColors.primaryTint,
                borderRadius: BorderRadius.circular(10),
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
                'Schedule Blood Drive',
                style: BrandTypography.title3(color: BrandColors.textPrimary),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Camp Title',
                  hintText: 'e.g. Community Voluntary Blood Drive',
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(
                  fontFamily: BrandTypography.fontFamily,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: venueCtrl,
                decoration: const InputDecoration(
                  labelText: 'Venue / Hall Name',
                  hintText: 'e.g. Town Hall / College Auditorium',
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(
                  fontFamily: BrandTypography.fontFamily,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: selectedCity,
                      decoration: const InputDecoration(
                        labelText: 'City',
                        border: OutlineInputBorder(),
                      ),
                      items:
                          [
                                'Hyderabad',
                                'Bengaluru',
                                'Chennai',
                                'Mumbai',
                                'Delhi',
                                'Kolkata',
                                'Pune',
                                'Visakhapatnam',
                                'Vijayawada',
                                'Kakinada',
                                'Rajahmundry',
                              ]
                              .map(
                                (c) =>
                                    DropdownMenuItem(value: c, child: Text(c)),
                              )
                              .toList(),
                      onChanged: (v) =>
                          setDialogState(() => selectedCity = v ?? 'Hyderabad'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: areaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Locality / Area',
                        hintText: 'e.g. Madhapur',
                        border: OutlineInputBorder(),
                      ),
                      style: const TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: capacity,
                      decoration: const InputDecoration(
                        labelText: 'Target Capacity',
                        border: OutlineInputBorder(),
                      ),
                      items: [50, 100, 150, 200, 300, 500]
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text('$c Units'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setDialogState(() => capacity = v ?? 100),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<double>(
                      initialValue: radiusKm,
                      decoration: const InputDecoration(
                        labelText: 'Target Radius',
                        border: OutlineInputBorder(),
                      ),
                      items: [5.0, 10.0, 15.0, 25.0]
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text('${r.toInt()} KM'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setDialogState(() => radiusKm = v ?? 10.0),
                    ),
                  ),
                ],
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorMsg!,
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    color: BrandColors.statusError,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: isSaving ? null : () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(
                fontFamily: BrandTypography.fontFamily,
                color: BrandColors.textSecondary,
              ),
            ),
          ),
          AppPillButton(
            label: 'Schedule Drive',
            height: 40,
            isLoading: isSaving,
            variant: AppPillButtonVariant.primary,
            onPressed: isSaving
                ? null
                : () async {
                    final title = titleCtrl.text.trim();
                    final venue = venueCtrl.text.trim();
                    final area = areaCtrl.text.trim();
                    if (title.length < 3 ||
                        venue.length < 2 ||
                        area.length < 2) {
                      setDialogState(() {
                        errorMsg = 'Enter valid title, venue, and locality.';
                      });
                      return;
                    }
                    setDialogState(() {
                      isSaving = true;
                      errorMsg = null;
                    });
                    final startsAt = DateTime.now().add(
                      const Duration(days: 3, hours: 9),
                    );
                    final endsAt = startsAt.add(const Duration(hours: 6));

                    final ok = await SupabaseService().createCamp(
                      bankId: selectedBankId.isEmpty ? null : selectedBankId,
                      title: title,
                      venue: venue,
                      area: area,
                      city: selectedCity,
                      startsAt: startsAt,
                      endsAt: endsAt,
                      capacity: capacity,
                      targetRadiusKm: radiusKm,
                    );
                    if (!ctx.mounted) return;
                    if (ok) {
                      Navigator.pop(ctx);
                      onCampUpdated();
                      onShowToast('Blood drive scheduled in $selectedCity!');
                    } else {
                      setDialogState(() {
                        isSaving = false;
                        errorMsg =
                            'Could not geocode "$area, $selectedCity" or save camp.';
                      });
                    }
                  },
          ),
        ],
      ),
    ),
  ).whenComplete(() {
    titleCtrl.dispose();
    venueCtrl.dispose();
    areaCtrl.dispose();
  });
}
