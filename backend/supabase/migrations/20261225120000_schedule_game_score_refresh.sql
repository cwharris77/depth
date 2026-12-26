-- Asks GitHub to refresh scores while a game is waiting for one. Every ten minutes the job
-- looks for a regular-season or playoff game that kicked off between 2.5 and 12 hours ago
-- and has no score, and only then dispatches .github/workflows/ingest-scores.yml. The
-- trigger knows nothing about where scores come from.
--
-- It needs a Vault secret named `github_actions_dispatch_token`: a fine-grained GitHub token
-- limited to this repository with "Actions: read and write". Without the secret the job does
-- nothing, which is what local and staging databases should do.

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create function private.request_score_refresh()
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  token text;
begin
  -- gameday and gametime are US Eastern; a game with no time yet counts from 1pm.
  if not exists (
    select 1
    from public.games g
    cross join lateral (
      select (g.gameday + coalesce(nullif(g.gametime, ''), '13:00')::time)
        at time zone 'America/New_York' as kickoff
    ) k
    where g.game_type <> 'PRE'
      and g.home_score is null
      and now() between k.kickoff + interval '2 hours 30 minutes'
        and k.kickoff + interval '12 hours'
  ) then
    return null;
  end if;

  select s.decrypted_secret into token
  from vault.decrypted_secrets s
  where s.name = 'github_actions_dispatch_token';

  if token is null then
    return null;
  end if;

  return net.http_post(
    url := 'https://api.github.com/repos/cwharris77/depth/actions/workflows/ingest-scores.yml/dispatches',
    headers := jsonb_build_object(
      'Authorization', 'Bearer ' || token,
      'Accept', 'application/vnd.github+json',
      'Content-Type', 'application/json',
      'User-Agent', 'depth-score-refresh',
      'X-GitHub-Api-Version', '2022-11-28'
    ),
    body := jsonb_build_object('ref', 'main')
  );
end;
$$;

revoke all on function private.request_score_refresh() from public, anon, authenticated;

select cron.schedule(
  'refresh-game-scores',
  '*/10 * * * *',
  'select private.request_score_refresh()'
);
