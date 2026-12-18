/**
 * Règles d'architecture NEON OUTLAW (dependency-cruiser 18.x).
 * Vérification : `npm run test:arch`.
 *
 * @type {import('dependency-cruiser').IConfiguration}
 */
module.exports = {
  forbidden: [
    {
      name: 'no-circular',
      severity: 'error',
      comment: 'Les dépendances circulaires sont interdites.',
      from: {},
      to: { circular: true },
    },
    {
      name: 'core-only-core',
      severity: 'error',
      comment:
        'src/core ne doit dépendre de rien hors de src/core (pas de game/render/input/audio, ni DOM, ni CSS, ni package externe).',
      from: { path: '^src/core/' },
      to: { pathNot: '^src/core/' },
    },
    {
      name: 'game-only-core-game',
      severity: 'error',
      comment:
        'src/game peut dépendre uniquement de src/core et de src/game (pas de render/input/audio/main.ts/CSS).',
      from: { path: '^src/game/' },
      to: { pathNot: '^src/(core|game)/' },
    },
    {
      name: 'render-only-core-render',
      severity: 'error',
      comment:
        'src/render peut dépendre uniquement de src/core et de src/render (pas de game/input/audio/main.ts/CSS).',
      from: { path: '^src/render/' },
      to: { pathNot: '^src/(core|render)/' },
    },
    {
      name: 'no-css-from-logic',
      severity: 'error',
      comment: 'Aucun import de feuille de style .css depuis src/core ou src/game.',
      from: { path: '^src/(core|game)/' },
      to: { path: '\\.css$' },
    },
  ],
  allowed: [],
  allowedSeverity: 'error',
  options: {
    doNotFollow: { path: 'node_modules' },
    exclude: { path: '(^|/)(node_modules|dist)/' },
    tsPreCompilationDeps: true,
  },
};
