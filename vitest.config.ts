import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    environment: 'node',
    // Seuls les fichiers *.test.ts sont exécutés par Vitest.
    // Les specs Playwright (*.spec.ts) vivent dans tests/e2e et ne doivent jamais être incluses.
    include: ['tests/**/*.test.ts'],
    exclude: ['tests/e2e/**', 'node_modules/**', 'dist/**'],
    coverage: {
      provider: 'v8',
      include: ['src/core/**/*.ts', 'src/game/**/*.ts', 'src/render/**/*.ts'],
      exclude: ['src/**/*.d.ts'],
      reporter: ['text', 'html'],
      reportsDirectory: 'coverage',
    },
  },
});
