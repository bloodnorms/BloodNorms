// ============================================================================
// BloodNorms | prescription_slip_service.dart
// Upload and retrieval of medical prescription slips from Supabase Storage
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/services/supabase_service.dart';

class PrescriptionSlipService {
  static final PrescriptionSlipService _instance =
      PrescriptionSlipService._internal();
  factory PrescriptionSlipService() => _instance;
  PrescriptionSlipService._internal();

  static const int maxFileSizeBytes = 5 * 1024 * 1024; // 5 MB
  static const Map<String, String> _allowedMimeTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'pdf': 'application/pdf',
  };

  SupabaseClient? get _client => SupabaseService().client;

  /// Validate file type/size and upload prescription slip to private `slips` bucket, returning a 1-hour signed URL.
  Future<String?> uploadPrescriptionSlip({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty || bytes.length > maxFileSizeBytes) {
      debugPrint(
        'uploadPrescriptionSlip rejected: size ${bytes.length} exceeds 5 MB limit or is empty.',
      );
      return null;
    }

    final cleanBase = fileName.trim().split(RegExp(r'[/\\]')).last;
    final dotIndex = cleanBase.lastIndexOf('.');
    final ext = dotIndex > 0
        ? cleanBase.substring(dotIndex + 1).toLowerCase()
        : '';
    final mimeType = _allowedMimeTypes[ext];
    if (mimeType == null) {
      debugPrint(
        'uploadPrescriptionSlip rejected: unsupported file extension "$ext".',
      );
      return null;
    }

    final stemRaw = dotIndex > 0 ? cleanBase.substring(0, dotIndex) : 'slip';
    final safeStem = stemRaw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = 'slips/${stamp}_$safeStem.$ext';

    final client = _client;
    if (client != null) {
      try {
        await client.storage
            .from('slips')
            .uploadBinary(
              path,
              bytes,
              fileOptions: FileOptions(contentType: mimeType, upsert: false),
            );
        return await client.storage.from('slips').createSignedUrl(path, 3600);
      } catch (e) {
        debugPrint('uploadPrescriptionSlip error: $e');
      }
    }
    return null;
  }
}
