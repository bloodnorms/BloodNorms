// ============================================================================
// BloodNorms | bank_camps_tab_view.dart
// Blood Bank Console: Camps Management Tab (Drives, Check-In, Broadcast)
// Modular Tab Composing Camp Cards, Schedule Dialog, and Check-In Sheets
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/models/camp_model.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import 'bank_broadcast_sheet.dart';
import 'bank_camp_card.dart';
import 'camp_checkin_sheet.dart';
import 'camp_roster_sheet.dart';
import 'schedule_camp_dialog.dart';

class BankCampsTabView extends StatelessWidget {
  final List<CampModel> bankCamps;
  final bool isLoadingCamps;
  final String selectedBankId;
  final VoidCallback onCampUpdated;
  final void Function(String message) onShowToast;

  const BankCampsTabView({
    super.key,
    required this.bankCamps,
    required this.isLoadingCamps,
    required this.selectedBankId,
    required this.onCampUpdated,
    required this.onShowToast,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(
        title: 'Camp Management',
        showBackButton: false,
        trailing: [
          IconButton(
            onPressed: () => showScheduleCampDialog(
              context: context,
              selectedBankId: selectedBankId,
              onCampUpdated: onCampUpdated,
              onShowToast: onShowToast,
            ),
            icon: const Icon(
              Iconsax.add_circle5,
              size: 26,
              color: BrandColors.primaryAction,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: isLoadingCamps
            ? const Center(
                child: CircularProgressIndicator(
                  color: BrandColors.primaryAction,
                ),
              )
            : ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                children: [
                  const SpeechBubble(
                    icon: Iconsax.calendar_add,
                    text:
                        'Blood donation drives bring communities together. Organize camps and track donor RSVPs in Supabase!',
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Scheduled Camps',
                              style: BrandTypography.title2(
                                color: BrandColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${bankCamps.length} drive${bankCamps.length == 1 ? '' : 's'} active',
                              style: BrandTypography.caption(
                                color: BrandColors.primaryAction,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => showScheduleCampDialog(
                          context: context,
                          selectedBankId: selectedBankId,
                          onCampUpdated: onCampUpdated,
                          onShowToast: onShowToast,
                        ),
                        icon: const Icon(
                          Iconsax.add,
                          size: 16,
                          color: BrandColors.primaryAction,
                        ),
                        label: const Text(
                          'Schedule',
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: BrandColors.primaryAction,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                            color: BrandColors.primaryAction,
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusPill,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (bankCamps.isEmpty)
                    AppEmptyState(
                      icon: Iconsax.calendar_1,
                      title: 'No Blood Drives Scheduled',
                      description:
                          'Tap "Schedule" above to create a verified donation drive and invite donors within radius.',
                      actionLabel: 'Schedule Drive',
                      onAction: () => showScheduleCampDialog(
                        context: context,
                        selectedBankId: selectedBankId,
                        onCampUpdated: onCampUpdated,
                        onShowToast: onShowToast,
                      ),
                    )
                  else
                    ...bankCamps.map(
                      (camp) => BankCampCard(
                        camp: camp,
                        onCheckIn: () => showCampCheckInSheet(
                          context: context,
                          camp: camp,
                          onCampUpdated: onCampUpdated,
                          onShowToast: onShowToast,
                        ),
                        onRoster: () =>
                            showCampRosterSheet(context: context, camp: camp),
                        onBroadcast: () => showBankBroadcastSheet(
                          context: context,
                          camp: camp,
                          onShowToast: onShowToast,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
