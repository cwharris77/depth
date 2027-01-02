import { type TeamCatalog } from '../core/catalog';

export const BRONCOS_CATALOG: TeamCatalog = {
  teamId: 'broncos',
  designs: [
    {
      id: 'broncos-home-2024',
      slug: 'home',
      sleeveNike: 'navy',
      name: 'Home',
      kind: 'home',
      jersey: 'orange',
      colors: { primary: '#FB4F14', secondary: '#002244', accent: '#002244' },
      legacyAccent: { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2024,
          startSource: 'https://www.denverbroncos.com/uniforms/history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'navy-horse',
          pants: 'orange',
          pantsNike: 'navy',
          socks: 'white',
        },
        {
          key: 'navy-socks',
          label: 'Navy socks',
          helmet: 'navy-horse',
          pants: 'orange',
          pantsNike: 'navy',
          socks: 'navy',
        },
      ],
    },
    {
      id: 'broncos-away-2024',
      slug: 'away',
      sleeveNike: 'navy',
      name: 'Away',
      kind: 'away',
      jersey: 'white',
      colors: { primary: '#FFFFFF', secondary: '#FB4F14', accent: '#002244' },
      legacyAccent: { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2024,
          startSource: 'https://www.denverbroncos.com/uniforms/history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'navy-horse',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'white',
        },
        {
          key: 'navy-socks',
          label: 'Navy socks',
          helmet: 'navy-horse',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'navy',
        },
        {
          key: 'navy-pants',
          label: 'Navy pants',
          helmet: 'navy-horse',
          pants: 'navy',
          pantsNike: 'white',
          socks: 'navy',
        },
        {
          key: 'navy-pants-white-socks',
          label: 'Navy pants, white socks',
          helmet: 'navy-horse',
          pants: 'navy',
          pantsNike: 'white',
          socks: 'white',
        },
        {
          key: 'orange-pants',
          label: 'Orange pants',
          helmet: 'navy-horse',
          pants: 'orange',
          pantsNike: 'navy',
          socks: 'white',
        },
      ],
    },
    // Orange base, navy trim: the home jersey over white pants.
    {
      id: 'broncos-orange-alt-2024',
      slug: 'orange-alt',
      sleeveNike: 'navy',
      name: 'Orange Alternate',
      kind: 'alternate',
      jersey: 'orange',
      colors: { primary: '#FB4F14', secondary: '#002244', accent: '#FFFFFF' },
      legacyAccent: { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2024,
          startSource: 'https://www.denverbroncos.com/uniforms/history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'navy-horse',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'navy',
        },
        {
          key: 'orange-socks',
          label: 'Orange socks',
          helmet: 'navy-horse',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'orange',
        },
        {
          key: 'white-socks',
          label: 'White socks',
          helmet: 'navy-horse',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'white',
        },
      ],
    },
    // The 1968–1996 royal-blue era. The royal #001489 is too dark for the UI, so uiAccent is the
    // era's orange.
    {
      id: 'broncos-orange-crush-1968',
      slug: 'orange-crush',
      name: 'Orange Crush',
      kind: 'throwback',
      jersey: 'crush',
      colors: { primary: '#FA4616', secondary: '#001489', accent: '#FFFFFF' },
      legacyAccent: { uiAccent: '#FA4616', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 1968,
          to: 1996,
          startSource:
            'https://static.www.nfl.com/image/upload/league/apps/league-site/media-guides/2025/DEN.pdf',
          source: 'https://www.denverbroncos.com/uniforms/history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'royal-d',
          pants: 'white',
          pantsNike: 'royal',
          socks: 'crush',
        },
      ],
    },
  ],
};
