import { describe, expect, it } from 'vitest';
import { toInjuryReportRows } from './injuries';

const UPDATED = '2026-12-06T07:01:07.000Z';
const crosswalk = new Map([
  ['00-1', 'p1'],
  ['00-2', 'p2'],
]);
const resolveTeam = (code: string) => ({ SEA: 'seahawks', SF: '49ers' })[code] ?? null;

function csvRow(overrides: Record<string, string> = {}): Record<string, string> {
  return {
    season: '2026',
    game_type: 'REG',
    team: 'SEA',
    week: '13',
    gsis_id: '00-1',
    report_primary_injury: 'Knee',
    report_secondary_injury: '',
    report_status: 'Questionable',
    practice_primary_injury: 'Knee',
    practice_secondary_injury: '',
    practice_status: 'Limited Participation in Practice',
    ...overrides,
  };
}

const transform = (rows: Record<string, string>[]) =>
  toInjuryReportRows(rows, crosswalk, resolveTeam, UPDATED);

describe('toInjuryReportRows', () => {
  it('normalizes statuses and maps ids', () => {
    expect(transform([csvRow()]).rows).toEqual([
      {
        team_id: 'seahawks',
        season: 2026,
        week: 13,
        player_id: 'p1',
        report_status: 'questionable',
        practice_status: 'limited',
        primary_injury: 'Knee',
        secondary_injury: null,
        source: 'nflverse-injuries',
        source_updated_at: UPDATED,
      },
    ]);
  });

  it('keeps a practice-only row without inventing a game status', () => {
    const [row] = transform([
      csvRow({
        report_status: '',
        report_primary_injury: '',
        practice_primary_injury: 'Ankle',
        practice_status: 'Did Not Participate In Practice',
      }),
    ]).rows;
    expect(row).toMatchObject({
      report_status: null,
      practice_status: 'did_not_participate',
      primary_injury: 'Ankle',
    });
  });

  it('maps full participation', () => {
    const [row] = transform([csvRow({ practice_status: 'Full Participation in Practice' })]).rows;
    expect(row.practice_status).toBe('full');
  });

  it('keeps only the latest week of each team, so a bye team keeps its own latest', () => {
    const { rows } = transform([
      csvRow({ week: '12' }),
      csvRow({ week: '13', gsis_id: '00-2' }),
      csvRow({ team: 'SF', week: '12' }),
    ]);
    expect(rows.map((r) => [r.team_id, r.week, r.player_id])).toEqual([
      ['seahawks', 13, 'p2'],
      ['49ers', 12, 'p1'],
    ]);
  });

  it('counts unresolved players, unknown teams, malformed and status-less rows', () => {
    const { rows, diagnostics } = transform([
      csvRow({ gsis_id: '00-9' }),
      csvRow({ team: 'XXX' }),
      csvRow({ week: '' }),
      csvRow({ report_status: '', practice_status: '' }),
    ]);
    expect(rows).toEqual([]);
    expect(diagnostics).toMatchObject({
      fetchedRows: 4,
      unresolvedRows: 1,
      malformedRows: 2,
      noStatusRows: 1,
      reports: 0,
    });
  });

  it('stores null for an unknown status word and counts it', () => {
    const { rows, diagnostics } = transform([csvRow({ report_status: 'Probable' })]);
    expect(rows[0].report_status).toBeNull();
    expect(diagnostics.unknownStatusValues).toBe(1);
  });

  it('drops every copy of a duplicated player-week', () => {
    const { rows, diagnostics } = transform([
      csvRow(),
      csvRow({ report_status: 'Out' }),
      csvRow({ gsis_id: '00-2' }),
    ]);
    expect(rows.map((r) => r.player_id)).toEqual(['p2']);
    expect(diagnostics.duplicateRows).toBe(2);
  });
});
