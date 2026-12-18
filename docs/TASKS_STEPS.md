# Découpage des tâches 3 à 6 en petites unités

Chaque unité est confiée à un sous-agent, **une seule à la fois**. Chaque unité se termine par une
vérification concrète (compilation, test, build). Ne jamais modifier la logique de jeu sans raison.

Ordre recommandé : **4 (configs) → 3 (main/input/audio) → 5 (tests unitaires) → 6 (arch/intégration/E2E/fuzz)**.
Les configs d'abord car `tsc`/Vitest/Playwright en ont besoin.

---

## Tâche 3 — Point d'entrée, input, audio

### 3.1 — `src/input/input.ts`
- Créer un gestionnaire d'entrées : clavier (flèches + WASD) et pointeur/tactile (drag sur le canvas).
- API minimale : `class InputManager { constructor(canvas: HTMLCanvasElement); getDirection(): {dx, dy}; getPointer(): {x, y} | null; dispose(): void }`.
- Normaliser les coordonnées pointeur vers l'espace canvas 400×700.
- Aucune dépendance au jeu. Vérifier `tsc`.

### 3.2 — `src/audio/audio.ts`
- Créer un stub audio WebAudio : `class AudioManager { constructor(); play(effect: 'shoot'|'hit'|'pickup'|'levelComplete'|'gameOver'): void; setMuted(m: boolean): void; get muted(): boolean }`.
- Générer des bips synthétiques (oscillateur + gain court), **sans aucun fichier asset**.
- Démarrer l'AudioContext seulement après une interaction utilisateur (contrainte navigateur).
- Signaler dans le rapport : aucun asset son/musique fourni, stub synthétique en attendant.
- Vérifier `tsc`.

### 3.3 — `src/main.ts` (boucle + rendu + input)
- Créer `Game` (avec `LocalStorageSaveStore`), `Renderer`/`renderGame`, `InputManager`, `AudioManager`.
- Boucle `requestAnimationFrame` avec `dt` borné (ex. max 0.05 s).
- Appliquer l'input au héros (`moveHero`/`moveHeroTo`), appeler `game.update(dt)`, puis `renderGame`.
- Mettre à jour le HUD (score, combo, barre HP, niveau) depuis `game.snapshot()`.
- **Sans** câbler encore les overlays (menu/story/etc.) : juste la boucle qui tourne.
- Vérifier `tsc` et `npx vite build` (ou au moins que le module se résout).

### 3.4 — `src/main.ts` (overlays UI)
- Câbler les overlays existants de `index.html` : menu, story, level-complete (+ upgrades), game-over, victory.
- Boutons : start → story → startLevel ; story-btn ; next-level-btn ; upgrade buttons ; restart ; victory-restart.
- Afficher/masquer via la classe `hidden` selon `snapshot().phase`.
- Sauvegarde/chargement : afficher `menu-save`, appeler `game.load()` au démarrage si sauvegarde.
- Vérifier `tsc` + `npx vite build`.

---

## Tâche 4 — Configurations

Chaque config est une unité séparée.

### 4.1 — `tsconfig.json`
- Cible ES2022, `module`/`moduleResolution` bundler, `strict: true`, `noEmit: true`, `lib: ["ES2022","DOM"]`, `types: ["vitest/globals"]` si besoin.
- `include: ["src", "tests"]`.
- Vérifier `npx tsc --noEmit`.

### 4.2 — `vite.config.ts`
- Plugin de base, `server.port`, `build.outDir`. Éventuellement `test` (si Vitest lit ce fichier) ou séparer.
- Vérifier `npx vite build` (peut échouer tant que `src/main.ts` est incomplet — le signaler).

### 4.3 — `.dependency-cruiser.cjs`
- Règles d'architecture : `src/core` ne doit PAS importer `src/game`, `src/render`, `src/input`, `src/audio` ni le DOM.
- `src/game` peut importer `src/core`.
- `src/render` peut importer `src/core`.
- Interdire les imports circulaires.
- Vérifier `npm run test:arch`.

### 4.4 — `playwright.config.ts`
- `testDir: 'tests/e2e'`, navigateur chromium, `webServer` lançant `npm run dev` (ou `vite preview` après build), `baseURL`.
- Vérifier que la config se charge (`npx playwright test --list`).

### 4.5 — `stryker.config.mjs`
- `testRunner: 'vitest'`, `checkers: ['typescript']`, `mutate: ['src/core/**/*.ts', 'src/game/**/*.ts']` (exclure `main`/render), seuils raisonnables.
- Vérifier que `npx stryker run --dryRun` (ou `--help`) démarre sans erreur de config.

### 4.6 — `vitest.config.ts` (optionnel)
- Uniquement si nécessaire pour `coverage`/`include`/`environment: 'node'`. Sinon ignorer.

---

## Tâche 5 — Tests unitaires (un fichier = une unité)

Chaque fichier de test est une unité séparée. Utiliser Vitest. `World` : appeler `resetIds()` avant chaque test.

### 5.1 — `tests/unit/rng.test.ts`
- Déterminisme (même seed → même suite), `next` dans [0,1), `int(min,max)` borné, `pick`, `chance` statistiquement plausible.

### 5.2 — `tests/unit/collision.test.ts`
- `distance`, `circleCollision` (touche / ne touche pas / bord), `clamp`.

### 5.3 — `tests/unit/world.test.ts`
- Spawn d'ennemis selon `spawnRate`/`totalEnemies`, tir du héros selon `fireRate`, collisions balles→ennemis (kill, score, combo, pickups), balles ennemies→héros (dégâts, armure, combo reset), pickups→héros (soin/score), transitions `levelComplete`/`gameOver`, `moveHero` clampé, `applyUpgrade`.

### 5.4 — `tests/unit/progression.test.ts`
- `createHeroProgress`, `addXp` (level up, xpToNext), `applyUpgrade` (effets), `getUpgradeEffect`, `getAvailableUpgrades` (coût XP).

### 5.5 — `tests/unit/levels.test.ts` + `tests/unit/story.test.ts`
- 6 niveaux, difficulté croissante (spawnRate/totalEnemies/enemyHp), boss au dernier niveau, `getLevel` hors bornes, 6 beats, `getAct`.

### 5.6 — `tests/unit/save.test.ts`
- `createSaveData`, `MemorySaveStore` (save/load/clear), `LocalStorageSaveStore` (mock localStorage).

### 5.7 — `tests/unit/game.test.ts`
- Transitions de phases (menu→story→playing→levelComplete→story→…→victory), `applyUpgrade` seulement en `levelComplete`, `nextLevel`, `restart`, `load`, `snapshot`, sauvegarde en fin de niveau.

Vérification : `npm test` (ou `npx vitest run`) après chaque fichier.

---

## Tâche 6 — Architecture, intégration, E2E, fuzzing

### 6.1 — Vérification architecture
- S'assurer que `npm run test:arch` passe avec `.dependency-cruiser.cjs` (créé en 4.3). Corriger les violations si besoin.

### 6.2 — `tests/integration/full-run.test.ts`
- Simuler une partie complète en pur TS (sans DOM) : `Game` + `MemorySaveStore`, boucle `update(1/60)` avec input scripté, vérifier qu'on atteint `levelComplete` puis `victory` sur les 6 niveaux (ou au moins 1 niveau complet + progression).

### 6.3 — `tests/e2e/game.spec.ts`
- Playwright : charger la page, vérifier le canvas, cliquer "Commencer", vérifier l'overlay story, lancer le niveau, vérifier que le HUD/score évolue, vérifier game-over ou level-complete.

### 6.4 — `tests/fuzz/world.fuzz.test.ts`
- fast-check : `World` avec configs/inputs aléatoires ; invariants : HP dans [0,maxHp] (sauf gameOver), positions finies, pas de crash, `entities` cohérent, score/kills ≥ 0.

### 6.5 — Mutation testing
- Lancer `npm run test:mutation` (Stryker). Analyser le score, ajouter des tests ciblés si des mutants survivent dans `src/core`.

---

## Contraintes communes

- Une seule unité active à la fois.
- Ne pas commiter sans instruction ; commiter seulement aux jalons importants.
- Signaler les outils manquants (Android SDK, assets son/musique/graphismes) au fur et à mesure.
