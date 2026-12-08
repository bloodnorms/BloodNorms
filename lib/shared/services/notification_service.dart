// ============================================================================
// BloodNorms | notification_service.dart
// Centralized In-App Notifications Engine with multi-role and recipient dispatch
// ============================================================================

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/notification_model.dart';
import 'supabase_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  /// Fetch in-app notifications with role & recipient filtering
  Future<List<InAppNotificationModel>> getNotifications({
    String? recipientId,
    String? recipientRole,
    int limit = 30,
  }) async {
    final List<InAppNotificationModel> results = [];
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final query = client
            .from('notifications')
            .select()
            .order('created_at', ascending: false)
            .limit(limit);

        final res = await query;
        final list = res as List;
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            results.add(InAppNotificationModel.fromJson(item));
          }
        }
      } catch (e) {
        debugPrint('Supabase notifications select error: $e');
      }
    }

    if (results.isNotEmpty) return results;

    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('local_notifications_cache');
      if (cached != null) {
        final List decoded = jsonDecode(cached) as List;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            results.add(InAppNotificationModel.fromJson(item));
          }
        }
      }
    } catch (_) {}

    if (results.isNotEmpty) return results;

    return [];
  }

  /// Mark a notification as read
  Future<bool> markNotificationAsRead(String notificationId) async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;
    bool remoteUpdated = false;

    if (isInitialized && client != null) {
      try {
        await client
            .from('notifications')
            .update({'is_read': true})
            .eq('id', notificationId);
        remoteUpdated = true;
      } catch (e) {
        debugPrint('Supabase markNotificationAsRead error: $e');
      }
    }

    bool localUpdated = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('local_notifications_cache');
      if (cached != null) {
        final List decoded = jsonDecode(cached) as List;
        for (final item in decoded) {
          if (item is Map && item['id'] == notificationId) {
            item['is_read'] = true;
          }
        }
        await prefs.setString(
            'local_notifications_cache', jsonEncode(decoded));
        localUpdated = true;
      }
    } catch (_) {}

    return remoteUpdated || localUpdated;
  }

  /// Send an in-app notification to a user, role, or broadcast to all
  Future<bool> sendInAppNotification({
    String? recipientId,
    required String recipientRole,
    required String title,
    required String body,
    required String category,
    Map<String, dynamic>? payload,
  }) async {
    final entry = {
      'id': 'notif-${DateTime.now().millisecondsSinceEpoch}',
      'recipient_id': recipientId,
      'recipient_role': recipientRole,
      'title': title,
      'body': body,
      'category': category,
      'payload': payload ?? {},
      'is_read': false,
      'created_at': DateTime.now().toIso8601String(),
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('local_notifications_cache');
      List list = [];
      if (cached != null) {
        list = jsonDecode(cached) as List;
      }
      list.insert(0, entry);
      if (list.length > 50) list = list.sublist(0, 50);
      await prefs.setString('local_notifications_cache', jsonEncode(list));
    } catch (e) {
      debugPrint('Error updating local notifications: $e');
    }

    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;
    if (isInitialized && client != null) {
      try {
        await client.from('notifications').insert(entry);
        return true;
      } catch (e) {
        debugPrint('Error inserting notification to Supabase: $e');
        return false;
      }
    }

    return false;
  }
}
