import type { TeamCatalog } from '../core/catalog';

export const COLTS_CATALOG: TeamCatalog = {
  teamId: 'colts',
  designs: [
    {
      id: 'colts-home-2004',
      slug: 'home',
      sleeveNike: 'white',
      name: 'Home',
      kind: 'home',
      jersey: 'navy',
      colors: { primary: '#002C5F', secondary: '#A2AAAD', accent: '#A2AAAD' },
      legacyAccent: { uiAccent: '#A2AAAD', onAccent: '#0a0e1a' },
      periods: [
        { from: 2020, startSource: 'https://www.colts.com/team/brand/', verifiedOn: '2026-10-12' },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'white-horseshoe',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'navy',
        },
      ],
    },
    {
      id: 'colts-away-2004',
      slug: 'away',
      sleeveNike: 'black',
      name: 'Away',
      kind: 'away',
      jersey: 'white',
      colors: { primary: '#FFFFFF', secondary: '#002C5F', accent: '#A2AAAD' },
      legacyAccent: { uiAccent: '#A2AAAD', onAccent: '#0a0e1a' },
      periods: [
        { from: 2020, startSource: 'https://www.colts.com/team/brand/', verifiedOn: '2026-10-12' },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'white-horseshoe',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'white',
        },
      ],
    },
    {
      id: 'colts-indiana-nights-2023',
      slug: 'indiana-nights',
      sleeveNike: 'white',
      name: 'Indiana Nights',
      kind: 'alternate',
      jersey: 'indiana-nights',
      colors: { primary: '#002C5F', secondary: '#000000', accent: '#FFFFFF' },
      legacyAccent: { uiAccent: '#A2AAAD', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2023,
          startSource: 'https://www.colts.com/team/indiana-nights/',
          verifiedOn: '2026-11-10',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'indiana-nights',
          pants: 'navy',
          pantsNike: 'white',
          socks: 'navy',
        },
      ],
    },
    {
      id: 'colts-rivalries-2026',
      referencePacket: {
        classification: 'signature',
        sources: [
          {
            url: 'https://www.colts.com/news/colts-reveal-anvil-strike-rivalries-uniform-for-september-27-game-vs-houston-texans-alternate-helmet-2026-nfl-season-tickets-sweepstakes',
            role: 'equipment and design identity',
            covers: ['helmet', 'paint', 'design identity', 'collar', 'sleeves', 'pants'],
          },
          {
            url: 'https://www.nike.com/t/jonathan-taylor-indianapolis-colts-rivalries-collection-mens-nike-dri-fit-nfl-stitched-limited-jersey-AHnVdFlQ/37NM0JFN98F-BMU',
            role: 'construction and front details',
            covers: ['collar', 'numerals', 'shoulder stripes', 'sleeves'],
          },
        ],
        observed: [
          'Anthracite jersey; royal numerals outlined in white with a thin black edge.',
          'Two royal shoulder stripes edged in black, with grommets between them, ending on an angled yoke.',
          'Silver horseshoe on each sleeve; FOR THE SHOE inside the neck on a royal band.',
          'Metallic blue helmet with a white horseshoe; anthracite pants with a black-edged royal stripe.',
        ],
        approximations: [
          'Anthracite, royal and silver are flat approximations; metallic and reflective finishes are not represented.',
          'Inside-neck line uses a substitute slab font; the yoke seam itself is not drawn.',
          'Pant-stripe grommets are omitted. Their placement is unclear in the game photos.',
        ],
      },
      slug: 'rivalries-2026',
      sleeveNike: 'white',
      name: 'Rivalries',
      kind: 'alternate',
      jersey: 'rivalries',
      colors: { primary: '#424147', secondary: '#0F3A77', accent: '#FFFFFF' },
      legacyAccent: { uiAccent: '#A2AAAD', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2026,
          startSource:
            'https://www.colts.com/news/colts-reveal-anvil-strike-rivalries-uniform-for-september-27-game-vs-houston-texans-alternate-helmet-2026-nfl-season-tickets-sweepstakes',
          verifiedOn: '2026-12-04',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Royal helmet / anthracite pants',
          helmet: 'rivalries',
          pants: 'anthracite',
          pantsNike: 'white',
          socks: 'black',
        },
      ],
    },
  ],
};
