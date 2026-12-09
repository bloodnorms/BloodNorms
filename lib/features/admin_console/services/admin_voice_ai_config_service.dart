// ============================================================================
// BloodNorms | admin_voice_ai_config_service.dart
// AI Voice Assistant Prompt Configuration, Daily Quotas & Dialogue Simulation
// ============================================================================

import 'package:flutter/foundation.dart';
import '../../../shared/services/supabase_service.dart';

class AdminVoiceAiConfigService {
  static final AdminVoiceAiConfigService _instance =
      AdminVoiceAiConfigService._internal();
  factory AdminVoiceAiConfigService() => _instance;
  AdminVoiceAiConfigService._internal();

  /// AI Voice Configuration & Training
  Future<Map<String, dynamic>> getAIVoiceConfig() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final promptRow = await client
            .from('app_settings')
            .select('value')
            .eq('key', 'ai_voice_system_prompt')
            .maybeSingle();

        final capRow = await client
            .from('app_settings')
            .select('value')
            .eq('key', 'ai_voice_daily_minutes_cap')
            .maybeSingle();

        final voiceVal = promptRow?['value'] as Map<String, dynamic>? ?? {};
        final capVal = capRow?['value'];
        int capMinutes = 60;
        if (capVal is Map) {
          capMinutes = (capVal['value'] as num?)?.toInt() ?? 60;
        } else if (capVal is num) {
          capMinutes = capVal.toInt();
        }

        return {
          'prompt':
              voiceVal['prompt'] ??
              'You are BloodNorms Voice AI Lifesaver Assistant across India. Triage emergency blood requests and donor registrations calmly.',
          'persona': voiceVal['persona'] ?? 'Priya (Clinical Coordinator)',
          'language': voiceVal['language'] ?? 'en-IN / hi-IN / te-IN',
          'temperature': (voiceVal['temperature'] as num?)?.toDouble() ?? 0.3,
          'guidelines':
              voiceVal['guidelines'] ??
              '1. Zero commercial transactions.\n2. Verify hospital and city location.\n3. Escalate rare groups immediately.',
          'daily_minutes_cap': capMinutes,
        };
      } catch (e) {
        debugPrint('getAIVoiceConfig error: $e');
      }
    }
    return {
      'prompt': 'You are BloodNorms Voice AI Lifesaver Assistant across India.',
      'persona': 'Priya (Clinical Coordinator)',
      'language': 'en-IN / hi-IN / te-IN',
      'temperature': 0.3,
      'guidelines':
          '1. Zero commercial transactions.\n2. Verify hospital and city location.\n3. Escalate rare groups immediately.',
      'daily_minutes_cap': 60,
    };
  }

  Future<bool> saveAIVoiceConfig({
    required String prompt,
    required String persona,
    required String language,
    required double temperature,
    required String guidelines,
    required int dailyMinutesCap,
  }) async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        await client.from('app_settings').upsert({
          'key': 'ai_voice_system_prompt',
          'value': {
            'prompt': prompt,
            'persona': persona,
            'language': language,
            'temperature': temperature,
            'guidelines': guidelines,
          },
          'description':
              'AI Voice assistant system prompt and personality configuration',
          'updated_at': DateTime.now().toIso8601String(),
        });

        await client.from('app_settings').upsert({
          'key': 'ai_voice_daily_minutes_cap',
          'value': {'value': dailyMinutesCap},
          'description':
              'Max daily minutes for AI voice before falling back to keypad',
          'updated_at': DateTime.now().toIso8601String(),
        });

        await client.from('audit_logs').insert({
          'action': 'admin_update_ai_voice_config',
          'target_type': 'app_settings',
          'target_id': 'ai_voice_system_prompt',
          'meta': {
            'persona': persona,
            'language': language,
            'temperature': temperature,
            'cap': dailyMinutesCap,
          },
        });
        return true;
      } catch (e) {
        debugPrint('saveAIVoiceConfig error: $e');
      }
    }
    return false;
  }

  /// Evaluate Voice AI entity extraction on a caller utterance
  Map<String, dynamic> simulateAITriageResponse(
    String userSpeech, {
    String prompt = '',
  }) {
    final trimmed = userSpeech.trim();
    final lower = trimmed.toLowerCase();

    String detectedHospital = 'Not specified in speech';
    final hospitalMatch = RegExp(
      r'(?:at|in|near)\s+([a-z0-9\s,&.-]{3,60}?(?:hospital|medical|clinic|institute|center|centre|care|apollo|kims|aiims|care))',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (hospitalMatch != null && hospitalMatch.group(1) != null) {
      detectedHospital = hospitalMatch.group(1)!.trim();
    } else if (trimmed.isNotEmpty) {
      final atMatch = RegExp(
        r'(?:at|in)\s+([a-z0-9\s,.-]{3,50})',
        caseSensitive: false,
      ).firstMatch(trimmed);
      if (atMatch != null && atMatch.group(1) != null) {
        detectedHospital = atMatch
            .group(1)!
            .split(RegExp(r'\s+(?:and|for|urgently)\s+', caseSensitive: false))
            .first
            .trim();
      }
    }

    String detectedGroup = 'Not specified';
    if (lower.contains('ab-') || lower.contains('ab negative')) {
      detectedGroup = 'AB-';
    } else if (lower.contains('ab+') || lower.contains('ab positive')) {
      detectedGroup = 'AB+';
    } else if (lower.contains('o-') || lower.contains('o negative')) {
      detectedGroup = 'O-';
    } else if (lower.contains('o+') || lower.contains('o positive')) {
      detectedGroup = 'O+';
    } else if (lower.contains('a-') || lower.contains('a negative')) {
      detectedGroup = 'A-';
    } else if (lower.contains('a+') || lower.contains('a positive')) {
      detectedGroup = 'A+';
    } else if (lower.contains('b-') ||
        lower.contains('b negative') ||
        lower.contains('be negative')) {
      detectedGroup = 'B-';
    } else if (lower.contains('b+') || lower.contains('b positive')) {
      detectedGroup = 'B+';
    }

    int units = 1;
    final unitsMatch = RegExp(
      r'(\d+)\s*(?:unit|units|bag|bags|bottle|bottles)',
      caseSensitive: false,
    ).firstMatch(lower);
    if (unitsMatch != null) {
      units = int.tryParse(unitsMatch.group(1) ?? '1') ?? 1;
    }

    final isUrgent =
        lower.contains('emergency') ||
        lower.contains('critical') ||
        lower.contains('trauma') ||
        lower.contains('urgent') ||
        lower.contains('surgery') ||
        lower.contains('icu') ||
        detectedGroup == 'O-';

    final String teluguResponse =
        'నమస్కారం, బ్లడ్‌నార్మ్స్ ఎమర్జెన్సీ కంట్రోల్ రూమ్. మేము $detectedHospital వద్ద $detectedGroup రక్తం ($units యూనిట్లు) అవసరాన్ని గుర్తించాము. సమీప డోనర్లకు మరియు బ్లడ్ బ్యాంకులకు తక్షణమే అలర్ట్ పంపుతున్నాము.';
    final String englishResponse =
        'Hello, this is BloodNorms Emergency Control. We identified a requirement for $units unit(s) of $detectedGroup blood at $detectedHospital and are checking nearby partner blood banks and volunteer donors now.';

    return {
      'detected_hospital': detectedHospital,
      'detected_group': detectedGroup,
      'units': units,
      'urgency_tier': isUrgent ? 'TIER 1 CRITICAL' : 'TIER 2 STANDARD',
      'telugu_response': teluguResponse,
      'english_response': englishResponse,
      'evaluated_at': DateTime.now().toIso8601String(),
    };
  }
}
