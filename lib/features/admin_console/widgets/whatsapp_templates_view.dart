// ============================================================================
// BloodNorms | whatsapp_templates_view.dart
// Modern Minimal WhatsApp Pre-approved Templates Preview & Live Editor
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/messaging_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../donor/services/donor_auth_service.dart';
import '../services/admin_telemetry_service.dart';
import 'whatsapp_chat_bubble_preview.dart';

export 'whatsapp_chat_bubble_preview.dart';

class WhatsAppTemplatesView extends StatefulWidget {
  final void Function(String message) onShowToast;

  const WhatsAppTemplatesView({super.key, required this.onShowToast});

  @override
  State<WhatsAppTemplatesView> createState() => _WhatsAppTemplatesViewState();
}

class _WhatsAppTemplatesViewState extends State<WhatsAppTemplatesView> {
  String _activeTemplateKey = 'camp_invite';
  bool _isSaving = false;
  bool _isSending = false;
  final TextEditingController _templateNameVar = TextEditingController(
    text: 'Donor',
  );
  final TextEditingController _templateHospVar = TextEditingController(
    text: 'Partner Hospital',
  );
  final TextEditingController _templateUnitsVar = TextEditingController(
    text: '2 Units of O+',
  );
  final TextEditingController _waTestPhoneController = TextEditingController();

  @override
  void dispose() {
    _templateNameVar.dispose();
    _templateHospVar.dispose();
    _templateUnitsVar.dispose();
    _waTestPhoneController.dispose();
    super.dispose();
  }

  String _formatMessageBody() {
    if (_activeTemplateKey == 'camp_invite') {
      return 'Namaste ${_templateNameVar.text}!\n\nA voluntary blood camp is organized at ${_templateHospVar.text}. Can you join and donate ${_templateUnitsVar.text} to save local lives?\n\nReply YES to confirm your slot.';
    } else if (_activeTemplateKey == 'emergency_alert') {
      return 'URGENT: ${_templateUnitsVar.text} needed immediately at ${_templateHospVar.text} for critical patient!\n\n${_templateNameVar.text}, are you available to donate right now? Reply 1 for YES, 2 for NO.';
    } else {
      return 'Thank you ${_templateNameVar.text}! Your recent donation of ${_templateUnitsVar.text} at ${_templateHospVar.text} was verified. Your certificate is ready in your BloodNorms Pass!';
    }
  }

  Future<void> _saveAndSyncTemplate() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final existing = await AdminTelemetryService().getWhatsAppTemplates();
      final body = _formatMessageBody();
      final idx = existing.indexWhere((t) => t['id'] == _activeTemplateKey);
      if (idx != -1) {
        existing[idx] = {...existing[idx], 'body': body};
      } else {
        existing.add({
          'id': _activeTemplateKey,
          'name': _activeTemplateKey,
          'body': body,
        });
      }
      final ok = await AdminTelemetryService().saveWhatsAppTemplates(existing);
      if (!mounted) return;
      widget.onShowToast(
        ok
            ? 'Template saved to database and synced for dispatch'
            : 'Unable to save template — verify admin Supabase permissions',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildTemplateChip('Camp invitation', 'camp_invite'),
              _buildTemplateChip('Emergency alert', 'emergency_alert'),
              _buildTemplateChip('Donor thank you', 'thank_you'),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final f1 = TextField(
                controller: _templateNameVar,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Donor name {{name}}',
                ),
              );
              final f2 = TextField(
                controller: _templateHospVar,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Hospital {{hospital}}',
                ),
              );
              final f3 = TextField(
                controller: _templateUnitsVar,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Units/Group {{units}}',
                ),
              );
              if (constraints.maxWidth < 560) {
                return Column(
                  children: [
                    f1,
                    const SizedBox(height: 10),
                    f2,
                    const SizedBox(height: 10),
                    f3,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: f1),
                  const SizedBox(width: 12),
                  Expanded(child: f2),
                  const SizedBox(width: 12),
                  Expanded(child: f3),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _waTestPhoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Test recipient WhatsApp number',
              hintText: '+91 98XXXXXXXX',
              prefixIcon: Icon(Iconsax.mobile, size: 18),
            ),
          ),
          const SizedBox(height: 20),
          WhatsAppChatBubblePreview(formattedMessageBody: _formatMessageBody()),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              AppPillButton(
                label: 'Save and sync template',
                icon: Iconsax.cloud_add,
                variant: AppPillButtonVariant.primary,
                isLoading: _isSaving,
                onPressed: _isSaving ? null : _saveAndSyncTemplate,
              ),
              AppPillButton(
                label: 'Send test message',
                icon: Iconsax.send_2,
                variant: AppPillButtonVariant.secondary,
                isLoading: _isSending,
                onPressed: _isSending ? null : _sendTestMessage,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateChip(String label, String key) {
    final isSelected = _activeTemplateKey == key;
    return GestureDetector(
      onTap: () => setState(() => _activeTemplateKey = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? BrandColors.primaryAction
              : BrandColors.surfaceSoft,
          borderRadius: BorderRadius.circular(BrandColors.radiusPill),
          border: Border.all(
            color: isSelected
                ? BrandColors.primaryAction
                : BrandColors.borderSubtle,
            width: 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: BrandTypography.fontFamily,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? Colors.white : BrandColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Future<void> _sendTestMessage() async {
    final normalized = DonorAuthService.normalizeIndianPhone(
      _waTestPhoneController.text,
    );
    if (normalized == null) {
      widget.onShowToast(
        'Enter a valid 10-digit Indian WhatsApp number first.',
      );
      return;
    }
    setState(() => _isSending = true);
    try {
      final text = _formatMessageBody();
      widget.onShowToast('Sending WhatsApp message to $normalized...');
      final res = await WhatsAppService().sendTextMessage(
        toPhone: normalized,
        bodyText: text,
      );
      if (!mounted) return;
      if (res.success) {
        widget.onShowToast('WhatsApp message delivered! ID: ${res.messageId}');
      } else {
        widget.onShowToast('Meta error: ${res.errorSummary}');
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }
}
