-- ============================================================================
-- Migration: 0024_self_request_guard.sql
-- Purpose: Ensure dispatch_request_to_donors never alerts a donor whose phone,
--          whatsapp_number, or user_id matches the emergency requester.
-- ============================================================================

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
  v_requester_id uuid;
  v_req_tail10 text := '';
begin
  select
    r.requester_id,
    right(regexp_replace(coalesce(r.requester_phone, ''), '\D', '', 'g'), 10)
  into v_requester_id, v_req_tail10
  from public.requests r
  where r.id = p_request_id;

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
