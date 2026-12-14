export const referencePacket = {
  classification: 'signature',
  sources: [
    {
      url: 'https://www.baltimoreravens.com/the-next-flight/',
      role: 'front-and-detail',
      covers: [
        'wing collar',
        'midnight purple numeral outline',
        'heraldic sleeve shields',
        'diagonally cut talon stripes',
        'Ravens and Baltimore chest wordmarks',
      ],
    },
    {
      url: 'https://www.baltimoreravens.com/news/baltimore-ravens-unveil-new-uniforms-press-release',
      role: 'design-description',
      covers: [
        'wing collar',
        'midnight purple numeral outline',
        'heraldic sleeve shields',
        'diagonally cut talon stripes',
        'Ravens and Baltimore chest wordmarks',
      ],
    },
  ],
  observed: [
    'wing collar',
    'midnight purple numeral outline',
    'heraldic sleeve shields',
    'diagonally cut talon stripes',
    'Ravens and Baltimore chest wordmarks',
    'round numerals',
    'sleeve hem bands, black on purple and purple on white',
  ],
  approximations: [
    'The round numeral is outlined from the pinned DIN face, not the club-specific number font.',
    'Iridescence is represented by a fixed midnight-purple paint.',
    'The sleeve shield keeps its quarters and letters with simplified heraldic detail and no banner lettering.',
    'Chest lettering is outlined from the pinned Copperplate face.',
  ],
} as const;

const darknessDetails = [
  'wing collar',
  'heraldic sleeve shields',
  'diagonally cut talon stripes',
  'white Ravens chest wordmark',
  'round numerals',
  'purple cuffs',
  'front-facing raven with red eyes',
] as const;

export const darknessReferencePacket = {
  classification: 'signature',
  sources: [
    {
      url: 'https://www.baltimoreravens.com/photos/game-action-gallery-ravens-vs-chargers-week-10',
      role: 'front-and-detail',
      covers: darknessDetails,
    },
    {
      url: 'https://www.baltimoreravens.com/news/ravens-uniforms-puple-rising-darkness-falls-theme-games-gate-giveaways-2026',
      role: 'design-description',
      covers: ['matte black helmet', 'front-facing raven with red eyes'],
    },
  ],
  observed: [...darknessDetails, 'matte black helmet'],
  approximations: [
    ...referencePacket.approximations,
    'Charcoal shell and decal tones approximate the matte finish under stadium lights.',
    'The interior neck lettering is omitted at picker scale.',
  ],
} as const;
