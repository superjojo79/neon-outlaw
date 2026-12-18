// Stryker mutation testing configuration — NEON OUTLAW
// Docs: https://stryker-mutator.io/docs/stryker-js/configuration/
/** @type {import('@stryker-mutator/api/core').PartialStrykerOptions} */
export default {
  testRunner: 'vitest',
  checkers: ['typescript'],

  // Only pure logic is mutated: core + game (not main.ts, render, input, audio).
  mutate: ['src/core/**/*.ts', 'src/game/**/*.ts'],

  thresholds: {
    high: 80,
    low: 60,
    break: 0,
  },

  tempDirName: '.stryker-tmp',

  reporters: ['progress', 'clear-text', 'html'],
  htmlReporter: {
    fileName: 'reports/mutation/index.html',
  },

  concurrency: 2,

  // Static mutants are expensive to test (full reload + all tests each time).
  ignoreStatic: true,
};
