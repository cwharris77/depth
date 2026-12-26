// The sender's view of a device subscribed to a team and of an event it may deliver, plus the
// mappers from the Postgres rows.

import type { TeamEventTier, TeamEventType } from '@/lib/events/types';

export type PushTier = 'big_moments' | 'everything';
export type ApnsEnvironment = 'production' | 'sandbox';

/** One device's subscription to one team. A device following several has one of each. */
export interface PushDevice {
  id: string;
  apnsToken: string;
  teamId: string;
  tier: PushTier;
  // The APNs topic.
  bundleId: string;
  apnsEnvironment: ApnsEnvironment;
  // ISO 8601. The team's events created at or before this are never sent to the device.
  notifyAfter: string;
}

export interface PushableEvent {
  id: string;
  type: TeamEventType;
  tier: TeamEventTier;
  teamId: string;
  teamName: string;
  headline: string;
  detail: string | null;
  notificationTitle: string | null;
  notificationBody: string | null;
  // ISO 8601, when the detector wrote the row.
  createdAt: string;
}

export interface PushDeviceRow {
  id: string;
  apns_token: string;
  bundle_id: string;
  apns_environment: string;
  push_device_teams: { team_id: string; tier: string; notify_after: string }[];
}

export function fromPushDeviceRow(row: PushDeviceRow): PushDevice[] {
  return row.push_device_teams.map((team) => ({
    id: row.id,
    apnsToken: row.apns_token,
    teamId: team.team_id,
    tier: team.tier as PushTier,
    bundleId: row.bundle_id,
    apnsEnvironment: row.apns_environment as ApnsEnvironment,
    notifyAfter: team.notify_after,
  }));
}

export interface PushableEventRow {
  id: string;
  event_type: string;
  tier: string;
  team_id: string;
  teams: { name: string };
  headline: string;
  detail: string | null;
  notification_title: string | null;
  notification_body: string | null;
  created_at: string;
}

export function fromTeamEventRow(row: PushableEventRow): PushableEvent {
  return {
    id: row.id,
    type: row.event_type as TeamEventType,
    tier: row.tier as TeamEventTier,
    teamId: row.team_id,
    teamName: row.teams.name,
    headline: row.headline,
    detail: row.detail,
    notificationTitle: row.notification_title,
    notificationBody: row.notification_body,
    createdAt: row.created_at,
  };
}
