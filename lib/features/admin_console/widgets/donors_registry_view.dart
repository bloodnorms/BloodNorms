// ============================================================================
// BloodNorms | donors_registry_view.dart
// Modern Minimal Donors Directory DataTable & Location Preferences
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/app_search_field.dart';
import 'donors_location_distribution_card.dart';

class DonorsRegistryView extends StatefulWidget {
  final String subPage; // 'donors_list' | 'donors_location'
  final List<Map<String, dynamic>> donorsList;
  final void Function(String donorId, String currentState) onToggleDonorPause;
  final void Function(String message) onShowToast;

  const DonorsRegistryView({
    super.key,
    required this.subPage,
    required this.donorsList,
    required this.onToggleDonorPause,
    required this.onShowToast,
  });

  @override
  State<DonorsRegistryView> createState() => _DonorsRegistryViewState();
}

class _DonorsRegistryViewState extends State<DonorsRegistryView> {
  final TextEditingController _searchController = TextEditingController();
  String _activeFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.subPage == 'donors_location') {
      return DonorsLocationDistributionCard(donorsList: widget.donorsList);
    }
    return _buildDonorsListPage();
  }

  Widget _buildDonorsListPage() {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.donorsList.where((d) {
      final name = (d['full_name'] ?? d['first_name'] ?? '')
          .toString()
          .toLowerCase();
      final bg = (d['blood_group'] ?? '').toString().toLowerCase();
      final matchesQuery = name.contains(query) || bg.contains(query);
      if (_activeFilter == 'All') return matchesQuery;
      if (_activeFilter == 'Active')
        return matchesQuery && d['state'] == 'active';
      if (_activeFilter == 'Paused')
        return matchesQuery && d['state'] != 'active';
      return matchesQuery;
    }).toList();

    return Container(
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ['All', 'Active', 'Paused'].map((tab) {
                    final isSel = _activeFilter == tab;
                    return GestureDetector(
                      onTap: () => setState(() => _activeFilter = tab),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isSel
                              ? BrandColors.primaryAction
                              : BrandColors.surfaceSoft,
                          borderRadius: BorderRadius.circular(
                            BrandColors.radiusPill,
                          ),
                          border: Border.all(
                            color: isSel
                                ? BrandColors.primaryAction
                                : BrandColors.borderSubtle,
                            width: 1.0,
                          ),
                        ),
                        child: Text(
                          tab,
                          style: TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 12,
                            fontWeight: isSel
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: isSel
                                ? Colors.white
                                : BrandColors.textPrimary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                Text(
                  '${filtered.length} donors registered',
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    color: BrandColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AppSearchField(
              controller: _searchController,
              hintText: 'Search donors by name or blood group...',
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: BrandColors.borderSubtle),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: AppEmptyState(
                icon: Iconsax.profile_2user,
                title: 'No matching donors',
                description:
                    'No donors match your active filter or search query.',
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(
                  BrandColors.surfaceSoft,
                ),
                columns: const [
                  DataColumn(
                    label: Text(
                      'DONOR DETAILS',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'BLOOD GROUP',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'STATUS',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'ZONE / RADIUS',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'ACTIONS',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                rows: filtered.map((d) {
                  final id = d['id']?.toString() ?? '';
                  final name = d['full_name'] ?? d['first_name'] ?? 'Donor';
                  final phone = d['phone'] ?? '';
                  final bg = d['blood_group'] ?? '—';
                  final state = d['state'] ?? 'active';
                  final isPaused = state != 'active';
                  final radius =
                      d['max_travel_km'] ?? d['travel_radius_km'] ?? 10;
                  final city = d['city'] ?? 'Unspecified';

                  return DataRow(
                    cells: [
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontFamily: BrandTypography.fontFamily,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              phone,
                              style: const TextStyle(
                                fontFamily: BrandTypography.fontFamily,
                                fontSize: 11,
                                color: BrandColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: BrandColors.accentTint,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusPill,
                            ),
                          ),
                          child: Text(
                            bg,
                            style: const TextStyle(
                              color: BrandColors.accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isPaused
                                ? BrandColors.statusWarningTint
                                : BrandColors.statusSuccessTint,
                            borderRadius: BorderRadius.circular(
                              BrandColors.radiusPill,
                            ),
                          ),
                          child: Text(
                            isPaused ? 'Paused' : 'Active',
                            style: TextStyle(
                              color: isPaused
                                  ? BrandColors.statusWarning
                                  : BrandColors.statusSuccess,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          '$city ($radius km)',
                          style: const TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      DataCell(
                        AppPillButton(
                          label: isPaused ? 'Resume' : 'Pause',
                          variant: isPaused
                              ? AppPillButtonVariant.primary
                              : AppPillButtonVariant.secondary,
                          onPressed: () => widget.onToggleDonorPause(id, state),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
