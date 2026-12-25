-- Run against the local stack: an unchanged upsert rewrites nothing, and replace_depth_chart
-- swaps a team's seats in place. Everything is rolled back.
begin;

insert into public.players (id, team_id, name, number, position, status)
values ('test-a', 'bills', 'Test A', 1, 'QB', 'starter'),
       ('test-b', 'bills', 'Test B', 2, 'QB', 'backup');

do $$
declare
  touched int;
begin
  update public.players set updated_at = now() + interval '1 day' where id = 'test-a';
  get diagnostics touched = row_count;
  assert touched = 0, 'an update that changes only updated_at should be skipped';

  update public.players set number = 9 where id = 'test-a';
  get diagnostics touched = row_count;
  assert touched = 1, 'a real change should be written';

  perform public.replace_depth_chart('bills',
    '[{"position":"QB","depth_rank":1,"player_id":"test-a"},
      {"position":"QB","depth_rank":2,"player_id":"test-b"}]');
  perform public.replace_depth_chart('bills',
    '[{"position":"QB","depth_rank":1,"player_id":"test-b"}]');
  assert (select count(*) from public.depth_chart_entries where team_id = 'bills') = 1,
    'seats no longer listed should be removed';
  assert (select player_id from public.depth_chart_entries where team_id = 'bills') = 'test-b',
    'a changed seat should take the new player';
  assert not has_function_privilege('anon', 'public.replace_depth_chart(text, jsonb)', 'execute'),
    'anon must not be able to replace a depth chart';
end;
$$;

rollback;
