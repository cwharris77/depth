export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  graphql_public: {
    Tables: {
      [_ in never]: never
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      graphql: {
        Args: {
          extensions?: Json
          operationName?: string
          query?: string
          variables?: Json
        }
        Returns: Json
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
  public: {
    Tables: {
      app_config: {
        Row: {
          id: boolean
          maintenance_message: string | null
          minimum_supported_build: number
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          id?: boolean
          maintenance_message?: string | null
          minimum_supported_build?: number
          updated_at?: string
        }
        Update: {
          id?: boolean
          maintenance_message?: string | null
          minimum_supported_build?: number
          updated_at?: string
        }
        Relationships: []
      }
      app_events: {
        Row: {
          app_version: string | null
          created_at: string
          error_category: string | null
          event_name: string
          id: string
        }
        ComputedFields: never
        Insert: {
          app_version?: string | null
          created_at?: string
          error_category?: string | null
          event_name: string
          id?: string
        }
        Update: {
          app_version?: string | null
          created_at?: string
          error_category?: string | null
          event_name?: string
          id?: string
        }
        Relationships: []
      }
      brand_colors: {
        Row: {
          color_accent: string | null
          color_primary: string | null
          color_secondary: string | null
          on_accent: string | null
          team_id: string
          ui_accent: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          color_accent?: string | null
          color_primary?: string | null
          color_secondary?: string | null
          on_accent?: string | null
          team_id: string
          ui_accent?: string | null
          updated_at?: string
        }
        Update: {
          color_accent?: string | null
          color_primary?: string | null
          color_secondary?: string | null
          on_accent?: string | null
          team_id?: string
          ui_accent?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "brand_colors_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: true
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      depth_chart_entries: {
        Row: {
          depth_rank: number
          id: string
          player_id: string
          position: string
          team_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          depth_rank: number
          id?: string
          player_id: string
          position: string
          team_id: string
          updated_at?: string
        }
        Update: {
          depth_rank?: number
          id?: string
          player_id?: string
          position?: string
          team_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "depth_chart_entries_player_id_fkey"
            columns: ["player_id"]
            isOneToOne: false
            referencedRelation: "players"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "depth_chart_entries_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      depth_overrides: {
        Row: {
          player_ids: string[]
          position: string
          team_id: string
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          player_ids: string[]
          position: string
          team_id: string
          updated_at?: string
          user_id: string
        }
        Update: {
          player_ids?: string[]
          position?: string
          team_id?: string
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "depth_overrides_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      draft_picks: {
        Row: {
          college: string | null
          pick: number | null
          player_id: string
          round: number | null
          season: number
          team_abbrev: string | null
        }
        ComputedFields: never
        Insert: {
          college?: string | null
          pick?: number | null
          player_id: string
          round?: number | null
          season: number
          team_abbrev?: string | null
        }
        Update: {
          college?: string | null
          pick?: number | null
          player_id?: string
          round?: number | null
          season?: number
          team_abbrev?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "draft_picks_player_id_fkey"
            columns: ["player_id"]
            isOneToOne: true
            referencedRelation: "players"
            referencedColumns: ["id"]
          },
        ]
      }
      espn_qbr_season: {
        Row: {
          epa_total: number | null
          exp_sack: number | null
          game_week: number | null
          headshot_href: string | null
          name_display: string | null
          name_first: string | null
          name_last: string | null
          name_short: string | null
          pass: number | null
          penalty: number | null
          player_id: string | null
          pts_added: number | null
          qb_plays: number | null
          qbr_raw: number | null
          qbr_total: number | null
          qualified: boolean | null
          rank: number | null
          run: number | null
          sack: number | null
          season: number
          season_type: string
          source_player_id: string
          team: string | null
          team_abb: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          epa_total?: number | null
          exp_sack?: number | null
          game_week?: number | null
          headshot_href?: string | null
          name_display?: string | null
          name_first?: string | null
          name_last?: string | null
          name_short?: string | null
          pass?: number | null
          penalty?: number | null
          player_id?: string | null
          pts_added?: number | null
          qb_plays?: number | null
          qbr_raw?: number | null
          qbr_total?: number | null
          qualified?: boolean | null
          rank?: number | null
          run?: number | null
          sack?: number | null
          season: number
          season_type?: string
          source_player_id: string
          team?: string | null
          team_abb?: string | null
          updated_at?: string
        }
        Update: {
          epa_total?: number | null
          exp_sack?: number | null
          game_week?: number | null
          headshot_href?: string | null
          name_display?: string | null
          name_first?: string | null
          name_last?: string | null
          name_short?: string | null
          pass?: number | null
          penalty?: number | null
          player_id?: string | null
          pts_added?: number | null
          qb_plays?: number | null
          qbr_raw?: number | null
          qbr_total?: number | null
          qualified?: boolean | null
          rank?: number | null
          run?: number | null
          sack?: number | null
          season?: number
          season_type?: string
          source_player_id?: string
          team?: string | null
          team_abb?: string | null
          updated_at?: string
        }
        Relationships: []
      }
      espn_qbr_week: {
        Row: {
          epa_total: number | null
          exp_sack: number | null
          game_id: string | null
          game_week: number | null
          headshot_href: string | null
          name_display: string | null
          name_first: string | null
          name_last: string | null
          name_short: string | null
          opp_abb: string | null
          opp_id: string | null
          opp_name: string | null
          opp_team: string | null
          pass: number | null
          penalty: number | null
          player_id: string | null
          pts_added: number | null
          qb_plays: number | null
          qbr_raw: number | null
          qbr_total: number | null
          qualified: boolean | null
          rank: number | null
          run: number | null
          sack: number | null
          season: number
          season_type: string
          source_player_id: string
          team: string | null
          team_abb: string | null
          updated_at: string
          week: number
          week_num: number | null
          week_text: string | null
        }
        ComputedFields: never
        Insert: {
          epa_total?: number | null
          exp_sack?: number | null
          game_id?: string | null
          game_week?: number | null
          headshot_href?: string | null
          name_display?: string | null
          name_first?: string | null
          name_last?: string | null
          name_short?: string | null
          opp_abb?: string | null
          opp_id?: string | null
          opp_name?: string | null
          opp_team?: string | null
          pass?: number | null
          penalty?: number | null
          player_id?: string | null
          pts_added?: number | null
          qb_plays?: number | null
          qbr_raw?: number | null
          qbr_total?: number | null
          qualified?: boolean | null
          rank?: number | null
          run?: number | null
          sack?: number | null
          season: number
          season_type?: string
          source_player_id: string
          team?: string | null
          team_abb?: string | null
          updated_at?: string
          week: number
          week_num?: number | null
          week_text?: string | null
        }
        Update: {
          epa_total?: number | null
          exp_sack?: number | null
          game_id?: string | null
          game_week?: number | null
          headshot_href?: string | null
          name_display?: string | null
          name_first?: string | null
          name_last?: string | null
          name_short?: string | null
          opp_abb?: string | null
          opp_id?: string | null
          opp_name?: string | null
          opp_team?: string | null
          pass?: number | null
          penalty?: number | null
          player_id?: string | null
          pts_added?: number | null
          qb_plays?: number | null
          qbr_raw?: number | null
          qbr_total?: number | null
          qualified?: boolean | null
          rank?: number | null
          run?: number | null
          sack?: number | null
          season?: number
          season_type?: string
          source_player_id?: string
          team?: string | null
          team_abb?: string | null
          updated_at?: string
          week?: number
          week_num?: number | null
          week_text?: string | null
        }
        Relationships: []
      }
      ftn_play: {
        Row: {
          date_pulled: string | null
          ftn_game_id: string
          ftn_play_id: number
          is_catchable_ball: boolean | null
          is_contested_ball: boolean | null
          is_created_reception: boolean | null
          is_drop: boolean | null
          is_interception_worthy: boolean | null
          is_motion: boolean | null
          is_no_huddle: boolean | null
          is_play_action: boolean | null
          is_qb_fault_sack: boolean | null
          is_qb_out_of_pocket: boolean | null
          is_qb_sneak: boolean | null
          is_rpo: boolean | null
          is_screen_pass: boolean | null
          is_throw_away: boolean | null
          is_trick_play: boolean | null
          n_blitzers: number | null
          n_defense_box: number | null
          n_offense_backfield: number | null
          n_pass_rushers: number | null
          nflverse_game_id: string | null
          nflverse_play_id: string | null
          qb_location: string | null
          read_thrown: boolean | null
          season: number | null
          starting_hash: string | null
          updated_at: string
          week: number | null
        }
        ComputedFields: never
        Insert: {
          date_pulled?: string | null
          ftn_game_id: string
          ftn_play_id: number
          is_catchable_ball?: boolean | null
          is_contested_ball?: boolean | null
          is_created_reception?: boolean | null
          is_drop?: boolean | null
          is_interception_worthy?: boolean | null
          is_motion?: boolean | null
          is_no_huddle?: boolean | null
          is_play_action?: boolean | null
          is_qb_fault_sack?: boolean | null
          is_qb_out_of_pocket?: boolean | null
          is_qb_sneak?: boolean | null
          is_rpo?: boolean | null
          is_screen_pass?: boolean | null
          is_throw_away?: boolean | null
          is_trick_play?: boolean | null
          n_blitzers?: number | null
          n_defense_box?: number | null
          n_offense_backfield?: number | null
          n_pass_rushers?: number | null
          nflverse_game_id?: string | null
          nflverse_play_id?: string | null
          qb_location?: string | null
          read_thrown?: boolean | null
          season?: number | null
          starting_hash?: string | null
          updated_at?: string
          week?: number | null
        }
        Update: {
          date_pulled?: string | null
          ftn_game_id?: string
          ftn_play_id?: number
          is_catchable_ball?: boolean | null
          is_contested_ball?: boolean | null
          is_created_reception?: boolean | null
          is_drop?: boolean | null
          is_interception_worthy?: boolean | null
          is_motion?: boolean | null
          is_no_huddle?: boolean | null
          is_play_action?: boolean | null
          is_qb_fault_sack?: boolean | null
          is_qb_out_of_pocket?: boolean | null
          is_qb_sneak?: boolean | null
          is_rpo?: boolean | null
          is_screen_pass?: boolean | null
          is_throw_away?: boolean | null
          is_trick_play?: boolean | null
          n_blitzers?: number | null
          n_defense_box?: number | null
          n_offense_backfield?: number | null
          n_pass_rushers?: number | null
          nflverse_game_id?: string | null
          nflverse_play_id?: string | null
          qb_location?: string | null
          read_thrown?: boolean | null
          season?: number | null
          starting_hash?: string | null
          updated_at?: string
          week?: number | null
        }
        Relationships: []
      }
      games: {
        Row: {
          away_moneyline: number | null
          away_score: number | null
          away_spread_odds: number | null
          away_team_id: string
          game_id: string
          game_type: string
          gameday: string | null
          gametime: string | null
          home_moneyline: number | null
          home_score: number | null
          home_spread_odds: number | null
          home_team_id: string
          location: string | null
          market_updated_at: string | null
          over_odds: number | null
          season: number
          spread_line: number | null
          total_line: number | null
          under_odds: number | null
          updated_at: string
          week: number | null
        }
        ComputedFields: never
        Insert: {
          away_moneyline?: number | null
          away_score?: number | null
          away_spread_odds?: number | null
          away_team_id: string
          game_id: string
          game_type: string
          gameday?: string | null
          gametime?: string | null
          home_moneyline?: number | null
          home_score?: number | null
          home_spread_odds?: number | null
          home_team_id: string
          location?: string | null
          market_updated_at?: string | null
          over_odds?: number | null
          season: number
          spread_line?: number | null
          total_line?: number | null
          under_odds?: number | null
          updated_at?: string
          week?: number | null
        }
        Update: {
          away_moneyline?: number | null
          away_score?: number | null
          away_spread_odds?: number | null
          away_team_id?: string
          game_id?: string
          game_type?: string
          gameday?: string | null
          gametime?: string | null
          home_moneyline?: number | null
          home_score?: number | null
          home_spread_odds?: number | null
          home_team_id?: string
          location?: string | null
          market_updated_at?: string | null
          over_odds?: number | null
          season?: number
          spread_line?: number | null
          total_line?: number | null
          under_odds?: number | null
          updated_at?: string
          week?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "games_away_team_id_season_fkey"
            columns: ["away_team_id", "season"]
            isOneToOne: false
            referencedRelation: "schedules"
            referencedColumns: ["team_id", "season"]
          },
          {
            foreignKeyName: "games_home_team_id_season_fkey"
            columns: ["home_team_id", "season"]
            isOneToOne: false
            referencedRelation: "schedules"
            referencedColumns: ["team_id", "season"]
          },
        ]
      }
      ingestion_runs: {
        Row: {
          created_at: string
          diagnostics: Json | null
          errors: Json | null
          finished_at: string | null
          id: string
          source: string
          started_at: string
          status: string
          teams_written: number | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          diagnostics?: Json | null
          errors?: Json | null
          finished_at?: string | null
          id?: string
          source?: string
          started_at: string
          status: string
          teams_written?: number | null
        }
        Update: {
          created_at?: string
          diagnostics?: Json | null
          errors?: Json | null
          finished_at?: string | null
          id?: string
          source?: string
          started_at?: string
          status?: string
          teams_written?: number | null
        }
        Relationships: []
      }
      nflverse_player_season: {
        Row: {
          air_yards_share: number | null
          attempts: number | null
          carries: number | null
          completions: number | null
          def_2pt_atts: number | null
          def_2pt_made: number | null
          def_fg_blocks: number | null
          def_fumbles: number | null
          def_fumbles_forced: number | null
          def_interception_yards: number | null
          def_interceptions: number | null
          def_pass_defended: number | null
          def_pat_blocks: number | null
          def_punt_blocks: number | null
          def_qb_hits: number | null
          def_sack_yards: number | null
          def_sacks: number | null
          def_safeties: number | null
          def_tackle_assists: number | null
          def_tackles_for_loss: number | null
          def_tackles_for_loss_yards: number | null
          def_tackles_solo: number | null
          def_tackles_with_assist: number | null
          def_tds: number | null
          fantasy_points: number | null
          fantasy_points_ppr: number | null
          fg_att: number | null
          fg_blocked: number | null
          fg_blocked_distance: string | null
          fg_blocked_list: string | null
          fg_long: number | null
          fg_made: number | null
          fg_made_0_19: number | null
          fg_made_20_29: number | null
          fg_made_30_39: number | null
          fg_made_40_49: number | null
          fg_made_50_59: number | null
          fg_made_60_: number | null
          fg_made_distance: string | null
          fg_made_list: string | null
          fg_missed: number | null
          fg_missed_0_19: number | null
          fg_missed_20_29: number | null
          fg_missed_30_39: number | null
          fg_missed_40_49: number | null
          fg_missed_50_59: number | null
          fg_missed_60_: number | null
          fg_missed_distance: string | null
          fg_missed_list: string | null
          fg_pct: number | null
          fumble_recovery_opp: number | null
          fumble_recovery_own: number | null
          fumble_recovery_tds: number | null
          fumble_recovery_yards_opp: number | null
          fumble_recovery_yards_own: number | null
          fumbles_forced_by_opp: number | null
          fumbles_lost_total: number | null
          fumbles_not_forced: number | null
          fumbles_out_of_bounds: number | null
          fumbles_total: number | null
          games: number | null
          gwfg_att: number | null
          gwfg_blocked: number | null
          gwfg_distance_list: string | null
          gwfg_made: number | null
          gwfg_missed: number | null
          headshot_url: string | null
          kickoff_return_yards: number | null
          kickoff_returns: number | null
          misc_yards: number | null
          pacr: number | null
          passing_10: number | null
          passing_16: number | null
          passing_20: number | null
          passing_2pt_conversions: number | null
          passing_40: number | null
          passing_air_yards: number | null
          passing_cpoe: number | null
          passing_epa: number | null
          passing_first_downs: number | null
          passing_interceptions: number | null
          passing_tds: number | null
          passing_yards: number | null
          passing_yards_after_catch: number | null
          pat_att: number | null
          pat_blocked: number | null
          pat_made: number | null
          pat_missed: number | null
          pat_pct: number | null
          penalties: number | null
          penalty_yards: number | null
          player_display_name: string | null
          player_id: string | null
          player_name: string | null
          position: string | null
          position_group: string | null
          pt_att: number | null
          pt_blocked: number | null
          pt_downed: number | null
          pt_fair_caught: number | null
          pt_inside_20: number | null
          pt_long: number | null
          pt_net_yards: number | null
          pt_out_of_bounds: number | null
          pt_return_tds: number | null
          pt_return_yards: number | null
          pt_returned: number | null
          pt_touchback: number | null
          pt_yards: number | null
          punt_return_yards: number | null
          punt_returns: number | null
          racr: number | null
          receiving_10: number | null
          receiving_16: number | null
          receiving_20: number | null
          receiving_2pt_conversions: number | null
          receiving_40: number | null
          receiving_air_yards: number | null
          receiving_epa: number | null
          receiving_first_downs: number | null
          receiving_fumbles: number | null
          receiving_fumbles_lost: number | null
          receiving_tds: number | null
          receiving_yards: number | null
          receiving_yards_after_catch: number | null
          recent_team: string | null
          receptions: number | null
          rushing_10: number | null
          rushing_12: number | null
          rushing_20: number | null
          rushing_2pt_conversions: number | null
          rushing_40: number | null
          rushing_epa: number | null
          rushing_first_downs: number | null
          rushing_fumbles: number | null
          rushing_fumbles_lost: number | null
          rushing_tds: number | null
          rushing_yards: number | null
          sack_fumbles: number | null
          sack_fumbles_lost: number | null
          sack_yards_lost: number | null
          sacks_suffered: number | null
          season: number
          season_type: string
          source_player_id: string
          special_teams_tds: number | null
          target_share: number | null
          targets: number | null
          updated_at: string
          wopr: number | null
        }
        ComputedFields: never
        Insert: {
          air_yards_share?: number | null
          attempts?: number | null
          carries?: number | null
          completions?: number | null
          def_2pt_atts?: number | null
          def_2pt_made?: number | null
          def_fg_blocks?: number | null
          def_fumbles?: number | null
          def_fumbles_forced?: number | null
          def_interception_yards?: number | null
          def_interceptions?: number | null
          def_pass_defended?: number | null
          def_pat_blocks?: number | null
          def_punt_blocks?: number | null
          def_qb_hits?: number | null
          def_sack_yards?: number | null
          def_sacks?: number | null
          def_safeties?: number | null
          def_tackle_assists?: number | null
          def_tackles_for_loss?: number | null
          def_tackles_for_loss_yards?: number | null
          def_tackles_solo?: number | null
          def_tackles_with_assist?: number | null
          def_tds?: number | null
          fantasy_points?: number | null
          fantasy_points_ppr?: number | null
          fg_att?: number | null
          fg_blocked?: number | null
          fg_blocked_distance?: string | null
          fg_blocked_list?: string | null
          fg_long?: number | null
          fg_made?: number | null
          fg_made_0_19?: number | null
          fg_made_20_29?: number | null
          fg_made_30_39?: number | null
          fg_made_40_49?: number | null
          fg_made_50_59?: number | null
          fg_made_60_?: number | null
          fg_made_distance?: string | null
          fg_made_list?: string | null
          fg_missed?: number | null
          fg_missed_0_19?: number | null
          fg_missed_20_29?: number | null
          fg_missed_30_39?: number | null
          fg_missed_40_49?: number | null
          fg_missed_50_59?: number | null
          fg_missed_60_?: number | null
          fg_missed_distance?: string | null
          fg_missed_list?: string | null
          fg_pct?: number | null
          fumble_recovery_opp?: number | null
          fumble_recovery_own?: number | null
          fumble_recovery_tds?: number | null
          fumble_recovery_yards_opp?: number | null
          fumble_recovery_yards_own?: number | null
          fumbles_forced_by_opp?: number | null
          fumbles_lost_total?: number | null
          fumbles_not_forced?: number | null
          fumbles_out_of_bounds?: number | null
          fumbles_total?: number | null
          games?: number | null
          gwfg_att?: number | null
          gwfg_blocked?: number | null
          gwfg_distance_list?: string | null
          gwfg_made?: number | null
          gwfg_missed?: number | null
          headshot_url?: string | null
          kickoff_return_yards?: number | null
          kickoff_returns?: number | null
          misc_yards?: number | null
          pacr?: number | null
          passing_10?: number | null
          passing_16?: number | null
          passing_20?: number | null
          passing_2pt_conversions?: number | null
          passing_40?: number | null
          passing_air_yards?: number | null
          passing_cpoe?: number | null
          passing_epa?: number | null
          passing_first_downs?: number | null
          passing_interceptions?: number | null
          passing_tds?: number | null
          passing_yards?: number | null
          passing_yards_after_catch?: number | null
          pat_att?: number | null
          pat_blocked?: number | null
          pat_made?: number | null
          pat_missed?: number | null
          pat_pct?: number | null
          penalties?: number | null
          penalty_yards?: number | null
          player_display_name?: string | null
          player_id?: string | null
          player_name?: string | null
          position?: string | null
          position_group?: string | null
          pt_att?: number | null
          pt_blocked?: number | null
          pt_downed?: number | null
          pt_fair_caught?: number | null
          pt_inside_20?: number | null
          pt_long?: number | null
          pt_net_yards?: number | null
          pt_out_of_bounds?: number | null
          pt_return_tds?: number | null
          pt_return_yards?: number | null
          pt_returned?: number | null
          pt_touchback?: number | null
          pt_yards?: number | null
          punt_return_yards?: number | null
          punt_returns?: number | null
          racr?: number | null
          receiving_10?: number | null
          receiving_16?: number | null
          receiving_20?: number | null
          receiving_2pt_conversions?: number | null
          receiving_40?: number | null
          receiving_air_yards?: number | null
          receiving_epa?: number | null
          receiving_first_downs?: number | null
          receiving_fumbles?: number | null
          receiving_fumbles_lost?: number | null
          receiving_tds?: number | null
          receiving_yards?: number | null
          receiving_yards_after_catch?: number | null
          recent_team?: string | null
          receptions?: number | null
          rushing_10?: number | null
          rushing_12?: number | null
          rushing_20?: number | null
          rushing_2pt_conversions?: number | null
          rushing_40?: number | null
          rushing_epa?: number | null
          rushing_first_downs?: number | null
          rushing_fumbles?: number | null
          rushing_fumbles_lost?: number | null
          rushing_tds?: number | null
          rushing_yards?: number | null
          sack_fumbles?: number | null
          sack_fumbles_lost?: number | null
          sack_yards_lost?: number | null
          sacks_suffered?: number | null
          season: number
          season_type?: string
          source_player_id: string
          special_teams_tds?: number | null
          target_share?: number | null
          targets?: number | null
          updated_at?: string
          wopr?: number | null
        }
        Update: {
          air_yards_share?: number | null
          attempts?: number | null
          carries?: number | null
          completions?: number | null
          def_2pt_atts?: number | null
          def_2pt_made?: number | null
          def_fg_blocks?: number | null
          def_fumbles?: number | null
          def_fumbles_forced?: number | null
          def_interception_yards?: number | null
          def_interceptions?: number | null
          def_pass_defended?: number | null
          def_pat_blocks?: number | null
          def_punt_blocks?: number | null
          def_qb_hits?: number | null
          def_sack_yards?: number | null
          def_sacks?: number | null
          def_safeties?: number | null
          def_tackle_assists?: number | null
          def_tackles_for_loss?: number | null
          def_tackles_for_loss_yards?: number | null
          def_tackles_solo?: number | null
          def_tackles_with_assist?: number | null
          def_tds?: number | null
          fantasy_points?: number | null
          fantasy_points_ppr?: number | null
          fg_att?: number | null
          fg_blocked?: number | null
          fg_blocked_distance?: string | null
          fg_blocked_list?: string | null
          fg_long?: number | null
          fg_made?: number | null
          fg_made_0_19?: number | null
          fg_made_20_29?: number | null
          fg_made_30_39?: number | null
          fg_made_40_49?: number | null
          fg_made_50_59?: number | null
          fg_made_60_?: number | null
          fg_made_distance?: string | null
          fg_made_list?: string | null
          fg_missed?: number | null
          fg_missed_0_19?: number | null
          fg_missed_20_29?: number | null
          fg_missed_30_39?: number | null
          fg_missed_40_49?: number | null
          fg_missed_50_59?: number | null
          fg_missed_60_?: number | null
          fg_missed_distance?: string | null
          fg_missed_list?: string | null
          fg_pct?: number | null
          fumble_recovery_opp?: number | null
          fumble_recovery_own?: number | null
          fumble_recovery_tds?: number | null
          fumble_recovery_yards_opp?: number | null
          fumble_recovery_yards_own?: number | null
          fumbles_forced_by_opp?: number | null
          fumbles_lost_total?: number | null
          fumbles_not_forced?: number | null
          fumbles_out_of_bounds?: number | null
          fumbles_total?: number | null
          games?: number | null
          gwfg_att?: number | null
          gwfg_blocked?: number | null
          gwfg_distance_list?: string | null
          gwfg_made?: number | null
          gwfg_missed?: number | null
          headshot_url?: string | null
          kickoff_return_yards?: number | null
          kickoff_returns?: number | null
          misc_yards?: number | null
          pacr?: number | null
          passing_10?: number | null
          passing_16?: number | null
          passing_20?: number | null
          passing_2pt_conversions?: number | null
          passing_40?: number | null
          passing_air_yards?: number | null
          passing_cpoe?: number | null
          passing_epa?: number | null
          passing_first_downs?: number | null
          passing_interceptions?: number | null
          passing_tds?: number | null
          passing_yards?: number | null
          passing_yards_after_catch?: number | null
          pat_att?: number | null
          pat_blocked?: number | null
          pat_made?: number | null
          pat_missed?: number | null
          pat_pct?: number | null
          penalties?: number | null
          penalty_yards?: number | null
          player_display_name?: string | null
          player_id?: string | null
          player_name?: string | null
          position?: string | null
          position_group?: string | null
          pt_att?: number | null
          pt_blocked?: number | null
          pt_downed?: number | null
          pt_fair_caught?: number | null
          pt_inside_20?: number | null
          pt_long?: number | null
          pt_net_yards?: number | null
          pt_out_of_bounds?: number | null
          pt_return_tds?: number | null
          pt_return_yards?: number | null
          pt_returned?: number | null
          pt_touchback?: number | null
          pt_yards?: number | null
          punt_return_yards?: number | null
          punt_returns?: number | null
          racr?: number | null
          receiving_10?: number | null
          receiving_16?: number | null
          receiving_20?: number | null
          receiving_2pt_conversions?: number | null
          receiving_40?: number | null
          receiving_air_yards?: number | null
          receiving_epa?: number | null
          receiving_first_downs?: number | null
          receiving_fumbles?: number | null
          receiving_fumbles_lost?: number | null
          receiving_tds?: number | null
          receiving_yards?: number | null
          receiving_yards_after_catch?: number | null
          recent_team?: string | null
          receptions?: number | null
          rushing_10?: number | null
          rushing_12?: number | null
          rushing_20?: number | null
          rushing_2pt_conversions?: number | null
          rushing_40?: number | null
          rushing_epa?: number | null
          rushing_first_downs?: number | null
          rushing_fumbles?: number | null
          rushing_fumbles_lost?: number | null
          rushing_tds?: number | null
          rushing_yards?: number | null
          sack_fumbles?: number | null
          sack_fumbles_lost?: number | null
          sack_yards_lost?: number | null
          sacks_suffered?: number | null
          season?: number
          season_type?: string
          source_player_id?: string
          special_teams_tds?: number | null
          target_share?: number | null
          targets?: number | null
          updated_at?: string
          wopr?: number | null
        }
        Relationships: []
      }
      nflverse_player_week: {
        Row: {
          air_yards_share: number | null
          attempts: number | null
          carries: number | null
          completions: number | null
          def_2pt_atts: number | null
          def_2pt_made: number | null
          def_fg_blocks: number | null
          def_fumbles: number | null
          def_fumbles_forced: number | null
          def_interception_yards: number | null
          def_interceptions: number | null
          def_pass_defended: number | null
          def_pat_blocks: number | null
          def_punt_blocks: number | null
          def_qb_hits: number | null
          def_sack_yards: number | null
          def_sacks: number | null
          def_safeties: number | null
          def_tackle_assists: number | null
          def_tackles_for_loss: number | null
          def_tackles_for_loss_yards: number | null
          def_tackles_solo: number | null
          def_tackles_with_assist: number | null
          def_tds: number | null
          fantasy_points: number | null
          fantasy_points_ppr: number | null
          fg_att: number | null
          fg_blocked: number | null
          fg_blocked_distance: string | null
          fg_blocked_list: string | null
          fg_long: number | null
          fg_made: number | null
          fg_made_0_19: number | null
          fg_made_20_29: number | null
          fg_made_30_39: number | null
          fg_made_40_49: number | null
          fg_made_50_59: number | null
          fg_made_60_: number | null
          fg_made_distance: string | null
          fg_made_list: string | null
          fg_missed: number | null
          fg_missed_0_19: number | null
          fg_missed_20_29: number | null
          fg_missed_30_39: number | null
          fg_missed_40_49: number | null
          fg_missed_50_59: number | null
          fg_missed_60_: number | null
          fg_missed_distance: string | null
          fg_missed_list: string | null
          fg_pct: number | null
          fumble_recovery_opp: number | null
          fumble_recovery_own: number | null
          fumble_recovery_tds: number | null
          fumble_recovery_yards_opp: number | null
          fumble_recovery_yards_own: number | null
          fumbles_forced_by_opp: number | null
          fumbles_lost_total: number | null
          fumbles_not_forced: number | null
          fumbles_out_of_bounds: number | null
          fumbles_total: number | null
          game_id: string | null
          gwfg_att: number | null
          gwfg_blocked: number | null
          gwfg_distance: string | null
          gwfg_made: number | null
          gwfg_missed: number | null
          headshot_url: string | null
          kickoff_return_yards: number | null
          kickoff_returns: number | null
          misc_yards: number | null
          opponent_team: string | null
          pacr: number | null
          passing_10: number | null
          passing_16: number | null
          passing_20: number | null
          passing_2pt_conversions: number | null
          passing_40: number | null
          passing_air_yards: number | null
          passing_cpoe: number | null
          passing_epa: number | null
          passing_first_downs: number | null
          passing_interceptions: number | null
          passing_tds: number | null
          passing_yards: number | null
          passing_yards_after_catch: number | null
          pat_att: number | null
          pat_blocked: number | null
          pat_made: number | null
          pat_missed: number | null
          pat_pct: number | null
          penalties: number | null
          penalty_yards: number | null
          player_display_name: string | null
          player_id: string | null
          player_name: string | null
          position: string | null
          position_group: string | null
          pt_att: number | null
          pt_blocked: number | null
          pt_downed: number | null
          pt_fair_caught: number | null
          pt_inside_20: number | null
          pt_long: number | null
          pt_net_yards: number | null
          pt_out_of_bounds: number | null
          pt_return_tds: number | null
          pt_return_yards: number | null
          pt_returned: number | null
          pt_touchback: number | null
          pt_yards: number | null
          punt_return_yards: number | null
          punt_returns: number | null
          racr: number | null
          receiving_10: number | null
          receiving_16: number | null
          receiving_20: number | null
          receiving_2pt_conversions: number | null
          receiving_40: number | null
          receiving_air_yards: number | null
          receiving_epa: number | null
          receiving_first_downs: number | null
          receiving_fumbles: number | null
          receiving_fumbles_lost: number | null
          receiving_tds: number | null
          receiving_yards: number | null
          receiving_yards_after_catch: number | null
          receptions: number | null
          rushing_10: number | null
          rushing_12: number | null
          rushing_20: number | null
          rushing_2pt_conversions: number | null
          rushing_40: number | null
          rushing_epa: number | null
          rushing_first_downs: number | null
          rushing_fumbles: number | null
          rushing_fumbles_lost: number | null
          rushing_tds: number | null
          rushing_yards: number | null
          sack_fumbles: number | null
          sack_fumbles_lost: number | null
          sack_yards_lost: number | null
          sacks_suffered: number | null
          season: number
          season_type: string
          source_player_id: string
          special_teams_tds: number | null
          target_share: number | null
          targets: number | null
          team: string | null
          updated_at: string
          week: number
          wopr: number | null
        }
        ComputedFields: never
        Insert: {
          air_yards_share?: number | null
          attempts?: number | null
          carries?: number | null
          completions?: number | null
          def_2pt_atts?: number | null
          def_2pt_made?: number | null
          def_fg_blocks?: number | null
          def_fumbles?: number | null
          def_fumbles_forced?: number | null
          def_interception_yards?: number | null
          def_interceptions?: number | null
          def_pass_defended?: number | null
          def_pat_blocks?: number | null
          def_punt_blocks?: number | null
          def_qb_hits?: number | null
          def_sack_yards?: number | null
          def_sacks?: number | null
          def_safeties?: number | null
          def_tackle_assists?: number | null
          def_tackles_for_loss?: number | null
          def_tackles_for_loss_yards?: number | null
          def_tackles_solo?: number | null
          def_tackles_with_assist?: number | null
          def_tds?: number | null
          fantasy_points?: number | null
          fantasy_points_ppr?: number | null
          fg_att?: number | null
          fg_blocked?: number | null
          fg_blocked_distance?: string | null
          fg_blocked_list?: string | null
          fg_long?: number | null
          fg_made?: number | null
          fg_made_0_19?: number | null
          fg_made_20_29?: number | null
          fg_made_30_39?: number | null
          fg_made_40_49?: number | null
          fg_made_50_59?: number | null
          fg_made_60_?: number | null
          fg_made_distance?: string | null
          fg_made_list?: string | null
          fg_missed?: number | null
          fg_missed_0_19?: number | null
          fg_missed_20_29?: number | null
          fg_missed_30_39?: number | null
          fg_missed_40_49?: number | null
          fg_missed_50_59?: number | null
          fg_missed_60_?: number | null
          fg_missed_distance?: string | null
          fg_missed_list?: string | null
          fg_pct?: number | null
          fumble_recovery_opp?: number | null
          fumble_recovery_own?: number | null
          fumble_recovery_tds?: number | null
          fumble_recovery_yards_opp?: number | null
          fumble_recovery_yards_own?: number | null
          fumbles_forced_by_opp?: number | null
          fumbles_lost_total?: number | null
          fumbles_not_forced?: number | null
          fumbles_out_of_bounds?: number | null
          fumbles_total?: number | null
          game_id?: string | null
          gwfg_att?: number | null
          gwfg_blocked?: number | null
          gwfg_distance?: string | null
          gwfg_made?: number | null
          gwfg_missed?: number | null
          headshot_url?: string | null
          kickoff_return_yards?: number | null
          kickoff_returns?: number | null
          misc_yards?: number | null
          opponent_team?: string | null
          pacr?: number | null
          passing_10?: number | null
          passing_16?: number | null
          passing_20?: number | null
          passing_2pt_conversions?: number | null
          passing_40?: number | null
          passing_air_yards?: number | null
          passing_cpoe?: number | null
          passing_epa?: number | null
          passing_first_downs?: number | null
          passing_interceptions?: number | null
          passing_tds?: number | null
          passing_yards?: number | null
          passing_yards_after_catch?: number | null
          pat_att?: number | null
          pat_blocked?: number | null
          pat_made?: number | null
          pat_missed?: number | null
          pat_pct?: number | null
          penalties?: number | null
          penalty_yards?: number | null
          player_display_name?: string | null
          player_id?: string | null
          player_name?: string | null
          position?: string | null
          position_group?: string | null
          pt_att?: number | null
          pt_blocked?: number | null
          pt_downed?: number | null
          pt_fair_caught?: number | null
          pt_inside_20?: number | null
          pt_long?: number | null
          pt_net_yards?: number | null
          pt_out_of_bounds?: number | null
          pt_return_tds?: number | null
          pt_return_yards?: number | null
          pt_returned?: number | null
          pt_touchback?: number | null
          pt_yards?: number | null
          punt_return_yards?: number | null
          punt_returns?: number | null
          racr?: number | null
          receiving_10?: number | null
          receiving_16?: number | null
          receiving_20?: number | null
          receiving_2pt_conversions?: number | null
          receiving_40?: number | null
          receiving_air_yards?: number | null
          receiving_epa?: number | null
          receiving_first_downs?: number | null
          receiving_fumbles?: number | null
          receiving_fumbles_lost?: number | null
          receiving_tds?: number | null
          receiving_yards?: number | null
          receiving_yards_after_catch?: number | null
          receptions?: number | null
          rushing_10?: number | null
          rushing_12?: number | null
          rushing_20?: number | null
          rushing_2pt_conversions?: number | null
          rushing_40?: number | null
          rushing_epa?: number | null
          rushing_first_downs?: number | null
          rushing_fumbles?: number | null
          rushing_fumbles_lost?: number | null
          rushing_tds?: number | null
          rushing_yards?: number | null
          sack_fumbles?: number | null
          sack_fumbles_lost?: number | null
          sack_yards_lost?: number | null
          sacks_suffered?: number | null
          season: number
          season_type?: string
          source_player_id: string
          special_teams_tds?: number | null
          target_share?: number | null
          targets?: number | null
          team?: string | null
          updated_at?: string
          week: number
          wopr?: number | null
        }
        Update: {
          air_yards_share?: number | null
          attempts?: number | null
          carries?: number | null
          completions?: number | null
          def_2pt_atts?: number | null
          def_2pt_made?: number | null
          def_fg_blocks?: number | null
          def_fumbles?: number | null
          def_fumbles_forced?: number | null
          def_interception_yards?: number | null
          def_interceptions?: number | null
          def_pass_defended?: number | null
          def_pat_blocks?: number | null
          def_punt_blocks?: number | null
          def_qb_hits?: number | null
          def_sack_yards?: number | null
          def_sacks?: number | null
          def_safeties?: number | null
          def_tackle_assists?: number | null
          def_tackles_for_loss?: number | null
          def_tackles_for_loss_yards?: number | null
          def_tackles_solo?: number | null
          def_tackles_with_assist?: number | null
          def_tds?: number | null
          fantasy_points?: number | null
          fantasy_points_ppr?: number | null
          fg_att?: number | null
          fg_blocked?: number | null
          fg_blocked_distance?: string | null
          fg_blocked_list?: string | null
          fg_long?: number | null
          fg_made?: number | null
          fg_made_0_19?: number | null
          fg_made_20_29?: number | null
          fg_made_30_39?: number | null
          fg_made_40_49?: number | null
          fg_made_50_59?: number | null
          fg_made_60_?: number | null
          fg_made_distance?: string | null
          fg_made_list?: string | null
          fg_missed?: number | null
          fg_missed_0_19?: number | null
          fg_missed_20_29?: number | null
          fg_missed_30_39?: number | null
          fg_missed_40_49?: number | null
          fg_missed_50_59?: number | null
          fg_missed_60_?: number | null
          fg_missed_distance?: string | null
          fg_missed_list?: string | null
          fg_pct?: number | null
          fumble_recovery_opp?: number | null
          fumble_recovery_own?: number | null
          fumble_recovery_tds?: number | null
          fumble_recovery_yards_opp?: number | null
          fumble_recovery_yards_own?: number | null
          fumbles_forced_by_opp?: number | null
          fumbles_lost_total?: number | null
          fumbles_not_forced?: number | null
          fumbles_out_of_bounds?: number | null
          fumbles_total?: number | null
          game_id?: string | null
          gwfg_att?: number | null
          gwfg_blocked?: number | null
          gwfg_distance?: string | null
          gwfg_made?: number | null
          gwfg_missed?: number | null
          headshot_url?: string | null
          kickoff_return_yards?: number | null
          kickoff_returns?: number | null
          misc_yards?: number | null
          opponent_team?: string | null
          pacr?: number | null
          passing_10?: number | null
          passing_16?: number | null
          passing_20?: number | null
          passing_2pt_conversions?: number | null
          passing_40?: number | null
          passing_air_yards?: number | null
          passing_cpoe?: number | null
          passing_epa?: number | null
          passing_first_downs?: number | null
          passing_interceptions?: number | null
          passing_tds?: number | null
          passing_yards?: number | null
          passing_yards_after_catch?: number | null
          pat_att?: number | null
          pat_blocked?: number | null
          pat_made?: number | null
          pat_missed?: number | null
          pat_pct?: number | null
          penalties?: number | null
          penalty_yards?: number | null
          player_display_name?: string | null
          player_id?: string | null
          player_name?: string | null
          position?: string | null
          position_group?: string | null
          pt_att?: number | null
          pt_blocked?: number | null
          pt_downed?: number | null
          pt_fair_caught?: number | null
          pt_inside_20?: number | null
          pt_long?: number | null
          pt_net_yards?: number | null
          pt_out_of_bounds?: number | null
          pt_return_tds?: number | null
          pt_return_yards?: number | null
          pt_returned?: number | null
          pt_touchback?: number | null
          pt_yards?: number | null
          punt_return_yards?: number | null
          punt_returns?: number | null
          racr?: number | null
          receiving_10?: number | null
          receiving_16?: number | null
          receiving_20?: number | null
          receiving_2pt_conversions?: number | null
          receiving_40?: number | null
          receiving_air_yards?: number | null
          receiving_epa?: number | null
          receiving_first_downs?: number | null
          receiving_fumbles?: number | null
          receiving_fumbles_lost?: number | null
          receiving_tds?: number | null
          receiving_yards?: number | null
          receiving_yards_after_catch?: number | null
          receptions?: number | null
          rushing_10?: number | null
          rushing_12?: number | null
          rushing_20?: number | null
          rushing_2pt_conversions?: number | null
          rushing_40?: number | null
          rushing_epa?: number | null
          rushing_first_downs?: number | null
          rushing_fumbles?: number | null
          rushing_fumbles_lost?: number | null
          rushing_tds?: number | null
          rushing_yards?: number | null
          sack_fumbles?: number | null
          sack_fumbles_lost?: number | null
          sack_yards_lost?: number | null
          sacks_suffered?: number | null
          season?: number
          season_type?: string
          source_player_id?: string
          special_teams_tds?: number | null
          target_share?: number | null
          targets?: number | null
          team?: string | null
          updated_at?: string
          week?: number
          wopr?: number | null
        }
        Relationships: []
      }
      ngs_player_week: {
        Row: {
          aggressiveness: number | null
          attempts: number | null
          avg_air_distance: string | null
          avg_air_yards_differential: number | null
          avg_air_yards_to_sticks: number | null
          avg_completed_air_yards: number | null
          avg_cushion: number | null
          avg_expected_yac: number | null
          avg_intended_air_yards: number | null
          avg_rush_yards: number | null
          avg_separation: number | null
          avg_time_to_los: number | null
          avg_time_to_throw: number | null
          avg_yac: number | null
          avg_yac_above_expectation: number | null
          catch_percentage: number | null
          completion_percentage: number | null
          completion_percentage_above_expectation: number | null
          completions: number | null
          efficiency: number | null
          expected_completion_percentage: number | null
          expected_rush_yards: number | null
          interceptions: number | null
          max_air_distance: string | null
          max_completed_air_distance: string | null
          pass_touchdowns: number | null
          pass_yards: number | null
          passer_rating: number | null
          percent_attempts_gte_eight_defenders: number | null
          percent_share_of_intended_air_yards: number | null
          player_display_name: string | null
          player_first_name: string | null
          player_id: string | null
          player_jersey_number: number | null
          player_last_name: string | null
          player_position: string | null
          player_short_name: string | null
          rec_touchdowns: number | null
          receptions: number | null
          rush_attempts: number | null
          rush_pct_over_expected: number | null
          rush_touchdowns: number | null
          rush_yards: number | null
          rush_yards_over_expected: number | null
          rush_yards_over_expected_per_att: number | null
          season: number
          season_type: string
          source_player_id: string
          stat_category: string
          targets: number | null
          team_abbr: string | null
          updated_at: string
          week: number
          yards: number | null
        }
        ComputedFields: never
        Insert: {
          aggressiveness?: number | null
          attempts?: number | null
          avg_air_distance?: string | null
          avg_air_yards_differential?: number | null
          avg_air_yards_to_sticks?: number | null
          avg_completed_air_yards?: number | null
          avg_cushion?: number | null
          avg_expected_yac?: number | null
          avg_intended_air_yards?: number | null
          avg_rush_yards?: number | null
          avg_separation?: number | null
          avg_time_to_los?: number | null
          avg_time_to_throw?: number | null
          avg_yac?: number | null
          avg_yac_above_expectation?: number | null
          catch_percentage?: number | null
          completion_percentage?: number | null
          completion_percentage_above_expectation?: number | null
          completions?: number | null
          efficiency?: number | null
          expected_completion_percentage?: number | null
          expected_rush_yards?: number | null
          interceptions?: number | null
          max_air_distance?: string | null
          max_completed_air_distance?: string | null
          pass_touchdowns?: number | null
          pass_yards?: number | null
          passer_rating?: number | null
          percent_attempts_gte_eight_defenders?: number | null
          percent_share_of_intended_air_yards?: number | null
          player_display_name?: string | null
          player_first_name?: string | null
          player_id?: string | null
          player_jersey_number?: number | null
          player_last_name?: string | null
          player_position?: string | null
          player_short_name?: string | null
          rec_touchdowns?: number | null
          receptions?: number | null
          rush_attempts?: number | null
          rush_pct_over_expected?: number | null
          rush_touchdowns?: number | null
          rush_yards?: number | null
          rush_yards_over_expected?: number | null
          rush_yards_over_expected_per_att?: number | null
          season: number
          season_type?: string
          source_player_id: string
          stat_category: string
          targets?: number | null
          team_abbr?: string | null
          updated_at?: string
          week: number
          yards?: number | null
        }
        Update: {
          aggressiveness?: number | null
          attempts?: number | null
          avg_air_distance?: string | null
          avg_air_yards_differential?: number | null
          avg_air_yards_to_sticks?: number | null
          avg_completed_air_yards?: number | null
          avg_cushion?: number | null
          avg_expected_yac?: number | null
          avg_intended_air_yards?: number | null
          avg_rush_yards?: number | null
          avg_separation?: number | null
          avg_time_to_los?: number | null
          avg_time_to_throw?: number | null
          avg_yac?: number | null
          avg_yac_above_expectation?: number | null
          catch_percentage?: number | null
          completion_percentage?: number | null
          completion_percentage_above_expectation?: number | null
          completions?: number | null
          efficiency?: number | null
          expected_completion_percentage?: number | null
          expected_rush_yards?: number | null
          interceptions?: number | null
          max_air_distance?: string | null
          max_completed_air_distance?: string | null
          pass_touchdowns?: number | null
          pass_yards?: number | null
          passer_rating?: number | null
          percent_attempts_gte_eight_defenders?: number | null
          percent_share_of_intended_air_yards?: number | null
          player_display_name?: string | null
          player_first_name?: string | null
          player_id?: string | null
          player_jersey_number?: number | null
          player_last_name?: string | null
          player_position?: string | null
          player_short_name?: string | null
          rec_touchdowns?: number | null
          receptions?: number | null
          rush_attempts?: number | null
          rush_pct_over_expected?: number | null
          rush_touchdowns?: number | null
          rush_yards?: number | null
          rush_yards_over_expected?: number | null
          rush_yards_over_expected_per_att?: number | null
          season?: number
          season_type?: string
          source_player_id?: string
          stat_category?: string
          targets?: number | null
          team_abbr?: string | null
          updated_at?: string
          week?: number
          yards?: number | null
        }
        Relationships: []
      }
      pfr_player_week: {
        Row: {
          carries: number | null
          def_adot: number | null
          def_air_yards_completed: number | null
          def_completion_pct: number | null
          def_completions_allowed: number | null
          def_ints: number | null
          def_missed_tackle_pct: number | null
          def_missed_tackles: number | null
          def_passer_rating_allowed: number | null
          def_pressures: number | null
          def_receiving_td_allowed: number | null
          def_sacks: number | null
          def_tackles_combined: number | null
          def_targets: number | null
          def_times_blitzed: number | null
          def_times_hitqb: number | null
          def_times_hurried: number | null
          def_yards_after_catch: number | null
          def_yards_allowed: number | null
          def_yards_allowed_per_cmp: number | null
          def_yards_allowed_per_tgt: number | null
          game_id: string | null
          game_type: number | null
          opponent: string | null
          passing_bad_throw_pct: number | null
          passing_bad_throws: number | null
          passing_drop_pct: number | null
          passing_drops: number | null
          pfr_game_id: string | null
          pfr_player_name: number | null
          player_id: string | null
          receiving_broken_tackles: number | null
          receiving_drop: number | null
          receiving_drop_pct: number | null
          receiving_int: number | null
          receiving_rat: number | null
          rushing_broken_tackles: number | null
          rushing_yards_after_contact: number | null
          rushing_yards_after_contact_avg: number | null
          rushing_yards_before_contact: number | null
          rushing_yards_before_contact_avg: number | null
          season: number
          season_type: string
          source_player_id: string
          stat_category: string
          team: string | null
          times_blitzed: number | null
          times_hit: number | null
          times_hurried: number | null
          times_pressured: number | null
          times_pressured_pct: number | null
          times_sacked: number | null
          updated_at: string
          week: number
        }
        ComputedFields: never
        Insert: {
          carries?: number | null
          def_adot?: number | null
          def_air_yards_completed?: number | null
          def_completion_pct?: number | null
          def_completions_allowed?: number | null
          def_ints?: number | null
          def_missed_tackle_pct?: number | null
          def_missed_tackles?: number | null
          def_passer_rating_allowed?: number | null
          def_pressures?: number | null
          def_receiving_td_allowed?: number | null
          def_sacks?: number | null
          def_tackles_combined?: number | null
          def_targets?: number | null
          def_times_blitzed?: number | null
          def_times_hitqb?: number | null
          def_times_hurried?: number | null
          def_yards_after_catch?: number | null
          def_yards_allowed?: number | null
          def_yards_allowed_per_cmp?: number | null
          def_yards_allowed_per_tgt?: number | null
          game_id?: string | null
          game_type?: number | null
          opponent?: string | null
          passing_bad_throw_pct?: number | null
          passing_bad_throws?: number | null
          passing_drop_pct?: number | null
          passing_drops?: number | null
          pfr_game_id?: string | null
          pfr_player_name?: number | null
          player_id?: string | null
          receiving_broken_tackles?: number | null
          receiving_drop?: number | null
          receiving_drop_pct?: number | null
          receiving_int?: number | null
          receiving_rat?: number | null
          rushing_broken_tackles?: number | null
          rushing_yards_after_contact?: number | null
          rushing_yards_after_contact_avg?: number | null
          rushing_yards_before_contact?: number | null
          rushing_yards_before_contact_avg?: number | null
          season: number
          season_type?: string
          source_player_id: string
          stat_category: string
          team?: string | null
          times_blitzed?: number | null
          times_hit?: number | null
          times_hurried?: number | null
          times_pressured?: number | null
          times_pressured_pct?: number | null
          times_sacked?: number | null
          updated_at?: string
          week: number
        }
        Update: {
          carries?: number | null
          def_adot?: number | null
          def_air_yards_completed?: number | null
          def_completion_pct?: number | null
          def_completions_allowed?: number | null
          def_ints?: number | null
          def_missed_tackle_pct?: number | null
          def_missed_tackles?: number | null
          def_passer_rating_allowed?: number | null
          def_pressures?: number | null
          def_receiving_td_allowed?: number | null
          def_sacks?: number | null
          def_tackles_combined?: number | null
          def_targets?: number | null
          def_times_blitzed?: number | null
          def_times_hitqb?: number | null
          def_times_hurried?: number | null
          def_yards_after_catch?: number | null
          def_yards_allowed?: number | null
          def_yards_allowed_per_cmp?: number | null
          def_yards_allowed_per_tgt?: number | null
          game_id?: string | null
          game_type?: number | null
          opponent?: string | null
          passing_bad_throw_pct?: number | null
          passing_bad_throws?: number | null
          passing_drop_pct?: number | null
          passing_drops?: number | null
          pfr_game_id?: string | null
          pfr_player_name?: number | null
          player_id?: string | null
          receiving_broken_tackles?: number | null
          receiving_drop?: number | null
          receiving_drop_pct?: number | null
          receiving_int?: number | null
          receiving_rat?: number | null
          rushing_broken_tackles?: number | null
          rushing_yards_after_contact?: number | null
          rushing_yards_after_contact_avg?: number | null
          rushing_yards_before_contact?: number | null
          rushing_yards_before_contact_avg?: number | null
          season?: number
          season_type?: string
          source_player_id?: string
          stat_category?: string
          team?: string | null
          times_blitzed?: number | null
          times_hit?: number | null
          times_hurried?: number | null
          times_pressured?: number | null
          times_pressured_pct?: number | null
          times_sacked?: number | null
          updated_at?: string
          week?: number
        }
        Relationships: []
      }
      player_recent_snaps: {
        Row: {
          defense_pct: number | null
          defense_snaps: number
          games: number
          offense_pct: number | null
          offense_snaps: number
          player_id: string
          season: number
          source: string
          special_teams_pct: number | null
          special_teams_snaps: number
          team_id: string
          updated_at: string
          window_end_week: number
          window_game_ids: string[]
          window_start_week: number
        }
        ComputedFields: never
        Insert: {
          defense_pct?: number | null
          defense_snaps: number
          games: number
          offense_pct?: number | null
          offense_snaps: number
          player_id: string
          season: number
          source: string
          special_teams_pct?: number | null
          special_teams_snaps: number
          team_id: string
          updated_at?: string
          window_end_week: number
          window_game_ids: string[]
          window_start_week: number
        }
        Update: {
          defense_pct?: number | null
          defense_snaps?: number
          games?: number
          offense_pct?: number | null
          offense_snaps?: number
          player_id?: string
          season?: number
          source?: string
          special_teams_pct?: number | null
          special_teams_snaps?: number
          team_id?: string
          updated_at?: string
          window_end_week?: number
          window_game_ids?: string[]
          window_start_week?: number
        }
        Relationships: [
          {
            foreignKeyName: "player_recent_snaps_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      player_stats: {
        Row: {
          attempts: number | null
          carries: number | null
          completions: number | null
          def_fumbles_forced: number | null
          def_interceptions: number | null
          def_pass_defended: number | null
          def_qb_hits: number | null
          def_sacks: number | null
          def_safeties: number | null
          def_tackle_assists: number | null
          def_tackles_for_loss: number | null
          def_tackles_solo: number | null
          def_tds: number | null
          defense_pct: number | null
          defense_snaps: number | null
          fg_att: number | null
          fg_long: number | null
          fg_made: number | null
          fumble_recovery_opp: number | null
          fumble_recovery_tds: number | null
          games: number | null
          kickoff_return_yards: number | null
          kickoff_returns: number | null
          offense_pct: number | null
          offense_snaps: number | null
          passing_interceptions: number | null
          passing_tds: number | null
          passing_yards: number | null
          pat_att: number | null
          pat_made: number | null
          penalties: number | null
          penalty_yards: number | null
          player_id: string
          punt_return_yards: number | null
          punt_returns: number | null
          receiving_tds: number | null
          receiving_yards: number | null
          receptions: number | null
          rushing_tds: number | null
          rushing_yards: number | null
          season: number
          season_type: string
          special_teams_pct: number | null
          special_teams_snaps: number | null
          special_teams_tds: number | null
          targets: number | null
          team_id: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          attempts?: number | null
          carries?: number | null
          completions?: number | null
          def_fumbles_forced?: number | null
          def_interceptions?: number | null
          def_pass_defended?: number | null
          def_qb_hits?: number | null
          def_sacks?: number | null
          def_safeties?: number | null
          def_tackle_assists?: number | null
          def_tackles_for_loss?: number | null
          def_tackles_solo?: number | null
          def_tds?: number | null
          defense_pct?: number | null
          defense_snaps?: number | null
          fg_att?: number | null
          fg_long?: number | null
          fg_made?: number | null
          fumble_recovery_opp?: number | null
          fumble_recovery_tds?: number | null
          games?: number | null
          kickoff_return_yards?: number | null
          kickoff_returns?: number | null
          offense_pct?: number | null
          offense_snaps?: number | null
          passing_interceptions?: number | null
          passing_tds?: number | null
          passing_yards?: number | null
          pat_att?: number | null
          pat_made?: number | null
          penalties?: number | null
          penalty_yards?: number | null
          player_id: string
          punt_return_yards?: number | null
          punt_returns?: number | null
          receiving_tds?: number | null
          receiving_yards?: number | null
          receptions?: number | null
          rushing_tds?: number | null
          rushing_yards?: number | null
          season: number
          season_type?: string
          special_teams_pct?: number | null
          special_teams_snaps?: number | null
          special_teams_tds?: number | null
          targets?: number | null
          team_id?: string | null
          updated_at?: string
        }
        Update: {
          attempts?: number | null
          carries?: number | null
          completions?: number | null
          def_fumbles_forced?: number | null
          def_interceptions?: number | null
          def_pass_defended?: number | null
          def_qb_hits?: number | null
          def_sacks?: number | null
          def_safeties?: number | null
          def_tackle_assists?: number | null
          def_tackles_for_loss?: number | null
          def_tackles_solo?: number | null
          def_tds?: number | null
          defense_pct?: number | null
          defense_snaps?: number | null
          fg_att?: number | null
          fg_long?: number | null
          fg_made?: number | null
          fumble_recovery_opp?: number | null
          fumble_recovery_tds?: number | null
          games?: number | null
          kickoff_return_yards?: number | null
          kickoff_returns?: number | null
          offense_pct?: number | null
          offense_snaps?: number | null
          passing_interceptions?: number | null
          passing_tds?: number | null
          passing_yards?: number | null
          pat_att?: number | null
          pat_made?: number | null
          penalties?: number | null
          penalty_yards?: number | null
          player_id?: string
          punt_return_yards?: number | null
          punt_returns?: number | null
          receiving_tds?: number | null
          receiving_yards?: number | null
          receptions?: number | null
          rushing_tds?: number | null
          rushing_yards?: number | null
          season?: number
          season_type?: string
          special_teams_pct?: number | null
          special_teams_snaps?: number | null
          special_teams_tds?: number | null
          targets?: number | null
          team_id?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "player_stats_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      players: {
        Row: {
          age: number | null
          bio: string | null
          college: string | null
          experience: number | null
          height: string | null
          id: string
          injury_designation: string | null
          name: string
          number: number | null
          photo_url: string | null
          position: string
          status: string | null
          team_id: string
          updated_at: string
          weight: number | null
        }
        ComputedFields: never
        Insert: {
          age?: number | null
          bio?: string | null
          college?: string | null
          experience?: number | null
          height?: string | null
          id: string
          injury_designation?: string | null
          name: string
          number?: number | null
          photo_url?: string | null
          position: string
          status?: string | null
          team_id: string
          updated_at?: string
          weight?: number | null
        }
        Update: {
          age?: number | null
          bio?: string | null
          college?: string | null
          experience?: number | null
          height?: string | null
          id?: string
          injury_designation?: string | null
          name?: string
          number?: number | null
          photo_url?: string | null
          position?: string
          status?: string | null
          team_id?: string
          updated_at?: string
          weight?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "players_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      push_devices: {
        Row: {
          apns_environment: string
          apns_token: string
          bundle_id: string
          created_at: string
          id: string
          notify_after: string
          team_id: string
          tier: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          apns_environment: string
          apns_token: string
          bundle_id: string
          created_at?: string
          id?: string
          notify_after?: string
          team_id: string
          tier: string
          updated_at?: string
        }
        Update: {
          apns_environment?: string
          apns_token?: string
          bundle_id?: string
          created_at?: string
          id?: string
          notify_after?: string
          team_id?: string
          tier?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "push_devices_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      roster_history: {
        Row: {
          college: string | null
          depth_rank: number
          espn_id: string | null
          gsis_id: string
          headshot_url: string | null
          height: string | null
          name: string
          number: number | null
          player_order: number
          position: string
          roles: Json | null
          season: number
          team_id: string
          updated_at: string
          weight: number | null
        }
        ComputedFields: never
        Insert: {
          college?: string | null
          depth_rank: number
          espn_id?: string | null
          gsis_id: string
          headshot_url?: string | null
          height?: string | null
          name: string
          number?: number | null
          player_order: number
          position: string
          roles?: Json | null
          season: number
          team_id: string
          updated_at?: string
          weight?: number | null
        }
        Update: {
          college?: string | null
          depth_rank?: number
          espn_id?: string | null
          gsis_id?: string
          headshot_url?: string | null
          height?: string | null
          name?: string
          number?: number | null
          player_order?: number
          position?: string
          roles?: Json | null
          season?: number
          team_id?: string
          updated_at?: string
          weight?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "roster_history_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      schedules: {
        Row: {
          season: number
          team_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          season: number
          team_id: string
          updated_at?: string
        }
        Update: {
          season?: number
          team_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "schedules_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      shared_boards: {
        Row: {
          created_at: string
          owner_name: string
          slug: string
          team_id: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          owner_name: string
          slug: string
          team_id: string
          user_id: string
        }
        Update: {
          created_at?: string
          owner_name?: string
          slug?: string
          team_id?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "shared_boards_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      special_teams_slots: {
        Row: {
          id: string
          label: string
          player_id: string | null
          team_id: string
          updated_at: string
          x: number | null
          y: number | null
        }
        ComputedFields: never
        Insert: {
          id: string
          label: string
          player_id?: string | null
          team_id: string
          updated_at?: string
          x?: number | null
          y?: number | null
        }
        Update: {
          id?: string
          label?: string
          player_id?: string | null
          team_id?: string
          updated_at?: string
          x?: number | null
          y?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "special_teams_slots_player_id_fkey"
            columns: ["player_id"]
            isOneToOne: false
            referencedRelation: "players"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "special_teams_slots_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      team_coach_seasons: {
        Row: {
          coach_experience: number
          coach_name: string
          season: number
          source: string
          team_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          coach_experience: number
          coach_name: string
          season: number
          source?: string
          team_id: string
          updated_at?: string
        }
        Update: {
          coach_experience?: number
          coach_name?: string
          season?: number
          source?: string
          team_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_coach_seasons_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      team_event_deliveries: {
        Row: {
          claimed_at: string
          device_id: string
          event_id: string
        }
        ComputedFields: never
        Insert: {
          claimed_at?: string
          device_id: string
          event_id: string
        }
        Update: {
          claimed_at?: string
          device_id?: string
          event_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_event_deliveries_device_id_fkey"
            columns: ["device_id"]
            isOneToOne: false
            referencedRelation: "push_devices"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "team_event_deliveries_event_id_fkey"
            columns: ["event_id"]
            isOneToOne: false
            referencedRelation: "team_events"
            referencedColumns: ["id"]
          },
        ]
      }
      team_event_snapshot_state: {
        Row: {
          observed_at: string
          revision: number
          state: NonNullable<Json>
          team_id: string
        }
        ComputedFields: never
        Insert: {
          observed_at: string
          revision?: number
          state: NonNullable<Json>
          team_id: string
        }
        Update: {
          observed_at?: string
          revision?: number
          state?: NonNullable<Json>
          team_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_event_snapshot_state_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: true
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      team_events: {
        Row: {
          created_at: string
          dedupe_key: string
          detail: string | null
          event_type: string
          headline: string
          id: string
          notification_body: string | null
          notification_title: string | null
          occurred_at: string
          payload: NonNullable<Json>
          player_id: string | null
          source: string
          team_id: string
          tier: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          dedupe_key: string
          detail?: string | null
          event_type: string
          headline: string
          id?: string
          notification_body?: string | null
          notification_title?: string | null
          occurred_at: string
          payload?: NonNullable<Json>
          player_id?: string | null
          source: string
          team_id: string
          tier: string
        }
        Update: {
          created_at?: string
          dedupe_key?: string
          detail?: string | null
          event_type?: string
          headline?: string
          id?: string
          notification_body?: string | null
          notification_title?: string | null
          occurred_at?: string
          payload?: NonNullable<Json>
          player_id?: string | null
          source?: string
          team_id?: string
          tier?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_events_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      team_formations: {
        Row: {
          alignment: string
          defense_personnel_variants: Json | null
          ngs_formation: string | null
          pct: number
          personnel: string
          rank: number
          season: number
          team_id: string
          unit: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          alignment: string
          defense_personnel_variants?: Json | null
          ngs_formation?: string | null
          pct: number
          personnel: string
          rank: number
          season: number
          team_id: string
          unit: string
          updated_at?: string
        }
        Update: {
          alignment?: string
          defense_personnel_variants?: Json | null
          ngs_formation?: string | null
          pct?: number
          personnel?: string
          rank?: number
          season?: number
          team_id?: string
          unit?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_formations_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      team_line_stats: {
        Row: {
          adjusted_line_yards: number | null
          avg_pass_rushers: number | null
          avg_time_to_throw: number | null
          dropbacks: number | null
          line_yards: number | null
          open_field_yards: number | null
          open_field_yards_per_rush: number | null
          power_success_rate: number | null
          pressure_rate: number | null
          pressures_allowed: number | null
          rushes: number | null
          sack_rate: number | null
          sacks_allowed: number | null
          season: number
          second_level_yards: number | null
          second_level_yards_per_rush: number | null
          stuffed_rate: number | null
          team_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          adjusted_line_yards?: number | null
          avg_pass_rushers?: number | null
          avg_time_to_throw?: number | null
          dropbacks?: number | null
          line_yards?: number | null
          open_field_yards?: number | null
          open_field_yards_per_rush?: number | null
          power_success_rate?: number | null
          pressure_rate?: number | null
          pressures_allowed?: number | null
          rushes?: number | null
          sack_rate?: number | null
          sacks_allowed?: number | null
          season: number
          second_level_yards?: number | null
          second_level_yards_per_rush?: number | null
          stuffed_rate?: number | null
          team_id: string
          updated_at?: string
        }
        Update: {
          adjusted_line_yards?: number | null
          avg_pass_rushers?: number | null
          avg_time_to_throw?: number | null
          dropbacks?: number | null
          line_yards?: number | null
          open_field_yards?: number | null
          open_field_yards_per_rush?: number | null
          power_success_rate?: number | null
          pressure_rate?: number | null
          pressures_allowed?: number | null
          rushes?: number | null
          sack_rate?: number | null
          sacks_allowed?: number | null
          season?: number
          second_level_yards?: number | null
          second_level_yards_per_rush?: number | null
          stuffed_rate?: number | null
          team_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_line_stats_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      team_season_stats: {
        Row: {
          attempts: number | null
          carries: number | null
          completions: number | null
          def_fumbles: number | null
          def_fumbles_forced: number | null
          def_interception_yards: number | null
          def_interceptions: number | null
          def_pass_defended: number | null
          def_qb_hits: number | null
          def_sack_yards: number | null
          def_sacks: number | null
          def_safeties: number | null
          def_tackle_assists: number | null
          def_tackles_for_loss: number | null
          def_tackles_for_loss_yards: number | null
          def_tackles_solo: number | null
          def_tackles_with_assist: number | null
          def_tds: number | null
          fg_att: number | null
          fg_blocked: number | null
          fg_blocked_distance: number[] | null
          fg_blocked_list: number[] | null
          fg_long: number | null
          fg_made: number | null
          fg_made_0_19: number | null
          fg_made_20_29: number | null
          fg_made_30_39: number | null
          fg_made_40_49: number | null
          fg_made_50_: number | null
          fg_made_distance: number[] | null
          fg_made_list: number[] | null
          fg_missed: number | null
          fg_missed_0_19: number | null
          fg_missed_20_29: number | null
          fg_missed_30_39: number | null
          fg_missed_40_49: number | null
          fg_missed_50_: number | null
          fg_missed_distance: number[] | null
          fg_missed_list: number[] | null
          fg_pct: number | null
          fumble_recovery_opp: number | null
          fumble_recovery_own: number | null
          fumble_recovery_tds: number | null
          fumble_recovery_yards_opp: number | null
          fumble_recovery_yards_own: number | null
          fumbles_forced_by_opp: number | null
          fumbles_lost_total: number | null
          fumbles_not_forced: number | null
          fumbles_out_of_bounds: number | null
          fumbles_total: number | null
          games: number | null
          gwfg_att: number | null
          gwfg_blocked: number | null
          gwfg_distance_list: number[] | null
          gwfg_made: number | null
          gwfg_missed: number | null
          kickoff_return_yards: number | null
          kickoff_returns: number | null
          misc_yards: number | null
          passing_10: number | null
          passing_16: number | null
          passing_20: number | null
          passing_2pt_conversions: number | null
          passing_40: number | null
          passing_air_yards: number | null
          passing_cpoe: number | null
          passing_epa: number | null
          passing_first_downs: number | null
          passing_interceptions: number | null
          passing_tds: number | null
          passing_yards: number | null
          passing_yards_after_catch: number | null
          pat_att: number | null
          pat_blocked: number | null
          pat_made: number | null
          pat_missed: number | null
          pat_pct: number | null
          penalties: number | null
          penalty_yards: number | null
          pt_att: number | null
          pt_blocked: number | null
          pt_downed: number | null
          pt_fair_caught: number | null
          pt_inside_20: number | null
          pt_long: number | null
          pt_net_yards: number | null
          pt_out_of_bounds: number | null
          pt_return_tds: number | null
          pt_return_yards: number | null
          pt_returned: number | null
          pt_touchback: number | null
          pt_yards: number | null
          punt_return_yards: number | null
          punt_returns: number | null
          receiving_10: number | null
          receiving_16: number | null
          receiving_20: number | null
          receiving_2pt_conversions: number | null
          receiving_40: number | null
          receiving_air_yards: number | null
          receiving_epa: number | null
          receiving_first_downs: number | null
          receiving_fumbles: number | null
          receiving_fumbles_lost: number | null
          receiving_tds: number | null
          receiving_yards: number | null
          receiving_yards_after_catch: number | null
          receptions: number | null
          rushing_10: number | null
          rushing_12: number | null
          rushing_20: number | null
          rushing_2pt_conversions: number | null
          rushing_40: number | null
          rushing_epa: number | null
          rushing_first_downs: number | null
          rushing_fumbles: number | null
          rushing_fumbles_lost: number | null
          rushing_tds: number | null
          rushing_yards: number | null
          sack_fumbles: number | null
          sack_fumbles_lost: number | null
          sack_yards_lost: number | null
          sacks_suffered: number | null
          season: number
          season_type: string
          special_teams_tds: number | null
          targets: number | null
          team_id: string
          timeouts: number | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          attempts?: number | null
          carries?: number | null
          completions?: number | null
          def_fumbles?: number | null
          def_fumbles_forced?: number | null
          def_interception_yards?: number | null
          def_interceptions?: number | null
          def_pass_defended?: number | null
          def_qb_hits?: number | null
          def_sack_yards?: number | null
          def_sacks?: number | null
          def_safeties?: number | null
          def_tackle_assists?: number | null
          def_tackles_for_loss?: number | null
          def_tackles_for_loss_yards?: number | null
          def_tackles_solo?: number | null
          def_tackles_with_assist?: number | null
          def_tds?: number | null
          fg_att?: number | null
          fg_blocked?: number | null
          fg_blocked_distance?: number[] | null
          fg_blocked_list?: number[] | null
          fg_long?: number | null
          fg_made?: number | null
          fg_made_0_19?: number | null
          fg_made_20_29?: number | null
          fg_made_30_39?: number | null
          fg_made_40_49?: number | null
          fg_made_50_?: number | null
          fg_made_distance?: number[] | null
          fg_made_list?: number[] | null
          fg_missed?: number | null
          fg_missed_0_19?: number | null
          fg_missed_20_29?: number | null
          fg_missed_30_39?: number | null
          fg_missed_40_49?: number | null
          fg_missed_50_?: number | null
          fg_missed_distance?: number[] | null
          fg_missed_list?: number[] | null
          fg_pct?: number | null
          fumble_recovery_opp?: number | null
          fumble_recovery_own?: number | null
          fumble_recovery_tds?: number | null
          fumble_recovery_yards_opp?: number | null
          fumble_recovery_yards_own?: number | null
          fumbles_forced_by_opp?: number | null
          fumbles_lost_total?: number | null
          fumbles_not_forced?: number | null
          fumbles_out_of_bounds?: number | null
          fumbles_total?: number | null
          games?: number | null
          gwfg_att?: number | null
          gwfg_blocked?: number | null
          gwfg_distance_list?: number[] | null
          gwfg_made?: number | null
          gwfg_missed?: number | null
          kickoff_return_yards?: number | null
          kickoff_returns?: number | null
          misc_yards?: number | null
          passing_10?: number | null
          passing_16?: number | null
          passing_20?: number | null
          passing_2pt_conversions?: number | null
          passing_40?: number | null
          passing_air_yards?: number | null
          passing_cpoe?: number | null
          passing_epa?: number | null
          passing_first_downs?: number | null
          passing_interceptions?: number | null
          passing_tds?: number | null
          passing_yards?: number | null
          passing_yards_after_catch?: number | null
          pat_att?: number | null
          pat_blocked?: number | null
          pat_made?: number | null
          pat_missed?: number | null
          pat_pct?: number | null
          penalties?: number | null
          penalty_yards?: number | null
          pt_att?: number | null
          pt_blocked?: number | null
          pt_downed?: number | null
          pt_fair_caught?: number | null
          pt_inside_20?: number | null
          pt_long?: number | null
          pt_net_yards?: number | null
          pt_out_of_bounds?: number | null
          pt_return_tds?: number | null
          pt_return_yards?: number | null
          pt_returned?: number | null
          pt_touchback?: number | null
          pt_yards?: number | null
          punt_return_yards?: number | null
          punt_returns?: number | null
          receiving_10?: number | null
          receiving_16?: number | null
          receiving_20?: number | null
          receiving_2pt_conversions?: number | null
          receiving_40?: number | null
          receiving_air_yards?: number | null
          receiving_epa?: number | null
          receiving_first_downs?: number | null
          receiving_fumbles?: number | null
          receiving_fumbles_lost?: number | null
          receiving_tds?: number | null
          receiving_yards?: number | null
          receiving_yards_after_catch?: number | null
          receptions?: number | null
          rushing_10?: number | null
          rushing_12?: number | null
          rushing_20?: number | null
          rushing_2pt_conversions?: number | null
          rushing_40?: number | null
          rushing_epa?: number | null
          rushing_first_downs?: number | null
          rushing_fumbles?: number | null
          rushing_fumbles_lost?: number | null
          rushing_tds?: number | null
          rushing_yards?: number | null
          sack_fumbles?: number | null
          sack_fumbles_lost?: number | null
          sack_yards_lost?: number | null
          sacks_suffered?: number | null
          season: number
          season_type?: string
          special_teams_tds?: number | null
          targets?: number | null
          team_id: string
          timeouts?: number | null
          updated_at?: string
        }
        Update: {
          attempts?: number | null
          carries?: number | null
          completions?: number | null
          def_fumbles?: number | null
          def_fumbles_forced?: number | null
          def_interception_yards?: number | null
          def_interceptions?: number | null
          def_pass_defended?: number | null
          def_qb_hits?: number | null
          def_sack_yards?: number | null
          def_sacks?: number | null
          def_safeties?: number | null
          def_tackle_assists?: number | null
          def_tackles_for_loss?: number | null
          def_tackles_for_loss_yards?: number | null
          def_tackles_solo?: number | null
          def_tackles_with_assist?: number | null
          def_tds?: number | null
          fg_att?: number | null
          fg_blocked?: number | null
          fg_blocked_distance?: number[] | null
          fg_blocked_list?: number[] | null
          fg_long?: number | null
          fg_made?: number | null
          fg_made_0_19?: number | null
          fg_made_20_29?: number | null
          fg_made_30_39?: number | null
          fg_made_40_49?: number | null
          fg_made_50_?: number | null
          fg_made_distance?: number[] | null
          fg_made_list?: number[] | null
          fg_missed?: number | null
          fg_missed_0_19?: number | null
          fg_missed_20_29?: number | null
          fg_missed_30_39?: number | null
          fg_missed_40_49?: number | null
          fg_missed_50_?: number | null
          fg_missed_distance?: number[] | null
          fg_missed_list?: number[] | null
          fg_pct?: number | null
          fumble_recovery_opp?: number | null
          fumble_recovery_own?: number | null
          fumble_recovery_tds?: number | null
          fumble_recovery_yards_opp?: number | null
          fumble_recovery_yards_own?: number | null
          fumbles_forced_by_opp?: number | null
          fumbles_lost_total?: number | null
          fumbles_not_forced?: number | null
          fumbles_out_of_bounds?: number | null
          fumbles_total?: number | null
          games?: number | null
          gwfg_att?: number | null
          gwfg_blocked?: number | null
          gwfg_distance_list?: number[] | null
          gwfg_made?: number | null
          gwfg_missed?: number | null
          kickoff_return_yards?: number | null
          kickoff_returns?: number | null
          misc_yards?: number | null
          passing_10?: number | null
          passing_16?: number | null
          passing_20?: number | null
          passing_2pt_conversions?: number | null
          passing_40?: number | null
          passing_air_yards?: number | null
          passing_cpoe?: number | null
          passing_epa?: number | null
          passing_first_downs?: number | null
          passing_interceptions?: number | null
          passing_tds?: number | null
          passing_yards?: number | null
          passing_yards_after_catch?: number | null
          pat_att?: number | null
          pat_blocked?: number | null
          pat_made?: number | null
          pat_missed?: number | null
          pat_pct?: number | null
          penalties?: number | null
          penalty_yards?: number | null
          pt_att?: number | null
          pt_blocked?: number | null
          pt_downed?: number | null
          pt_fair_caught?: number | null
          pt_inside_20?: number | null
          pt_long?: number | null
          pt_net_yards?: number | null
          pt_out_of_bounds?: number | null
          pt_return_tds?: number | null
          pt_return_yards?: number | null
          pt_returned?: number | null
          pt_touchback?: number | null
          pt_yards?: number | null
          punt_return_yards?: number | null
          punt_returns?: number | null
          receiving_10?: number | null
          receiving_16?: number | null
          receiving_20?: number | null
          receiving_2pt_conversions?: number | null
          receiving_40?: number | null
          receiving_air_yards?: number | null
          receiving_epa?: number | null
          receiving_first_downs?: number | null
          receiving_fumbles?: number | null
          receiving_fumbles_lost?: number | null
          receiving_tds?: number | null
          receiving_yards?: number | null
          receiving_yards_after_catch?: number | null
          receptions?: number | null
          rushing_10?: number | null
          rushing_12?: number | null
          rushing_20?: number | null
          rushing_2pt_conversions?: number | null
          rushing_40?: number | null
          rushing_epa?: number | null
          rushing_first_downs?: number | null
          rushing_fumbles?: number | null
          rushing_fumbles_lost?: number | null
          rushing_tds?: number | null
          rushing_yards?: number | null
          sack_fumbles?: number | null
          sack_fumbles_lost?: number | null
          sack_yards_lost?: number | null
          sacks_suffered?: number | null
          season?: number
          season_type?: string
          special_teams_tds?: number | null
          targets?: number | null
          team_id?: string
          timeouts?: number | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_season_stats_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      team_starter_state: {
        Row: {
          candidate_player_id: string | null
          candidate_player_name: string | null
          candidate_seen_at: string | null
          confirmed_player_id: string
          confirmed_player_name: string
          position: string
          team_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          candidate_player_id?: string | null
          candidate_player_name?: string | null
          candidate_seen_at?: string | null
          confirmed_player_id: string
          confirmed_player_name: string
          position: string
          team_id: string
          updated_at?: string
        }
        Update: {
          candidate_player_id?: string | null
          candidate_player_name?: string | null
          candidate_seen_at?: string | null
          confirmed_player_id?: string
          confirmed_player_name?: string
          position?: string
          team_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_starter_state_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      team_stats: {
        Row: {
          conference_losses: number | null
          conference_wins: number | null
          division_losses: number | null
          division_wins: number | null
          home_losses: number | null
          home_wins: number | null
          overall_losses: number | null
          overall_ties: number | null
          overall_wins: number | null
          playoff_seed: number | null
          point_differential: number | null
          points_against: number | null
          points_for: number | null
          road_losses: number | null
          road_wins: number | null
          season: number
          streak: string | null
          team_id: string
          updated_at: string
          win_percent: number | null
        }
        ComputedFields: never
        Insert: {
          conference_losses?: number | null
          conference_wins?: number | null
          division_losses?: number | null
          division_wins?: number | null
          home_losses?: number | null
          home_wins?: number | null
          overall_losses?: number | null
          overall_ties?: number | null
          overall_wins?: number | null
          playoff_seed?: number | null
          point_differential?: number | null
          points_against?: number | null
          points_for?: number | null
          road_losses?: number | null
          road_wins?: number | null
          season: number
          streak?: string | null
          team_id: string
          updated_at?: string
          win_percent?: number | null
        }
        Update: {
          conference_losses?: number | null
          conference_wins?: number | null
          division_losses?: number | null
          division_wins?: number | null
          home_losses?: number | null
          home_wins?: number | null
          overall_losses?: number | null
          overall_ties?: number | null
          overall_wins?: number | null
          playoff_seed?: number | null
          point_differential?: number | null
          points_against?: number | null
          points_for?: number | null
          road_losses?: number | null
          road_wins?: number | null
          season?: number
          streak?: string | null
          team_id?: string
          updated_at?: string
          win_percent?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "team_stats_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      teams: {
        Row: {
          abbrev: string
          city: string
          coach_espn_id: string | null
          coach_experience: number | null
          coach_name: string | null
          conference: string
          division: string
          espn_id: string | null
          id: string
          logo_dark_url: string | null
          logo_url: string | null
          name: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          abbrev: string
          city: string
          coach_espn_id?: string | null
          coach_experience?: number | null
          coach_name?: string | null
          conference: string
          division: string
          espn_id?: string | null
          id: string
          logo_dark_url?: string | null
          logo_url?: string | null
          name: string
          updated_at?: string
        }
        Update: {
          abbrev?: string
          city?: string
          coach_espn_id?: string | null
          coach_experience?: number | null
          coach_name?: string | null
          conference?: string
          division?: string
          espn_id?: string | null
          id?: string
          logo_dark_url?: string | null
          logo_url?: string | null
          name?: string
          updated_at?: string
        }
        Relationships: []
      }
      uniform_release_watches: {
        Row: {
          id: string
          notified_at: string
          source_url: string
          title: string
        }
        ComputedFields: never
        Insert: {
          id?: string
          notified_at?: string
          source_url: string
          title: string
        }
        Update: {
          id?: string
          notified_at?: string
          source_url?: string
          title?: string
        }
        Relationships: []
      }
      uniforms: {
        Row: {
          color_accent: string
          color_primary: string
          color_secondary: string
          id: string
          image_path: string | null
          is_current: boolean
          kind: string
          name: string
          on_accent: string
          team_id: string
          ui_accent: string
          updated_at: string
          year_end: number | null
          year_start: number
        }
        ComputedFields: never
        Insert: {
          color_accent: string
          color_primary: string
          color_secondary: string
          id: string
          image_path?: string | null
          is_current?: boolean
          kind: string
          name: string
          on_accent: string
          team_id: string
          ui_accent: string
          updated_at?: string
          year_end?: number | null
          year_start: number
        }
        Update: {
          color_accent?: string
          color_primary?: string
          color_secondary?: string
          id?: string
          image_path?: string | null
          is_current?: boolean
          kind?: string
          name?: string
          on_accent?: string
          team_id?: string
          ui_accent?: string
          updated_at?: string
          year_end?: number | null
          year_start?: number
        }
        Relationships: [
          {
            foreignKeyName: "uniforms_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
      user_settings: {
        Row: {
          favorite_team_id: string | null
          last_team_id: string | null
          start_on_favorite: boolean
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          favorite_team_id?: string | null
          last_team_id?: string | null
          start_on_favorite?: boolean
          updated_at?: string
          user_id: string
        }
        Update: {
          favorite_team_id?: string | null
          last_team_id?: string | null
          start_on_favorite?: boolean
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "user_settings_favorite_team_id_fkey"
            columns: ["favorite_team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "user_settings_last_team_id_fkey"
            columns: ["last_team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      commit_team_event_snapshot: {
        Args: {
          p_events: Json
          p_expected_revision: number
          p_observed_at: string
          p_starter_state: Json
          p_state: Json
          p_team_id: string
        }
        Returns: boolean
      }
      register_push_device: {
        Args: {
          p_bundle_id: string
          p_environment: string
          p_team_id: string
          p_tier: string
          p_token: string
        }
        Returns: undefined
      }
      show_limit: { Args: Record<PropertyKey, never>; Returns: number }
      show_trgm: { Args: { "": string }; Returns: string[] }
      upsert_depth_override_group: {
        Args: { p_player_ids: string[]; p_position: string; p_team_id: string }
        Returns: {
          player_ids: string[]
          position: string
          team_id: string
          updated_at: string
          user_id: string
        }
        SetofOptions: {
          from: "*"
          to: "depth_overrides"
          isOneToOne: true
          isSetofReturn: false
        }
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    keyof DefaultSchema["Tables"] | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    keyof DefaultSchema["Tables"] | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    keyof DefaultSchema["Enums"] | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  graphql_public: {
    Enums: {},
  },
  public: {
    Enums: {},
  },
} as const
