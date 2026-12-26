import { type TeamCatalog } from '../core/catalog';

export const STEELERS_CATALOG: TeamCatalog = {
  teamId: 'steelers',
  designs: [
    {
      id: 'steelers-home-1997',
      slug: 'home',
      sleeveNike: 'white',
      name: 'Home',
      kind: 'home',
      jersey: 'black',
      colors: { primary: '#101820', secondary: '#FFB612', accent: '#FFFFFF' },
      legacyAccent: { uiAccent: '#FFB612', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 1997,
          startSource: 'https://www.steelers.com/news/asked-and-answered-march-19-x8711',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'black',
          pants: 'gold',
          pantsNike: 'black',
          socks: 'black',
        },
      ],
    },
    {
      id: 'steelers-away-1997',
      slug: 'away',
      sleeveNike: 'black',
      name: 'Away',
      kind: 'away',
      jersey: 'white',
      colors: { primary: '#FFFFFF', secondary: '#FFB612', accent: '#101820' },
      legacyAccent: { uiAccent: '#FFB612', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 1997,
          startSource: 'https://www.steelers.com/news/asked-and-answered-march-19-x8711',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'black',
          pants: 'gold',
          pantsNike: 'black',
          socks: 'black',
        },
      ],
    },
    {
      id: 'steelers-color-rush-2016',
      slug: 'color-rush',
      name: 'Color Rush',
      kind: 'color-rush',
      jersey: 'color-rush',
      sleeveNike: 'gold',
      colors: { primary: '#101820', secondary: '#FFB612', accent: '#FFB612' },
      legacyAccent: { uiAccent: '#FFB612', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2016,
          startSource: 'https://www.steelers.com/news/color-rush-uniforms-revealed-17478806',
          verifiedOn: '2026-12-14',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'black',
          pants: 'black',
          pantsNike: 'gold',
          socks: 'black',
          cleats: 'black',
        },
      ],
      referencePacket: {
        classification: 'signature',
        sources: [
          {
            url: 'https://www.gridiron-uniforms.com/GUD/images/singles/2025_PIT_G.png',
            role: 'construction',
            covers: ['helmet', 'jersey', 'pants', 'socks'],
          },
          {
            url: 'https://shop.steelers.com/pittsburgh-steelers-mens-nike-vapor-fuse-elite-custom-color-rush-jersey',
            role: 'detail',
            covers: ['tonal collar ribs', 'sleeve binding'],
          },
          {
            url: 'https://www.steelers.com/photos/game-photos-week-15-vs-dolphins',
            role: 'game',
            covers: [
              'helmet numerals',
              'chest patch',
              'block numerals',
              'sleeve bands',
              'leg stripe',
              'cleats',
            ],
          },
        ],
        observed: [
          'Gold block numerals and three gold sleeve bands on black.',
          'Black pants with a single gold stripe.',
        ],
        approximations: [
          'Tonal collar ribs and sleeve seams use a simplified shadow color.',
          'Shared block numeral and shoulder projection. Black cleats represent variable player footwear.',
        ],
      },
    },
    {
      id: 'steelers-bumblebee-1933',
      slug: 'bumblebee',
      name: 'Bumblebee',
      kind: 'throwback',
      jersey: 'bumblebee',
      colors: { primary: '#FFB612', secondary: '#101820', accent: '#FFFFFF' },
      legacyAccent: { uiAccent: '#FFB612', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 1934,
          to: 1934,
          startSource: 'https://www.steelers.com/news/when-it-all-began-for-the-steelers-17316209',
          source:
            'https://www.steelers.com/news/labriola-on-bumblebees-switching-positions-17834360',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        { key: 'standard', label: 'Standard', helmet: 'gold', pants: 'khaki', socks: 'gold' },
      ],
    },
  ],
};
