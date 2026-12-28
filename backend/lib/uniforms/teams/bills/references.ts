export const coldFrontReferences = {
  classification: 'signature',
  sources: [
    {
      url: 'https://www.buffalobills.com/fans/rivalries-uniform',
      role: 'official construction details',
      covers: [
        'frosted helmet stripe and decals',
        'cracked-ice shoulder and pants panels',
        'outlined silver numbers',
        'silver sleeve buffalo',
        'BILLS MAFIA collar lettering',
      ],
    },
    {
      url: 'https://www.buffalobills.com/photos/game-frames-bills-vs-patriots-week-5',
      role: 'game-worn uniform',
      covers: ['all-white pairing', 'profile panel placement', 'white socks'],
    },
  ],
  observed: [
    'frosted helmet stripe and decals',
    'cracked-ice shoulder and pants panels',
    'outlined silver numbers',
    'silver sleeve buffalo',
    'BILLS MAFIA collar lettering',
    'all-white pairing',
    'profile panel placement',
    'white socks',
  ],
  approximations: [
    'Fine ice and metallic flake are represented with flat colors and larger facets.',
  ],
} as const;

export const nickelCityReferences = {
  classification: 'signature',
  sources: [
    {
      url: 'https://www.buffalobills.com/fans/nickel-city-uniform',
      role: 'official construction details',
      covers: ['Charge helmet', 'left chest buffalo', 'tonal sleeve and pants stripes'],
    },
    {
      url: 'https://www.buffalobills.com/photos/game-frames-bills-vs-chargers-week-3',
      role: 'game-worn uniform',
      covers: ['gray body and pants', 'hip buffalo', 'blue socks', 'outlined block numerals'],
    },
    {
      url: 'https://shop.buffalobills.com/en/mens-nike-gray-buffalo-bills-nickel-city-vapor-fuse-custom-elite-jersey/p-13882289732137799764%2Bz-9-1810424031',
      role: 'inside collar',
      covers: ['GO BILLS collar lettering'],
    },
  ],
  observed: [
    'Charge helmet',
    'left chest buffalo',
    'tonal sleeve and pants stripes',
    'gray body and pants',
    'hip buffalo',
    'blue socks',
    'outlined block numerals',
    'GO BILLS collar lettering',
  ],
  approximations: ['Royal socks are shown as a solid color. White ankles vary by wearer.'],
} as const;
