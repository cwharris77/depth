import type { TeamCatalog } from '../core/catalog';

const legacyAccent = { uiAccent: '#5BA8E8', onAccent: '#0a0e1a' };

export const TITANS_CATALOG: TeamCatalog = {
  teamId: 'titans',
  designs: [
    {
      id: 'titans-home-2018',
      slug: 'home',
      name: 'Home',
      kind: 'home',
      jersey: 'navy',
      colors: { primary: '#0C2340', secondary: '#4B92DB', accent: '#4B92DB' },
      legacyAccent,
      periods: [
        {
          from: 2018,
          to: 2025,
          startSource:
            'https://www.tennesseetitans.com/news/the-story-behind-titans-new-uniforms-and-helmet-20512660',
          source:
            'https://www.tennesseetitans.com/news/titans-unveil-new-uniforms-logo-to-represent-the-next-chapter-of-franchise-history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        { key: 'standard', label: 'Navy pants', helmet: 'navy-t', pants: 'navy', socks: 'navy' },
        {
          key: 'white-pants',
          label: 'White pants',
          helmet: 'navy-t',
          pants: 'white',
          socks: 'navy',
        },
      ],
    },
    {
      id: 'titans-away-2018',
      slug: 'away',
      name: 'Away',
      kind: 'away',
      jersey: 'white',
      colors: { primary: '#FFFFFF', secondary: '#0C2340', accent: '#4B92DB' },
      legacyAccent,
      periods: [
        {
          from: 2018,
          to: 2025,
          startSource:
            'https://www.tennesseetitans.com/news/the-story-behind-titans-new-uniforms-and-helmet-20512660',
          source:
            'https://www.tennesseetitans.com/news/titans-unveil-new-uniforms-logo-to-represent-the-next-chapter-of-franchise-history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        { key: 'standard', label: 'White pants', helmet: 'navy-t', pants: 'white', socks: 'white' },
        { key: 'navy-pants', label: 'Navy pants', helmet: 'navy-t', pants: 'navy', socks: 'white' },
      ],
    },
    {
      id: 'titans-oilers-throwback-1960',
      slug: 'oilers-throwback',
      name: '1960 Oilers',
      kind: 'throwback',
      jersey: 'light-blue',
      colors: { primary: '#4B92DB', secondary: '#C8102E', accent: '#FFFFFF' },
      legacyAccent,
      periods: [
        {
          from: 1960,
          to: 1960,
          startSource: 'https://www.tennesseetitans.com/history/logo-history',
          source: 'https://www.tennesseetitans.com/history/logo-history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'White pants',
          helmet: 'oilers',
          pants: 'oilers',
          socks: 'oilers',
        },
      ],
    },
    {
      id: 'titans-navy-alt-2018',
      slug: 'navy-alt',
      name: 'Navy Alternate',
      kind: 'alternate',
      jersey: 'navy-alt',
      colors: { primary: '#0C2340', secondary: '#4B92DB', accent: '#C8102E' },
      legacyAccent,
      periods: [
        {
          from: 2018,
          to: 2025,
          startSource:
            'https://www.tennesseetitans.com/news/the-story-behind-titans-new-uniforms-and-helmet-20512660',
          source:
            'https://www.tennesseetitans.com/news/titans-unveil-new-uniforms-logo-to-represent-the-next-chapter-of-franchise-history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        { key: 'standard', label: 'Navy pants', helmet: 'navy-t', pants: 'navy', socks: 'navy' },
      ],
    },
    {
      id: 'titans-titans-blue-home-2025',
      slug: 'titans-blue-home',
      name: 'Titans Blue Home',
      kind: 'home',
      jersey: 'blue-2025',
      colors: { primary: '#4B92DB', secondary: '#0C2340', accent: '#FFFFFF' },
      legacyAccent,
      periods: [
        {
          from: 2025,
          to: 2025,
          startSource:
            'https://www.tennesseetitans.com/news/titans-switching-to-titans-blue-as-primary-home-jersey-color-in-2025',
          source:
            'https://www.tennesseetitans.com/news/titans-unveil-new-uniforms-logo-to-represent-the-next-chapter-of-franchise-history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'White pants',
          helmet: 'navy-t',
          pants: 'white',
          socks: 'lightBlue',
        },
      ],
    },
    {
      id: 'titans-home-2026-2026',
      slug: 'home-2026',
      sleeveNike: 'navy',
      name: 'Home',
      kind: 'home',
      jersey: 'blue-2026',
      colors: { primary: '#4495D2', secondary: '#FFFFFF', accent: '#D50A0A' },
      legacyAccent,
      periods: [
        {
          from: 2026,
          startSource:
            'https://www.tennesseetitans.com/news/titans-unveil-new-uniforms-logo-to-represent-the-next-chapter-of-franchise-history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'White pants',
          helmet: 'white-2026',
          pants: 'white-2026',
          pantsNike: 'navy',
          socks: 'lightBlue2026',
        },
      ],
    },
    {
      id: 'titans-away-2026-2026',
      slug: 'away-2026',
      sleeveNike: 'navy',
      name: 'Away',
      kind: 'away',
      jersey: 'white-2026',
      colors: { primary: '#FFFFFF', secondary: '#4495D2', accent: '#D50A0A' },
      legacyAccent,
      periods: [
        {
          from: 2026,
          startSource:
            'https://www.tennesseetitans.com/news/titans-unveil-new-uniforms-logo-to-represent-the-next-chapter-of-franchise-history',
          verifiedOn: '2026-10-12',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Titans Blue pants',
          helmet: 'white-2026',
          pants: 'blue-2026',
          pantsNike: 'navy',
          socks: 'white',
        },
        {
          key: 'white-pants',
          label: 'White pants',
          helmet: 'white-2026',
          pants: 'white-2026',
          pantsNike: 'navy',
          socks: 'white',
        },
      ],
    },
    {
      id: 'titans-rivalries-2026',
      referencePacket: {
        classification: 'signature',
        sources: [
          {
            url: 'https://www.tennesseetitans.com/news/titans-to-wear-music-city-rivalries-uniform-nov-15-vs-jaguars',
            role: 'equipment and design identity',
            covers: ['helmet', 'paint', 'wordmark', 'numerals', 'pants'],
          },
          {
            url: 'https://www.tennesseetitans.com/photos/titans-music-city-uniforms',
            role: 'construction and front details',
            covers: ['collar', 'wordmark', 'numerals', 'sleeves', 'helmet'],
          },
        ],
        observed: [
          'Navy body and V collar, white Music City script, Titans blue numerals with a white edge and inner line.',
          'White-bordered six-string sleeve band, Titans blue neck tab with three navy stars.',
        ],
        approximations: [
          'Chest script uses a substitute brush font; numeral shapes are a drawn neon-tube approximation.',
          'Pants stripe colours follow the sleeve band; the front views do not show the pants stripe.',
          'Helmet logo metallic finish is drawn in silver.',
        ],
      },
      slug: 'rivalries-2026',
      sleeveNike: 'white',
      name: 'Rivalries',
      kind: 'alternate',
      jersey: 'rivalries-2026',
      colors: { primary: '#0C2340', secondary: '#4495D2', accent: '#FFFFFF' },
      legacyAccent,
      periods: [
        {
          from: 2026,
          startSource:
            'https://www.tennesseetitans.com/news/titans-to-wear-music-city-rivalries-uniform-nov-15-vs-jaguars',
          verifiedOn: '2026-12-07',
        },
      ],
      combinations: [
        {
          key: 'standard',
          label: 'Navy pants',
          helmet: 'rivalries-2026',
          pants: 'rivalries-2026',
          pantsNike: 'white',
          socks: 'navy',
        },
      ],
    },
  ],
};
