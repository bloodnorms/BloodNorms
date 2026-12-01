-- ============================================================================
-- Migration 0023: Production Pan-India Helpline & Twilio Telephony Settings
-- Removes remaining pilot_city key and aligns app_settings to production.
-- ============================================================================

UPDATE public.app_settings
SET key = 'coverage_region',
    value = '"Pan-India"'::jsonb,
    description = 'Active national service coverage scope',
    updated_at = now()
WHERE key = 'pilot_city';

INSERT INTO public.app_settings (key, value, description)
VALUES ('coverage_region', '"Pan-India"'::jsonb, 'Active national service coverage scope')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now();

UPDATE public.app_settings
SET value = '"+919849497911"'::jsonb,
    updated_at = now()
WHERE key = 'helpline_phone';

UPDATE public.app_settings
SET value = '{"provider":"Twilio","caller_id":"+15703881774","emergency_helpline":"+919849497911","max_retries":3,"record_calls":false,"fallback_to_ivr":true,"retry_interval_sec":60}'::jsonb,
    updated_at = now()
WHERE key = 'telephony_settings';

UPDATE public.app_settings
SET value = '{"prompt":"You are BloodNorms Voice AI Lifesaver Assistant across India. Triage emergency blood requests and donor registrations calmly. Ascertain: 1) Hospital Name & City/Pincode, 2) Blood Group & Units, 3) Criticality timeline. Support English, Hindi, and Telugu seamlessly.","persona":"Priya (Clinical Triage Coordinator)","language":"en-IN / hi-IN / te-IN","guidelines":"1. Zero commercial transactions allowed. 2. Direct severe trauma immediately to 108 or +919849497911. 3. Universal donor O- and rare groups escalate to Tier 1 instantly.","temperature":0.3}'::jsonb,
    updated_at = now()
WHERE key = 'ai_voice_system_prompt';
