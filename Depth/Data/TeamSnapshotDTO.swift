import Foundation

// Supabase/PostgREST DTOs for the projected team-snapshot query — the exact shape of
// `SELECT ... FROM teams` with nested depth_chart_entries/special_teams_slots/uniforms
// embeds (SupabaseDepthRepository.teamSnapshotSelect). Never crosses into Features/;
// TeamSnapshotMapper converts to the immutable Domain structs. Stays in lockstep with
// web/supabase/migrations' actual column names (verified against local Supabase, not
// guessed) — explicit CodingKeys per field, no blanket snake_case conversion, so a
// column rename is a compile error here rather than a silent decode failure.

struct TeamDTO: Decodable {
    let id: String
    let abbrev: String
    let city: String
    let name: String
    let conference: String
    let division: String
    let logoUrl: String?
    let logoDarkUrl: String?
    let depthChartEntries: [DepthChartEntryDTO]
    let specialTeamsSlots: [SpecialTeamsSlotDTO]
    let uniforms: [UniformDTO]
    let teamFormations: [TeamFormationDTO]

    enum CodingKeys: String, CodingKey {
        case id, abbrev, city, name, conference, division
        case logoUrl = "logo_url"
        case logoDarkUrl = "logo_dark_url"
        case depthChartEntries = "depth_chart_entries"
        case specialTeamsSlots = "special_teams_slots"
        case uniforms
        case teamFormations = "team_formations"
    }
}

struct TeamColorUniformDTO: Decodable {
    let kind: String
    let isCurrent: Bool
    let colorPrimary: String
    let colorSecondary: String
    let colorAccent: String

    enum CodingKeys: String, CodingKey {
        case kind
        case isCurrent = "is_current"
        case colorPrimary = "color_primary"
        case colorSecondary = "color_secondary"
        case colorAccent = "color_accent"
    }
}

// Flat team-only projection for the 32-team list (DepthRepository.teams()) — no nested
// depth-chart embeds, so a `TeamDTO` (which requires them) can't be reused here. The
// bounded uniform projection supplies the current home colors after teams.color_* was
// split into brand_colors; historical kits carry only seven small scalar fields here.
struct TeamListRowDTO: Decodable {
    let id: String
    let abbrev: String
    let city: String
    let name: String
    let conference: String
    let division: String
    let logoUrl: String?
    let logoDarkUrl: String?
    let uniforms: [TeamColorUniformDTO]
    var coachName: String? = nil
    var coachExperience: Int? = nil

    enum CodingKeys: String, CodingKey {
        case id, abbrev, city, name, conference, division
        case logoUrl = "logo_url"
        case logoDarkUrl = "logo_dark_url"
        case uniforms
        case coachName = "coach_name"
        case coachExperience = "coach_experience"
    }
}

// A player-search row with its embedded team (DepthRepository.searchPlayers) — the
// flat teams projection is reused, so a search hit can carry the full Team identity the
// chart needs to switch to.
struct PlayerSearchRowDTO: Decodable {
    let id: String
    let name: String
    let number: Int?
    let position: String
    let college: String?
    let photoUrl: String?
    let teams: TeamListRowDTO?
    var offRosterAt: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, number, position, college, teams
        case photoUrl = "photo_url"
        case offRosterAt = "off_roster_at"
    }
}

// The public `app_config` singleton row.
struct AppConfigDTO: Decodable {
    let minimumSupportedBuild: Int
    let maintenanceMessage: String?

    enum CodingKeys: String, CodingKey {
        case minimumSupportedBuild = "minimum_supported_build"
        case maintenanceMessage = "maintenance_message"
    }
}

struct PlayerDTO: Decodable {
    let id: String
    let teamId: String
    let name: String
    let number: Int?
    let position: String
    let status: String?
    let age: Int?
    let college: String?
    let experience: Int?
    let height: String?
    let weight: Int?
    let bio: String?
    let photoUrl: String?
    /// ESPN's injury designation. Absent from rows written before the column existed.
    var injuryDesignation: String? = nil
    /// Selected only by the single-player read.
    var offRosterAt: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, number, position, status, age, college, experience, height, weight, bio
        case teamId = "team_id"
        case photoUrl = "photo_url"
        case injuryDesignation = "injury_designation"
        case offRosterAt = "off_roster_at"
    }
}

// Public `player_stats` projection for a profile's independent on-demand read. The
// nested team relation deliberately selects only its text abbreviation; native team-logo
// use remains out of scope until rights are cleared.
struct DepthChartEntryDTO: Decodable {
    let teamId: String
    let position: String
    let depthRank: Int
    let playerId: String
    let player: PlayerDTO

    enum CodingKeys: String, CodingKey {
        case position, player
        case teamId = "team_id"
        case depthRank = "depth_rank"
        case playerId = "player_id"
    }
}

struct SpecialTeamsSlotDTO: Decodable {
    let id: String
    let teamId: String
    let label: String
    let playerId: String?
    let x: Double
    let y: Double
    let player: PlayerDTO?

    enum CodingKeys: String, CodingKey {
        case id, label, x, y, player
        case teamId = "team_id"
        case playerId = "player_id"
    }
}

struct UniformDTO: Decodable {
    let id: String
    let teamId: String
    let kind: String
    let name: String
    let yearStart: Int?
    let yearEnd: Int?
    let isCurrent: Bool
    let colorPrimary: String
    let colorSecondary: String
    let colorAccent: String
    let imagePath: String?

    enum CodingKeys: String, CodingKey {
        case id, kind, name
        case teamId = "team_id"
        case yearStart = "year_start"
        case yearEnd = "year_end"
        case isCurrent = "is_current"
        case colorPrimary = "color_primary"
        case colorSecondary = "color_secondary"
        case colorAccent = "color_accent"
        case imagePath = "image_path"
    }
}

// A flat uniform row for the archive's listUniforms read (mirrors web/lib/roster-source.db.ts
// listUniforms: one `uniforms` row, joined with team conference/division in code). The
// archive is the only consumer; it never needs the player/depth-chart embeds the snapshot
// query carries, so a flat projection keeps the payload bounded to kit metadata.
struct UniformListingRowDTO: Decodable {
    let id: String
    let teamId: String
    let kind: String
    let name: String
    let yearStart: Int?
    let yearEnd: Int?
    let isCurrent: Bool
    let colorPrimary: String
    let colorSecondary: String
    let colorAccent: String
    let imagePath: String?

    enum CodingKeys: String, CodingKey {
        case id, kind, name
        case teamId = "team_id"
        case yearStart = "year_start"
        case yearEnd = "year_end"
        case isCurrent = "is_current"
        case colorPrimary = "color_primary"
        case colorSecondary = "color_secondary"
        case colorAccent = "color_accent"
        case imagePath = "image_path"
    }
}

// A real per-team formation row (Phase E) — embedded via the team_id FK in the snapshot
// query, same as uniforms. Columns mirror `team_formations`; team_id is omitted since the
// enclosing teams row already scopes it.
struct TeamFormationDTO: Decodable {
    let season: Int
    let rank: Int
    let unit: String
    let alignment: String
    let personnel: String
    let pct: Int
    let ngsFormation: String?
    let defensePersonnelVariants: [DefensePersonnelVariant]?

    enum CodingKeys: String, CodingKey {
        case season, rank, unit, alignment, personnel, pct
        case ngsFormation = "ngs_formation"
        case defensePersonnelVariants = "defense_personnel_variants"
    }

    init(
        season: Int, rank: Int, unit: String, alignment: String, personnel: String, pct: Int,
        ngsFormation: String? = nil,
        defensePersonnelVariants: [DefensePersonnelVariant]? = nil
    ) {
        self.season = season
        self.rank = rank
        self.unit = unit
        self.alignment = alignment
        self.personnel = personnel
        self.pct = pct
        self.ngsFormation = ngsFormation
        self.defensePersonnelVariants = defensePersonnelVariants
    }

    init(from decoder: Decoder) throws {
        let row = try decoder.container(keyedBy: CodingKeys.self)
        season = try row.decode(Int.self, forKey: .season)
        rank = try row.decode(Int.self, forKey: .rank)
        unit = try row.decode(String.self, forKey: .unit)
        alignment = try row.decode(String.self, forKey: .alignment)
        personnel = try row.decode(String.self, forKey: .personnel)
        pct = try row.decode(Int.self, forKey: .pct)
        ngsFormation = try? row.decode(String.self, forKey: .ngsFormation)
        defensePersonnelVariants = try? row.decode(
            [DefensePersonnelVariant].self, forKey: .defensePersonnelVariants)
    }
}
