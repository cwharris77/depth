-- Run with psql -v ON_ERROR_STOP=1 against local Supabase after migrations.
-- Everything rolls back; role changes exercise the real grants and policies.
begin;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'sync-owner@example.test'),
  ('00000000-0000-0000-0000-0000000000b2', 'sync-other@example.test');

create function pg_temp.act_as(user_id text) returns void language sql as $$
  select set_config(
    'request.jwt.claims', json_build_object('sub', user_id, 'role', 'authenticated')::text, true);
$$;

set local role authenticated;
select pg_temp.act_as('00000000-0000-0000-0000-0000000000a1');

do $$
declare
  owner constant uuid := '00000000-0000-0000-0000-0000000000a1';
  saved jsonb;
  listed jsonb;
  future_ms bigint := (extract(epoch from now()) * 1000)::bigint + 86400000;
begin
  saved := public.sync_depth_override(owner, 'bills', 'QB', array['a', 'b'], 2000);
  if saved->'player_ids' <> '["a","b"]' or (saved->>'edited_at_ms')::bigint <> 2000 then
    raise exception 'first write was not stored: %', saved;
  end if;

  -- An older write loses and is told what won.
  saved := public.sync_depth_override(owner, 'bills', 'QB', array['b', 'a'], 1000);
  if saved->'player_ids' <> '["a","b"]' or (saved->>'edited_at_ms')::bigint <> 2000 then
    raise exception 'older write replaced a newer one: %', saved;
  end if;

  -- A reset is a dated empty row, and an older order cannot bring it back.
  saved := public.sync_depth_override(owner, 'bills', 'QB', array[]::text[], 3000);
  if saved->'player_ids' <> '[]' then
    raise exception 'reset was not stored: %', saved;
  end if;
  saved := public.sync_depth_override(owner, 'bills', 'QB', array['a'], 2500);
  if saved->'player_ids' <> '[]' then
    raise exception 'older order undid a reset: %', saved;
  end if;

  -- A time ahead of the server is clamped to the server's.
  saved := public.sync_depth_override(owner, 'bills', 'RB', array['r'], future_ms);
  if (saved->>'edited_at_ms')::bigint >= future_ms then
    raise exception 'future time was not clamped: %', saved;
  end if;

  listed := public.list_depth_overrides(owner);
  if jsonb_array_length(listed) <> 2 then
    raise exception 'list did not return both rows: %', listed;
  end if;

  -- Writes from builds that know nothing about edited_at are stamped by the server.
  perform public.upsert_depth_override_group('bills', 'QB', array['legacy']);
  if (select edited_at from public.depth_overrides
      where user_id = owner and team_id = 'bills' and position = 'QB') <> now() then
    raise exception 'legacy write kept the old edit time';
  end if;

  insert into public.shared_boards (slug, user_id, team_id, owner_name)
  values ('sync-test', owner, 'bills', 'owner');
end $$;

select pg_temp.act_as('00000000-0000-0000-0000-0000000000b2');

do $$
declare
  owner constant uuid := '00000000-0000-0000-0000-0000000000a1';
  other constant uuid := '00000000-0000-0000-0000-0000000000b2';
begin
  if public.list_depth_overrides(other) <> '[]' then
    raise exception 'a shared board leaked into another user''s list';
  end if;
  begin
    perform public.list_depth_overrides(owner);
    raise exception 'listed another user''s overrides';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.sync_depth_override(owner, 'bills', 'QB', array['x'], 9000);
    raise exception 'wrote another user''s override';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);

do $$
begin
  begin
    perform public.list_depth_overrides('00000000-0000-0000-0000-0000000000a1');
    raise exception 'anonymous list was allowed';
  exception when insufficient_privilege then null;
  end;
end $$;

rollback;
