-- Run with psql -v ON_ERROR_STOP=1 against local Supabase after migrations.
-- Everything rolls back; role changes exercise real column grants and RLS.
begin;
set local role anon;
-- A build without install_id still inserts.
insert into public.app_events (event_name, app_version) values ('app_launch', '1.2');
insert into public.app_events (event_name, app_version, install_id)
  values ('app_launch', '2.0', '00000000-0000-4000-8000-000000000001');
set local role authenticated;
insert into public.app_events (event_name, install_id)
  select name, '00000000-0000-4000-8000-000000000001'
  from unnest(array[
    'feed_opened', 'compare_opened', 'uniforms_opened', 'schedule_opened', 'bracket_opened',
    'search_opened', 'player_profile_opened', 'stats_opened', 'share_completed'
  ]) as name;
do $$
begin
  begin
    insert into public.app_events (event_name) values ('not_a_real_event');
    raise exception 'Accepted an unknown event name';
  exception when check_violation then null;
  end;
  begin
    perform install_id from public.app_events;
    raise exception 'Client SELECT unexpectedly allowed';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
do $$
begin
  if (select count(*) from public.app_events
      where install_id = '00000000-0000-4000-8000-000000000001') <> 10 then
    raise exception 'Inserts did not all persist';
  end if;
  if not exists (select 1 from cron.job where jobname = 'delete-old-app-events') then
    raise exception 'Retention job missing';
  end if;
end $$;
rollback;
