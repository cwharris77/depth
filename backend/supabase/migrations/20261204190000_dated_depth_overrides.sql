-- Dated depth overrides: each (user, team, position) row records when its owner made the
-- change, so devices that edited offline can be reconciled by keeping the newest one. A row
-- with an empty player_ids array is a reset to the default order; keeping it as a row stops a
-- device with an older copy from restoring the order. Expand-only: existing reads, writes and
-- deletes keep working.

alter table public.depth_overrides add column edited_at timestamptz;
update public.depth_overrides set edited_at = updated_at;
alter table public.depth_overrides alter column edited_at set default now();
alter table public.depth_overrides alter column edited_at set not null;

-- Writers that do not send edited_at leave it unchanged on update; date those writes here.
create or replace function public.stamp_depth_override_edit()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.edited_at is not distinct from old.edited_at then
    new.edited_at := now();
  end if;
  return new;
end;
$$;

create trigger depth_overrides_stamp_edit
  before update on public.depth_overrides
  for each row execute function public.stamp_depth_override_edit();

-- Times cross the API as epoch milliseconds so a client gets back exactly what it sent.
create or replace function public.depth_override_json(
  team_id text,
  "position" text,
  player_ids text[],
  edited_at timestamptz
)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'team_id', team_id,
    'position', "position",
    'player_ids', to_jsonb(player_ids),
    'edited_at_ms', round(extract(epoch from edited_at) * 1000)::bigint
  );
$$;

-- Writes one position only if the change is newer than the stored one, and returns the row
-- that won. p_user_id must be the caller, so a request queued under one account cannot land
-- in another after the session changes. A time ahead of the server's is clamped to it.
create or replace function public.sync_depth_override(
  p_user_id uuid,
  p_team_id text,
  p_position text,
  p_player_ids text[],
  p_edited_at_ms bigint
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  stamp timestamptz;
  saved public.depth_overrides;
begin
  if auth.uid() is null or auth.uid() is distinct from p_user_id then
    raise insufficient_privilege using message = 'authentication required';
  end if;

  if nullif(trim(p_team_id), '') is null or nullif(trim(p_position), '') is null then
    raise invalid_parameter_value using message = 'team and position are required';
  end if;

  if p_player_ids is null or p_edited_at_ms is null then
    raise invalid_parameter_value using message = 'player ids and edit time are required';
  end if;

  if exists (select 1 from unnest(p_player_ids) as id where nullif(trim(id), '') is null) then
    raise invalid_parameter_value using message = 'player ids must not be empty';
  end if;

  if cardinality(p_player_ids) <> (select count(distinct id) from unnest(p_player_ids) as id) then
    raise invalid_parameter_value using message = 'player ids must be unique';
  end if;

  stamp := least(timestamptz 'epoch' + p_edited_at_ms * interval '1 millisecond', now());

  insert into public.depth_overrides as current
    (user_id, team_id, position, player_ids, updated_at, edited_at)
  values (p_user_id, p_team_id, p_position, p_player_ids, now(), stamp)
  on conflict (user_id, team_id, position)
  do update set
    player_ids = excluded.player_ids,
    updated_at = excluded.updated_at,
    edited_at = excluded.edited_at
  where current.edited_at < excluded.edited_at
  returning * into saved;

  if not found then
    select * into saved
    from public.depth_overrides
    where user_id = p_user_id and team_id = p_team_id and position = p_position;
  end if;

  return public.depth_override_json(
    saved.team_id, saved.position, saved.player_ids, saved.edited_at);
end;
$$;

-- The caller's own rows as one JSON array, so the result is never cut off by the API's row
-- limit. It raises instead of returning an empty list when the session is not p_user_id,
-- because a client treats a missing row as removed.
create or replace function public.list_depth_overrides(p_user_id uuid)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if auth.uid() is null or auth.uid() is distinct from p_user_id then
    raise insufficient_privilege using message = 'authentication required';
  end if;

  return (
    select coalesce(jsonb_agg(public.depth_override_json(d.team_id, d.position, d.player_ids, d.edited_at)), '[]'::jsonb)
    from public.depth_overrides as d
    where d.user_id = p_user_id
  );
end;
$$;

revoke all on function public.sync_depth_override(uuid, text, text, text[], bigint)
  from public, anon;
grant execute on function public.sync_depth_override(uuid, text, text, text[], bigint)
  to authenticated;

revoke all on function public.list_depth_overrides(uuid) from public, anon;
grant execute on function public.list_depth_overrides(uuid) to authenticated;
