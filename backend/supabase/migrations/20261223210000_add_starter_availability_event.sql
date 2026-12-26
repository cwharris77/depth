-- IOS-COMPATIBILITY:
-- Safe after App Store build 950 is LIVE.
-- Gate minimum: 950.
-- Old behavior preserved until then: yes. The check only gains a value, and
-- supported builds decode event types as strings.
-- Rollback: stop the writer, delete starter_availability rows, then restore the
-- previous check.
-- A starter ruled out, and his return. Only widens the check, so older writers are unaffected.
alter table public.team_events drop constraint team_events_event_type_check;
alter table public.team_events add constraint team_events_event_type_check check (
  event_type in ('starter_change','trade','record_chase','historic_week',
    'depth_change','signing','cut','injury_change','good_week','starter_availability')
);
