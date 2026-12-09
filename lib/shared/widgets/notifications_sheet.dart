// ============================================================================
// BloodNorms | notifications_sheet.dart
// iOS-style in-app notifications announcement bottom sheet
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';
import 'action_button.dart';
import 'notification_item_tile.dart';

export 'notification_item_tile.dart';

void showNotificationsSheet(
  BuildContext context, {
  required List<InAppNotificationModel> notifications,
  required Future<void> Function() onRefresh,
  required Future<void> Function(String id) onMarkRead,
}) {
  final readOverrides = <String>{};

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final effectiveList = notifications
            .map(
              (n) => readOverrides.contains(n.id)
                  ? InAppNotificationModel(
                      id: n.id,
                      recipientId: n.recipientId,
                      recipientRole: n.recipientRole,
                      title: n.title,
                      body: n.body,
                      category: n.category,
                      payload: n.payload,
                      isRead: true,
                      createdAt: n.createdAt,
                    )
                  : n,
            )
            .toList();
        final unreadCount = effectiveList.where((n) => !n.isRead).length;

        return SafeArea(
          top: false,
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: BrandColors.primaryTint,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: BrandColors.primaryBorderTint,
                                width: 1.0,
                              ),
                            ),
                            child: const Icon(
                              Iconsax.notification5,
                              color: BrandColors.primaryAction,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Notifications',
                                style: BrandTypography.title(
                                  color: BrandColors.textPrimary,
                                ),
                              ),
                              Text(
                                '$unreadCount unread alerts',
                                style: BrandTypography.label(
                                  color: BrandColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (unreadCount > 0)
                        TextButton(
                          onPressed: () async {
                            for (final n in effectiveList) {
                              if (!n.isRead) {
                                readOverrides.add(n.id);
                                await onMarkRead(n.id);
                              }
                            }
                            await onRefresh();
                            if (ctx.mounted) setSheetState(() {});
                          },
                          child: Text(
                            'Mark all read',
                            style: BrandTypography.fieldLabel(
                              color: BrandColors.primaryAction,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: BrandColors.borderSubtle),
                  const SizedBox(height: 8),
                  Expanded(
                    child: effectiveList.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Iconsax.notification_bing,
                                  size: 44,
                                  color: BrandColors.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No announcements right now',
                                  style: BrandTypography.title(
                                    color: BrandColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'You will see live blood emergency alerts here.',
                                  style: BrandTypography.label(
                                    color: BrandColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: effectiveList.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: BrandColors.borderSubtle,
                            ),
                            itemBuilder: (_, i) {
                              final n = effectiveList[i];
                              return NotificationItemTile(
                                notification: n,
                                onTap: () async {
                                  if (!n.isRead) {
                                    readOverrides.add(n.id);
                                    if (ctx.mounted) setSheetState(() {});
                                    await onMarkRead(n.id);
                                    await onRefresh();
                                  }
                                },
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  ActionButton(
                    label: 'Close',
                    variant: ActionButtonVariant.primary,
                    height: 46,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
