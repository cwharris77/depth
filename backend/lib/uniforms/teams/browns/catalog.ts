import type { TeamCatalog } from '../core/catalog';

const legacyAccent = { uiAccent: '#FF6A33', onAccent: '#0a0e1a' };

export const BROWNS_CATALOG: TeamCatalog = {
  teamId: 'browns',
  designs: [
    {
      id: 'browns-home-2020',
      slug: 'home',
      sleeveNike: 'orange',
      name: 'Home',
      kind: 'home',
      jersey: 'brown',
      colors: { primary: '#311D00', secondary: '#FF3C00', accent: '#FF3C00' },
      legacyAccent,
      periods: [
        {
          from: 2020,
          startSource:
            'https://www.clevelandbrowns.com/news/browns-pay-homage-to-past-look-ahead-to-future-with-new-uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'White pants',
          helmet: 'orange',
          pants: 'white',
          pantsNike: 'orange',
          socks: 'brown',
        },
        {
          key: 'orange-pants',
          label: 'Orange pants',
          helmet: 'orange',
          pants: 'orange',
          pantsNike: 'white',
          socks: 'brown',
        },
        {
          key: 'brown-pants',
          label: 'Brown pants',
          helmet: 'orange',
          pants: 'brown',
          pantsNike: 'orange',
          socks: 'brown',
        },
      ],
    },
    {
      id: 'browns-away-2020',
      slug: 'away',
      sleeveNike: 'orange',
      name: 'Away',
      kind: 'away',
      jersey: 'white',
      colors: { primary: '#FFFFFF', secondary: '#311D00', accent: '#FF3C00' },
      legacyAccent,
      periods: [
        {
          from: 2020,
          startSource:
            'https://www.clevelandbrowns.com/news/browns-pay-homage-to-past-look-ahead-to-future-with-new-uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'White pants',
          helmet: 'orange',
          pants: 'white',
          pantsNike: 'orange',
          socks: 'white',
        },
        {
          key: 'orange-pants',
          label: 'Orange pants',
          helmet: 'orange',
          pants: 'orange',
          pantsNike: 'white',
          socks: 'white',
        },
        {
          key: 'white-helmet',
          label: 'White helmet',
          helmet: 'white',
          pants: 'orange',
          pantsNike: 'white',
          socks: 'white',
        },
      ],
    },
    {
      id: 'browns-1946-throwback-1946',
      slug: '1946-throwback',
      sleeveNike: 'orange',
      name: '1946 Throwback',
      kind: 'throwback',
      jersey: 'throwback',
      colors: { primary: '#FFFFFF', secondary: '#FF3C00', accent: '#311D00' },
      legacyAccent,
      periods: [
        {
          from: 2021,
          startSource: 'https://www.clevelandbrowns.com/news/75uniform-launch',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'white',
          pants: 'white',
          pantsNike: 'orange',
          socks: 'white',
        },
        {
          key: 'orange-helmet',
          label: 'Orange helmet (2021)',
          helmet: 'orange-1946',
          pants: 'white',
          pantsNike: 'orange',
          socks: 'white',
        },
      ],
    },
  ],
};
