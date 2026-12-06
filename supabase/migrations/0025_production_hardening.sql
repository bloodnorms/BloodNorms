-- ============================================================================
-- Migration: 0025_production_hardening.sql
-- Purpose:
--   1. Add normalized last-10 index on donors.whatsapp_number for bulk scale.
--   2. Fair tie-breaking rotation in find_nearby_eligible_donors (prevents
--      campus-cluster burnout of the same 5 donors on every emergency).
--   3. Preserve 0024 self-request guard & add stale expiry guard in
--      dispatch_request_to_donors + expire_stale_searching_requests().
--   4. Add privacy-safe find_nearby_donors_masked RPC so public radar clients
--      never download unmasked phone numbers / emails over the wire.
-- Additive, idempotent, zero destructive drops on existing migrations.
-- ============================================================================

-- 1. Normalized WhatsApp trailing-10-digit expression index
create index if not exists idx_donors_wa_phone_norm
  on public.donors (right(regexp_replace(coalesce(whatsapp_number, ''), '[^0-9]', '', 'g'), 10));

create index if not exists idx_request_contacts_donor_contacted
  on public.request_contacts (donor_id, contacted_at desc);

-- 2. Fair campus-cluster donor rotation (preserving return signature & BR-02/03 zero-cooldown)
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
set search_path = 'public'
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
  left join lateral (
    select max(rc.contacted_at) as last_contacted_at
    from public.request_contacts rc
    where rc.donor_id = d.id
  ) lc on true
  where d.state = 'active'
    and coalesce(d.is_away, false) = false
    and coalesce(d.health_clear, true) = true
    and d.blood_group = any(compatible_groups)
    and public.calculate_distance_km(p_hospital_lat, p_hospital_lng, dl.home_lat, dl.home_lng)
        <= least(p_radius_km, coalesce(dl.max_travel_km, d.travel_radius_km, 10))
  order by
    (d.blood_group = p_blood_group) desc,
    round(public.calculate_distance_km(p_hospital_lat, p_hospital_lng, dl.home_lat, dl.home_lng)::numeric, 1) asc,
    d.trust_level desc,
    d.reliability_score desc,
    lc.last_contacted_at asc nulls first,
    random();
end;
$$;

revoke execute on function public.find_nearby_eligible_donors(double precision, double precision, text, boolean, double precision) from public, anon;
grant execute on function public.find_nearby_eligible_donors(double precision, double precision, text, boolean, double precision) to authenticated, service_role;

-- 3. Expire stale searching requests & orphaned pending contacts safely
create or replace function public.expire_stale_searching_requests()
returns integer
language plpgsql
security definer
set search_path = 'public'
as $$
declare
  v_expired_count integer := 0;
begin
  with expired_reqs as (
    update public.requests r
    set status = 'expired',
        closed_at = coalesce(r.closed_at, now()),
        updated_at = now()
    where r.status = 'searching'
      and (
        (r.needed_by is not null and r.needed_by < now() - interval '6 hours')
        or (r.needed_by is null and r.created_at < now() - interval '12 hours')
      )
    returning r.id
  )
  update public.request_contacts rc
  set status = 'cancelled',
      final_status = 'expired',
      updated_at = now()
  from expired_reqs er
  where rc.request_id = er.id
    and rc.status in ('queued', 'calling', 'contacting', 'screening');

  get diagnostics v_expired_count = row_count;
  return v_expired_count;
end;
$$;

revoke execute on function public.expire_stale_searching_requests() from public, anon;
grant execute on function public.expire_stale_searching_requests() to authenticated, service_role;

-- 4. Update dispatch_request_to_donors (retains 0024 self-request guard + blocks expired/closed requests)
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
set search_path = 'public'
as $$
declare
  d record;
  cnt integer := 0;
  v_code text;
  v_total_contacted integer := 0;
  v_total_accepted integer := 0;
  v_requester_id uuid;
  v_req_tail10 text := '';
  v_req_status text;
  v_needed_by timestamptz;
begin
  select
    r.requester_id,
    right(regexp_replace(coalesce(r.requester_phone, ''), '\D', '', 'g'), 10),
    r.status,
    r.needed_by
  into v_requester_id, v_req_tail10, v_req_status, v_needed_by
  from public.requests r
  where r.id = p_request_id;

  if v_req_status is null or v_req_status <> 'searching' then
    return 0;
  end if;

  if v_needed_by is not null and v_needed_by < now() - interval '6 hours' then
    update public.requests
    set status = 'expired',
        closed_at = coalesce(closed_at, now()),
        updated_at = now()
    where id = p_request_id;
    return 0;
  end if;

  for d in
    select f.*
    from public.find_nearby_eligible_donors(
      p_hospital_lat, p_hospital_lng, p_blood_group, p_allow_compatible, p_radius_km
    ) f
    join public.donors don on don.id = f.donor_id
    where (v_requester_id is null or don.user_id is distinct from v_requester_id)
      and (
        length(coalesce(v_req_tail10, '')) < 10
        or (
          right(regexp_replace(coalesce(don.phone, ''), '\D', '', 'g'), 10) <> v_req_tail10
          and right(regexp_replace(coalesce(don.whatsapp_number, ''), '\D', '', 'g'), 10) <> v_req_tail10
        )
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

revoke execute on function public.dispatch_request_to_donors(uuid, double precision, double precision, text, boolean, double precision) from public, anon;
grant execute on function public.dispatch_request_to_donors(uuid, double precision, double precision, text, boolean, double precision) to authenticated, service_role;

-- 5. Privacy-safe public radar RPC (never leaks raw phone numbers or emails to browser anon clients)
create or replace function public.find_nearby_donors_masked(
  p_lat double precision,
  p_lng double precision,
  p_blood_group text,
  p_allow_compatible boolean default true,
  p_radius_km double precision default 30.0,
  p_exclude_phone text default null
)
returns table (
  donor_id uuid,
  first_name text,
  blood_group text,
  distance_km double precision,
  home_lat double precision,
  home_lng double precision,
  city text,
  area text,
  trust_level integer,
  donations_count integer,
  reliability_score numeric,
  platelets_ok boolean,
  phone_masked text
)
language plpgsql
security definer
set search_path = 'public'
as $$
declare
  compatible_groups text[];
  v_excl_tail10 text := right(regexp_replace(coalesce(p_exclude_phone, ''), '\D', '', 'g'), 10);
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
    public.calculate_distance_km(p_lat, p_lng, dl.home_lat, dl.home_lng) as distance_km,
    dl.home_lat,
    dl.home_lng,
    d.city,
    d.area,
    d.trust_level,
    d.donations_count,
    d.reliability_score,
    d.platelets_ok,
    case
      when length(regexp_replace(coalesce(d.phone, ''), '\D', '', 'g')) >= 4
        then '+91••••' || right(regexp_replace(d.phone, '\D', '', 'g'), 4)
      else 'Private'
    end as phone_masked
  from public.donors d
  join public.donor_location dl on dl.donor_id = d.id
  where d.state = 'active'
    and coalesce(d.is_away, false) = false
    and coalesce(d.health_clear, true) = true
    and d.blood_group = any(compatible_groups)
    and public.calculate_distance_km(p_lat, p_lng, dl.home_lat, dl.home_lng) <= p_radius_km
    and (
      length(coalesce(v_excl_tail10, '')) < 10
      or (
        right(regexp_replace(coalesce(d.phone, ''), '\D', '', 'g'), 10) <> v_excl_tail10
        and right(regexp_replace(coalesce(d.whatsapp_number, ''), '\D', '', 'g'), 10) <> v_excl_tail10
      )
    )
  order by
    (d.blood_group = p_blood_group) desc,
    distance_km asc,
    d.trust_level desc,
    d.reliability_score desc
  limit 50;
end;
$$;

grant execute on function public.find_nearby_donors_masked(double precision, double precision, text, boolean, double precision, text) to public, anon, authenticated, service_role;
