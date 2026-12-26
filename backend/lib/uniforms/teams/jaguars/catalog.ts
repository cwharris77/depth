import type { TeamCatalog } from '../core/catalog';

export const JAGUARS_CATALOG: TeamCatalog = {
  teamId: 'jaguars',
  designs: [
    {
      id: 'jaguars-home-2018',
      slug: 'home',
      sleeveNike: 'white',
      name: 'Home',
      kind: 'home',
      jersey: 'teal',
      colors: { primary: '#006778', secondary: '#D7A22A', accent: '#D7A22A' },
      legacyAccent: { uiAccent: '#2DD4D4', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2018,
          startSource: 'https://www.jaguars.com/team/history/uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'white-pants',
          label: 'White pants',
          helmet: 'black',
          pants: 'white',
          pantsNike: 'teal',
          socks: 'white',
        },
        {
          key: 'teal-pants',
          label: 'Teal pants',
          helmet: 'black',
          pants: 'teal',
          pantsNike: 'white',
          socks: 'white',
        },
      ],
    },
    {
      id: 'jaguars-away-2018',
      slug: 'away',
      sleeveNike: 'teal',
      name: 'Away',
      kind: 'away',
      jersey: 'white',
      colors: { primary: '#FFFFFF', secondary: '#006778', accent: '#D7A22A' },
      legacyAccent: { uiAccent: '#2DD4D4', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2018,
          startSource: 'https://www.jaguars.com/team/history/uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'white-pants',
          label: 'White pants',
          helmet: 'black',
          pants: 'white',
          pantsNike: 'teal',
          socks: 'white',
        },
        {
          key: 'teal-pants',
          label: 'Teal pants',
          helmet: 'black',
          pants: 'teal',
          pantsNike: 'white',
          socks: 'white',
        },
        {
          key: 'black-pants',
          label: 'Black pants',
          helmet: 'black',
          pants: 'black',
          pantsNike: 'teal',
          socks: 'white',
        },
      ],
    },
    {
      id: 'jaguars-teal-throwback-1998',
      slug: 'teal-throwback',
      sleeveNike: 'white',
      name: 'Prowler Throwback',
      kind: 'throwback',
      jersey: 'throwback',
      colors: { primary: '#006778', secondary: '#D7A22A', accent: '#101820' },
      legacyAccent: { uiAccent: '#2DD4D4', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2024,
          startSource: 'https://www.jaguars.com/team/history/uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'black-bare',
          pants: 'throwback',
          pantsNike: 'teal',
          socks: 'black',
        },
      ],
    },
    {
      id: 'jaguars-black-alt-2018',
      slug: 'black-alt',
      sleeveNike: 'teal',
      collarShield: true,
      name: 'Black Alternate',
      kind: 'alternate',
      jersey: 'black-alt',
      colors: { primary: '#101820', secondary: '#D7A22A', accent: '#006778' },
      legacyAccent: { uiAccent: '#2DD4D4', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2018,
          startSource: 'https://www.jaguars.com/team/history/uniforms',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Standard',
          helmet: 'black',
          pants: 'black',
          pantsNike: 'teal',
          socks: 'black',
        },
      ],
    },
    {
      id: 'jaguars-rivalries-2026',
      referencePacket: {
        classification: 'signature',
        sources: [
          {
            url: 'https://www.jaguars.com/news/nike-the-nfl-and-jacksonville-jaguars-reveal-the-team-s-2026-rivalries-uniform',
            role: 'equipment and design identity',
            covers: ['helmet', 'paint', 'design identity', 'collar', 'wordmark', 'pants'],
          },
          {
            url: 'https://www.jaguars.com/photos/jaguars-rivalries-uniform-details-nfl-rivalries-2026',
            role: 'construction and front details',
            covers: ['collar', 'wordmark', 'numerals', 'sleeves', 'pants'],
          },
        ],
        observed: [
          'White jersey with black and teal bands down the collar sides and Bold City inside the neck.',
          'Black script Jaguars wordmark edged in gold; black serif numerals outlined in gold over a gold-edged teal drop shadow.',
          'Jaguar head on each sleeve with a teal swoosh above it and a black binding at the hem.',
          'Teal helmet with the jaguar head and a gold cage; black pants with a gold-trimmed teal stripe; white socks.',
        ],
        approximations: [
          'Body, teal and gold use the published team colors; the cream cloth and brighter helmet teal are not represented.',
          'Wordmark, inside-neck script and numerals use substitute fonts.',
          'The tonal jaguar print in the numerals and pants, the metallic sleeve patch, the 904 bumper and the Since 95 outer-collar script are not represented.',
        ],
      },
      slug: 'rivalries-2026',
      sleeveNike: 'teal',
      name: 'Rivalries',
      kind: 'alternate',
      jersey: 'rivalries',
      colors: { primary: '#FFFFFF', secondary: '#101820', accent: '#006778' },
      legacyAccent: { uiAccent: '#2DD4D4', onAccent: '#0a0e1a' },
      periods: [
        {
          from: 2026,
          startSource:
            'https://www.jaguars.com/news/nike-the-nfl-and-jacksonville-jaguars-reveal-the-team-s-2026-rivalries-uniform',
          verifiedOn: '2026-12-04',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Teal helmet / black pants',
          helmet: 'rivalries',
          pants: 'rivalries',
          pantsNike: 'teal',
          socks: 'white',
        },
      ],
    },
  ],
};
