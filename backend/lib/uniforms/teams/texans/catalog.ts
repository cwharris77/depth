import type { TeamCatalog } from '../core/catalog';

export const TEXANS_CATALOG: TeamCatalog = {
  teamId: 'texans',
  designs: [
    {
      id: 'texans-home-2024',
      slug: 'home',
      sleeveNike: 'white',
      name: 'Home',
      kind: 'home',
      jersey: 'navy',
      colors: { primary: '#03202F', secondary: '#A71930', accent: '#A71930' },
      legacyAccent: { uiAccent: '#5B9BFF', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2024,
          startSource:
            'https://www.houstontexans.com/news/houston-texans-reveal-four-new-fan-inspired-uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'White pants',
          helmet: 'navy-bull',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'navy',
        },
        {
          key: 'navy-pants',
          label: 'Navy pants',
          helmet: 'navy-bull',
          pants: 'navy',
          pantsNike: 'white',
          socks: 'navy',
        },
      ],
    },
    {
      id: 'texans-away-2024',
      slug: 'away',
      sleeveNike: 'navy',
      name: 'Away',
      kind: 'away',
      jersey: 'white',
      colors: { primary: '#FFFFFF', secondary: '#03202F', accent: '#A71930' },
      legacyAccent: { uiAccent: '#5B9BFF', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2024,
          startSource:
            'https://www.houstontexans.com/news/houston-texans-reveal-four-new-fan-inspired-uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Navy pants',
          helmet: 'navy-bull',
          pants: 'navy',
          pantsNike: 'white',
          socks: 'navy',
        },
        {
          key: 'white-pants',
          label: 'White pants',
          helmet: 'navy-bull',
          pants: 'white',
          pantsNike: 'navy',
          socks: 'white',
        },
      ],
    },
    {
      id: 'texans-battle-red-2024',
      slug: 'battle-red',
      sleeveNike: 'white',
      name: 'Battle Red',
      kind: 'alternate',
      jersey: 'red',
      colors: { primary: '#A71930', secondary: '#03202F', accent: '#FFFFFF' },
      legacyAccent: { uiAccent: '#5B9BFF', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2024,
          startSource:
            'https://www.houstontexans.com/news/houston-texans-reveal-four-new-fan-inspired-uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'red-horn',
          pants: 'red',
          pantsNike: 'white',
          socks: 'red',
        },
      ],
    },
    {
      id: 'texans-h-town-2024',
      slug: 'h-town',
      sleeveNike: 'red',
      name: 'H-Town Blue',
      kind: 'alternate',
      jersey: 'h-town',
      colors: { primary: '#03202F', secondary: '#0072CE', accent: '#A71930' },
      legacyAccent: { uiAccent: '#5B9BFF', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2024,
          startSource:
            'https://www.houstontexans.com/news/houston-texans-reveal-four-new-fan-inspired-uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'navy-h',
          pants: 'h-town',
          pantsNike: 'red',
          socks: 'navy',
        },
      ],
    },
    {
      id: 'texans-rivalries-2026',
      referencePacket: {
        classification: 'signature',
        sources: [
          {
            url: 'https://www.houstontexans.com/news/houston-texans-launch-rivalries-uniform',
            role: 'equipment and design identity',
            covers: ['helmet', 'paint', 'design identity', 'numerals', 'collar', 'pants'],
          },
          {
            url: 'https://www.houstontexans.com/photos/houston-texans-houston-us-rivalries-uniform-detail-photos',
            role: 'construction and front details',
            covers: ['collar', 'numerals', 'sleeves', 'chest logo', 'pants', 'helmet'],
          },
        ],
        observed: [
          'White jersey with a red stripe between rows of blue tiles down each side of the V and Houston inside the neck, red with a blue US.',
          'Blue stencil-block numerals on the chest and shoulders; the white bull edged in blue and red over the heart; no chest wordmark.',
          'A red sleeve band between rows of blue tiles just above the hem, with a blue swoosh above it.',
          'White helmet with a red crown stripe between blue tiles, the white blackletter H and a chrome blue cage; white pants with the tiled red stripe; white socks.',
        ],
        approximations: [
          'Body and red use the published team colors; H-Town Blue has no published value and uses the existing palette approximation. Chrome and candy finishes are flat.',
          'The numeral glyph is inferred from the 2, 5 and 6 shown; its tonal tile seams and perforations are not represented.',
          'Collar and pant tiles are drawn as solid blue rows; the bull star and outer red edge, the pant H, helmet bumper lettering and the inside-neck stencil font are not represented.',
        ],
      },
      slug: 'rivalries-2026',
      sleeveNike: 'hTownBlue',
      name: 'Rivalries',
      kind: 'alternate',
      jersey: 'rivalries',
      colors: { primary: '#FFFFFF', secondary: '#0072CE', accent: '#A71930' },
      legacyAccent: { uiAccent: '#5B9BFF', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2026,
          startSource: 'https://www.houstontexans.com/news/houston-texans-launch-rivalries-uniform',
          verifiedOn: '2026-12-06',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'White helmet / white pants',
          helmet: 'rivalries',
          pants: 'rivalries',
          pantsNike: 'hTownBlue',
          socks: 'white',
        },
      ],
    },
  ],
};
