-- The teams each device hears about, and how much. A team with no row is off.
-- `notify_after` is per team, so following one more team never sends its old news.
create table push_device_teams (
  device_id uuid not null references push_devices(id) on delete cascade,
  team_id text not null references teams(id) on delete cascade,
  tier text not null check (tier in ('big_moments', 'everything')),
  notify_after timestamptz not null default clock_timestamp(),
  primary key (device_id, team_id)
);

comment on table push_device_teams is
  'Notification level per device and team. Written through the register functions; read only by the service role.';

revoke all on push_device_teams from anon, authenticated;
grant select, insert, update, delete on push_device_teams to service_role;
alter table push_device_teams enable row level security;

-- Replaces a device's whole set of teams: `p_teams` maps team id to level, and a team left
-- out goes off. Unknown team ids are skipped, so an old build that still holds a retired id
-- keeps its other teams.
create or replace function public.register_push_device_teams(
  p_token text,
  p_teams jsonb,
  p_bundle_id text,
  p_environment text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_device uuid;
  v_team text;
  v_tier text;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64,200}$' then
    raise invalid_parameter_value using message = 'token must be lowercase hex';
  end if;
  if p_teams is null or jsonb_typeof(p_teams) <> 'object' then
    raise invalid_parameter_value using message = 'teams must be an object';
  end if;
  -- Far more than there are teams; it bounds the work an anonymous call can ask for.
  if (select count(*) from jsonb_object_keys(p_teams)) > 100 then
    raise invalid_parameter_value using message = 'too many teams';
  end if;
  if exists (
    select 1 from jsonb_each_text(p_teams) as t
    where t.value is null or t.value not in ('big_moments', 'everything')
  ) then
    raise invalid_parameter_value using message = 'unknown tier';
  end if;
  if p_environment is null or p_environment not in ('production', 'sandbox') then
    raise invalid_parameter_value using message = 'unknown environment';
  end if;
  if p_bundle_id is null or p_bundle_id not in (
    'com.cwharris.depth', 'com.cwharris.depth.staging', 'com.cwharris.depth.dev'
  ) then
    raise invalid_parameter_value using message = 'unknown bundle id';
  end if;

  select t.key, t.value into v_team, v_tier
  from jsonb_each_text(p_teams) as t join public.teams on teams.id = t.key
  order by t.key limit 1;

  -- The device row carries one team as well, for anything still reading it.
  if v_team is null then
    update public.push_devices set
      tier = 'off', bundle_id = p_bundle_id, apns_environment = p_environment, updated_at = now()
    where apns_token = p_token
    returning id into v_device;
    delete from public.push_device_teams where device_id = v_device;
    return;
  end if;

  -- Taking the device row first makes two calls for one device run one after the other.
  insert into public.push_devices as d
    (apns_token, team_id, tier, bundle_id, apns_environment)
  values (p_token, v_team, v_tier, p_bundle_id, p_environment)
  on conflict (apns_token) do update set
    notify_after = case
      when d.team_id <> excluded.team_id or d.tier = 'off' then clock_timestamp()
      else d.notify_after
    end,
    team_id = excluded.team_id,
    tier = excluded.tier,
    bundle_id = excluded.bundle_id,
    apns_environment = excluded.apns_environment,
    updated_at = now()
  returning id into v_device;

  delete from public.push_device_teams
  where device_id = v_device and not (p_teams ? team_id);

  insert into public.push_device_teams as s (device_id, team_id, tier)
  select v_device, t.key, t.value
  from jsonb_each_text(p_teams) as t join public.teams on teams.id = t.key
  on conflict (device_id, team_id) do update set tier = excluded.tier
  where s.tier <> excluded.tier;
end;
$$;

revoke all on function public.register_push_device_teams(text, jsonb, text, text) from public;
grant execute on function public.register_push_device_teams(text, jsonb, text, text)
  to anon, authenticated, service_role;

-- Builds that know one team keep calling this; it now writes the same rows.
create or replace function public.register_push_device(
  p_token text,
  p_team_id text,
  p_tier text,
  p_bundle_id text,
  p_environment text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_tier is null or p_tier not in ('big_moments', 'everything', 'off') then
    raise invalid_parameter_value using message = 'unknown tier';
  end if;
  if not exists (select 1 from public.teams where id = p_team_id) then
    raise invalid_parameter_value using message = 'unknown team';
  end if;
  perform public.register_push_device_teams(
    p_token,
    case when p_tier = 'off' then '{}'::jsonb else jsonb_build_object(p_team_id, p_tier) end,
    p_bundle_id,
    p_environment);
end;
$$;

insert into push_device_teams (device_id, team_id, tier, notify_after)
select id, team_id, tier, notify_after from push_devices where tier <> 'off'
on conflict do nothing;
