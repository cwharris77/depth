-- Run with psql -v ON_ERROR_STOP=1 against local Supabase after migrations.
-- Everything rolls back; role changes exercise the real grants.
begin;

set local role anon;
select public.register_push_device_teams(
  repeat('d', 64), '{"seahawks": "big_moments", "rams": "everything"}', 'com.cwharris.depth.dev', 'sandbox');
reset role;

do $$
declare
  v_device uuid := (select id from public.push_devices where apns_token = repeat('d', 64));
  first_after timestamptz;
begin
  if (select jsonb_object_agg(team_id, tier) from public.push_device_teams where device_id = v_device)
    is distinct from '{"seahawks": "big_moments", "rams": "everything"}'::jsonb then
    raise exception 'the set was not written';
  end if;
  if not exists (select 1 from public.push_devices
      where id = v_device and team_id = 'rams' and tier = 'everything') then
    raise exception 'the device row does not carry one of the teams';
  end if;
  select notify_after into first_after from public.push_device_teams
    where device_id = v_device and team_id = 'seahawks';

  -- Another team and a new level: neither moves the cutoff of a team already followed.
  perform pg_sleep(0.01);
  perform public.register_push_device_teams(repeat('d', 64),
    '{"seahawks": "everything", "bills": "big_moments"}', 'com.cwharris.depth.dev', 'sandbox');
  if (select jsonb_object_agg(team_id, tier) from public.push_device_teams where device_id = v_device)
    is distinct from '{"seahawks": "everything", "bills": "big_moments"}'::jsonb then
    raise exception 'the set was not replaced';
  end if;
  if (select notify_after from public.push_device_teams
      where device_id = v_device and team_id = 'seahawks') <> first_after then
    raise exception 'a followed team''s cutoff moved';
  end if;
  if (select notify_after from public.push_device_teams
      where device_id = v_device and team_id = 'bills') <= first_after then
    raise exception 'a new team would send old news';
  end if;

  -- Off and back on starts afresh. An unknown team is skipped, not fatal.
  perform public.register_push_device_teams(repeat('d', 64), '{}', 'com.cwharris.depth.dev', 'sandbox');
  if exists (select 1 from public.push_device_teams where device_id = v_device)
    or (select tier from public.push_devices where id = v_device) <> 'off' then
    raise exception 'an empty set did not turn the device off';
  end if;
  perform public.register_push_device_teams(repeat('d', 64),
    '{"seahawks": "big_moments", "gone": "everything"}', 'com.cwharris.depth.dev', 'sandbox');
  if (select count(*) from public.push_device_teams where device_id = v_device) <> 1
    or (select notify_after from public.push_device_teams where device_id = v_device) <= first_after then
    raise exception 'turning a team back on kept its old cutoff';
  end if;

  -- The one-team function writes the same rows.
  perform public.register_push_device(
    repeat('d', 64), 'rams', 'everything', 'com.cwharris.depth.dev', 'sandbox');
  if (select jsonb_object_agg(team_id, tier) from public.push_device_teams where device_id = v_device)
    is distinct from '{"rams": "everything"}'::jsonb then
    raise exception 'the one-team function did not replace the set';
  end if;

  perform public.register_push_device(
    repeat('d', 64), 'rams', 'off', 'com.cwharris.depth.dev', 'sandbox');
  if exists (select 1 from public.push_device_teams where device_id = v_device) then
    raise exception 'off through the one-team function left a team on';
  end if;

  -- A set of only unknown teams is an empty one.
  perform public.register_push_device_teams(repeat('d', 64),
    '{"rams": "everything"}', 'com.cwharris.depth.dev', 'sandbox');
  perform public.register_push_device_teams(repeat('d', 64),
    '{"gone": "everything"}', 'com.cwharris.depth.dev', 'sandbox');
  if exists (select 1 from public.push_device_teams where device_id = v_device) then
    raise exception 'a set of unknown teams left a team on';
  end if;

  -- An empty set from a device never seen writes nothing.
  perform public.register_push_device_teams(repeat('e', 64), '{}', 'com.cwharris.depth.dev', 'sandbox');
  if exists (select 1 from public.push_devices where apns_token = repeat('e', 64)) then
    raise exception 'an empty set created a device';
  end if;
end $$;

do $$
declare bad jsonb;
begin
  begin
    perform public.register_push_device_teams(repeat('d', 64),
      (select jsonb_object_agg('t' || n, 'everything') from generate_series(1, 101) as n),
      'com.cwharris.depth.dev', 'sandbox');
    raise exception 'accepted too many teams';
  exception when invalid_parameter_value then null;
  end;
  foreach bad in array array['[]', '"x"', 'null', '{"rams": "daily"}', '{"rams": null}', '{"rams": "off"}']::jsonb[]
  loop
    begin
      perform public.register_push_device_teams(repeat('d', 64), bad, 'com.cwharris.depth.dev', 'sandbox');
      raise exception 'accepted invalid teams: %', bad;
    exception when invalid_parameter_value then null;
    end;
  end loop;
end $$;

set local role anon;
do $$
begin
  perform 1 from public.push_device_teams limit 1;
  raise exception 'anon can read push_device_teams';
exception when insufficient_privilege then null;
end $$;
reset role;

rollback;
