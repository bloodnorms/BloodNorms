-- ============================================================================
-- BloodNorms | 0022_voice_and_omnichannel_sync.sql
-- Real dual-channel (WhatsApp + Twilio Voice) dispatch, omnichannel donor
-- confirmation sync, full donor onboarding fields, and live DB alignment.
-- ============================================================================

-- 1. Extend public.donors for complete multi-channel onboarding & preferences
alter table public.donors
  add column if not exists platelets_ok boolean not null default false,
  add column if not exists health_clear boolean not null default true,
  add column if not exists health_answers jsonb not null default '{}'::jsonb,
  add column if not exists consents_accepted boolean not null default true,
  add column if not exists consents_json jsonb not null default '{}'::jsonb,
  add column if not exists city text default 'Rajahmundry',
  add column if not exists area text default 'Danavaipeta',
  add column if not exists travel_radius_km integer default 10,
  add column if not exists is_away boolean not null default false,
  add column if not exists away_reason text,
  add column if not exists registered_via text not null default 'web';

create index if not exists idx_donors_phone_norm
  on public.donors (right(regexp_replace(phone, '[^0-9]', '', 'g'), 10));

create index if not exists idx_donors_active_group
  on public.donors (state, blood_group)
  where state = 'active';

-- 2. Extend public.donor_location policies & index
create unique index if not exists uq_donor_location_donor_id
  on public.donor_location (donor_id);

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'donor_location' and policyname = 'donor_location_update_public'
  ) then
    create policy donor_location_update_public
      on public.donor_location for update
      using (true)
      with check (true);
  end if;
end $$;

-- 3. Extend public.request_contacts for WhatsApp + Voice call synchronization
alter table public.request_contacts
  add column if not exists call_sid text,
  add column if not exists wa_message_id text,
  add column if not exists channel_used text not null default 'whatsapp_and_voice',
  add column if not exists confirmed_channel text,
  add column if not exists contacted_at timestamptz,
  add column if not exists decided_at timestamptz;

create index if not exists idx_request_contacts_req_donor
  on public.request_contacts (request_id, donor_id);

create index if not exists idx_request_contacts_call_sid
  on public.request_contacts (call_sid)
  where call_sid is not null;

-- 4. Atomic session lookup key on public.inbound_sessions
alter table public.inbound_sessions
  add column if not exists session_key text;

create unique index if not exists uq_inbound_sessions_session_key
  on public.inbound_sessions (session_key);

-- 5. Update find_nearby_eligible_donors to honor away & travel limits
create or replace function public.find_nearby_eligible_donors(
  p_hospital_lat double precision,
  p_hospital_lng double precision,
  p_blood_group text,
  p_allow_compatible boolean default true,
  p_radius_km double precision default 30.0
)
returns table (
  donor_id uuid,
  first_name text,
  blood_group text,
  distance_km double precision,
  trust_level integer,
  donations_count integer,
  reliability_score numeric
)
language plpgsql
security definer
set search_path = public
as $$
declare
  compatible_groups text[];
begin
  if p_allow_compatible then
    compatible_groups := case p_blood_group
      when 'O-'  then array['O-']
      when 'O+'  then array['O+','O-']
      when 'A-'  then array['A-','O-']
      when 'A+'  then array['A+','A-','O+','O-']
      when 'B-'  then array['B-','O-']
      when 'B+'  then array['B+','B-','O+','O-']
      when 'AB-' then array['AB-','A-','B-','O-']
      when 'AB+' then array['A+','A-','B+','B-','O+','O-','AB+','AB-']
      else array[p_blood_group]
    end;
  else
    compatible_groups := array[p_blood_group];
  end if;

  return query
  select
    d.id as donor_id,
    d.first_name,
    d.blood_group,
    public.calculate_distance_km(p_hospital_lat, p_hospital_lng, dl.home_lat, dl.home_lng) as distance_km,
    d.trust_level,
    d.donations_count,
    d.reliability_score
  from public.donors d
  join public.donor_location dl on dl.donor_id = d.id
  where d.state = 'active'
    and coalesce(d.is_away, false) = false
    and coalesce(d.health_clear, true) = true
    and d.blood_group = any(compatible_groups)
    and public.calculate_distance_km(p_hospital_lat, p_hospital_lng, dl.home_lat, dl.home_lng)
        <= least(p_radius_km, coalesce(dl.max_travel_km, d.travel_radius_km, 10))
  order by
    (d.blood_group = p_blood_group) desc,
    distance_km asc,
    d.trust_level desc,
    d.reliability_score desc;
end;
$$;

-- 6. Replace simulated dispatch_request_to_donors with REAL queuing (zero fake auto-accept)
create or replace function public.dispatch_request_to_donors(
  p_request_id uuid,
  p_hospital_lat double precision,
  p_hospital_lng double precision,
  p_blood_group text,
  p_allow_compatible boolean default true,
  p_radius_km double precision default 30.0
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  d record;
  cnt integer := 0;
  v_code text;
  v_total_contacted integer := 0;
  v_total_accepted integer := 0;
begin
  for d in
    select * from public.find_nearby_eligible_donors(
      p_hospital_lat, p_hospital_lng, p_blood_group, p_allow_compatible, p_radius_km
    )
    limit 5
  loop
    if not exists (
      select 1 from public.request_contacts rc
      where rc.request_id = p_request_id and rc.donor_id = d.donor_id
    ) then
      v_code := lpad(floor(random() * 900000 + 100000)::text, 6, '0');
      insert into public.request_contacts (
        request_id, donor_id, ring_km, distance_km,
        status, final_status, channel_used,
        channel_status_call, channel_status_whatsapp,
        donation_code, contacted_at
      ) values (
        p_request_id, d.donor_id, p_radius_km, round(d.distance_km::numeric, 1),
        'calling', 'queued', 'whatsapp_and_voice',
        'pending', 'pending',
        v_code, now()
      );
      cnt := cnt + 1;
    end if;
  end loop;

  select
    count(*)::integer,
    count(*) filter (where status in ('accepted', 'on_the_way', 'arrived', 'donated'))::integer
  into v_total_contacted, v_total_accepted
  from public.request_contacts
  where request_id = p_request_id;

  update public.requests
  set donors_contacted = v_total_contacted,
      donors_accepted = v_total_accepted,
      status = 'searching',
      updated_at = now()
  where id = p_request_id;

  return cnt;
end;
$$;

-- 7. Enable live WhatsApp & Voice inbound channels in app_settings
insert into public.app_settings (key, value, description)
values
  ('inbound_whatsapp_enabled', '{"enabled": true}'::jsonb, 'WhatsApp requester & donor assistant switch'),
  ('inbound_voice_enabled', '{"enabled": true}'::jsonb, 'Inbound & outbound phone call assistant switch')
on conflict (key) do update set value = excluded.value, updated_at = now();
