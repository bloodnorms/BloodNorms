// ============================================================================
// BloodNorms | cockpit_kpi_cards_row.dart
// Modern Minimal Dashboard KPI Metric Cards Horizontal Row
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import '../../../shared/models/blood_bank_model.dart';
import '../../../shared/models/camp_model.dart';
import '../../../shared/widgets/app_stat_card.dart';

class CockpitKPICardsRow extends StatelessWidget {
  final List<Map<String, dynamic>> liveRequests;
  final List<BloodBankModel> banksList;
  final List<Map<String, dynamic>> donorsList;
  final List<CampModel> campsList;
  final Map<String, dynamic> dailySpend;

  const CockpitKPICardsRow({
    super.key,
    required this.liveRequests,
    required this.banksList,
    required this.donorsList,
    required this.campsList,
    required this.dailySpend,
  });

  @override
  Widget build(BuildContext context) {
    final activeCrises = liveRequests
        .where((r) => r['status'] == 'searching')
        .length;
    final totalStock = banksList.fold<int>(0, (sum, b) => sum + b.stockUnits);
    final spendRaw =
        dailySpend['total_spend_inr'] ?? dailySpend['total_cost_inr'] ?? 0;
    final spendAmount = spendRaw is num
        ? (spendRaw == spendRaw.roundToDouble()
              ? spendRaw.toInt().toString()
              : spendRaw.toStringAsFixed(2))
        : spendRaw.toString();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          AppStatCard(
            label: 'Active donors',
            value: '${donorsList.length}',
            trendText: 'Verified registry',
            icon: Iconsax.profile_2user5,
          ),
          const SizedBox(width: 12),
          AppStatCard(
            label: 'Active crises',
            value: '$activeCrises',
            trendText: 'Live radar',
            icon: Iconsax.heart,
          ),
          const SizedBox(width: 12),
          AppStatCard(
            label: 'Blood centers',
            value: '${banksList.length}',
            trendText: 'Pan-India live',
            icon: Iconsax.building_4,
          ),
          const SizedBox(width: 12),
          AppStatCard(
            label: 'Units in stock',
            value: '$totalStock',
            trendText: '8 blood groups',
            icon: Iconsax.drop,
          ),
          const SizedBox(width: 12),
          AppStatCard(
            label: 'Drives scheduled',
            value: '${campsList.length}',
            trendText: 'Upcoming drives',
            icon: Iconsax.calendar_1,
          ),
          const SizedBox(width: 12),
          AppStatCard(
            label: 'Telecom spend',
            value: '₹$spendAmount',
            trendText: 'Daily ledger',
            icon: Iconsax.money_2,
          ),
        ],
      ),
    );
  }
}
