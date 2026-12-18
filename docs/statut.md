Objective
- Build a portrait-mode shoot'm'all game ("NEON OUTLAW") in a far-west cyberpunk universe for Android, with a story, hero progression, increasing difficulty, and a full quality pipeline (unit, architecture, integration, E2E, fuzzing, mutation). Prototype HTML first; signal missing tools (sounds/music/graphics, Android SDK) to the user.
Requirements
- Shoot'm'all game, far-west cyberpunk universe, Android target, portrait mode
- Nervous, easy-to-learn gameplay; increasing difficulty; hero progression system
- Story as a thread between levels
- Git repo initialized in current directory (C:\Users\benoi\projects\test)
- Quality: unit tests, architecture tests (if applicable), integration tests, E2E tests; fuzzing and mutation testing
- Prototype HTML to preview gameplay
- Save progress regularly (git commits + save system)
- Signal missing tools (sounds, music, graphics) and Android SDK — user decides
- User communicates in French; assistant responds in French
Decisions
- Stack: TypeScript + Vite + Canvas 2D prototype; pure game logic separated from rendering (src/core, src/game); tests with Vitest, dependency-cruiser, Playwright, fast-check, Stryker
- Android via Capacitor planned but blocked (no Android SDK/Gradle/Flutter installed)
- Stryker: @stryker-mutator/core-cli and @stryker-mutator/cli do NOT exist (404); use @stryker-mutator/core (has stryker bin) + @stryker-mutator/vitest-runner + @stryker-mutator/typescript-checker
- 6 levels, 3 acts; 6 story beats; 6 upgrades; 6 level configs
Work State
Completed
- Environment explored: Node v24.13.0, npm 11.6.2, Java 25 (Temurin), adb 1.0.41 (no devices), NO Flutter/Gradle/Android SDK
- git init done (master branch, no commits yet); docs/PLAN.md created with plan/architecture/story/checklist
- package.json configured: name neon-outlaw, v0.1.0, type: module, scripts: dev, build, preview, test (vitest run), test:watch, test:coverage, test:e2e (playwright test), test:fuzz (vitest run tests/fuzz), test:mutation (stryker run), test:arch (dependency-cruiser src --config .dependency-cruiser.cjs), test:integration (vitest run tests/integration), test:all
- Dev deps installed: typescript 7.1.2, vite 8.4.4, vitest 5.1.2, @vitest/coverage-v8 5.1.2, fast-check 5.0.1, dependency-cruiser 18.9.1, @playwright/test 1.66.1, @stryker-mutator/core 10.1.1, @stryker-mutator/vitest-runner 10.1.1, @stryker-mutator/typescript-checker 10.1.1
- Directories created: src/core, src/game, src/render, src/input, src/data, src/audio, tests/unit, tests/integration, tests/e2e, tests/fuzz, tests/architecture
- src/core/types.ts — Entity/Bullet/Enemy/Hero/Pickup/GameState/WorldConfig/GameEvent types
- src/core/rng.ts — deterministic mulberry32 Rng class (next/int/float/pick/chance)
- src/core/collision.ts — distance, circleCollision, clamp
- src/core/world.ts — World class (spawn, fire, collisions, pickups, combo, phases), resetIds()
- src/game/levels.ts — 6 LevelConfigs (title/act/description/width/height/spawnRate/totalEnemies/enemySpeed/enemyHp/enemyDamage/boss), getLevel, getLevelCount
- src/game/story.ts — 6 StoryBeats, getStoryBeat, getAct
- src/game/progression.ts — HeroProgress, Upgrade, UPGRADES (6), createHeroProgress, addXp, applyUpgrade, getUpgradeEffect, getAvailableUpgrades
- src/game/save.ts — SaveData, SaveStore interface, MemorySaveStore, LocalStorageSaveStore, createSaveData
- src/game/game.ts — Game class (menu/story/playing/levelComplete/gameOver/victory phases), start, startLevel, update, applyUpgrade, nextLevel, restart, moveHero, moveHeroTo, load, snapshot
- index.html — portrait canvas 400x700, HUD, story/level-complete/game-over/victory/menu overlays
- src/style.css — far-west cyberpunk styling (neon pink #ff2d78, cyan #00ffff, dark bg)
Active
- Writing src/render/canvas.ts — FAILED: tool call was cut off by output token limit (tool.input-incomplete); file NOT created. Needs re-creation in smaller chunks.
Blocked
- Android build: no Android SDK/Gradle/Flutter — must be signaled to user
- Sounds/music/graphics assets: none — must be signaled to user
Next Move
1. Re-create src/render/canvas.ts in smaller chunks (background, hero, enemy, bullets, pickups, events); then src/main.ts (game loop, input, UI wiring), src/input/, src/audio/ stub
2. Fix known bugs in src/core/world.ts: duplicate maxHp key in createHero (hp:100, maxHp:100, then maxHp:100 again); Pickup has no ttl field but update() sets/filters p.ttl — add ttl to Pickup type or use another field
3. Create configs: tsconfig.json, vite.config.ts, .dependency-cruiser.cjs, playwright.config.ts, stryker.config.mjs
4. Write tests: unit (rng, collision, world, progression, levels, story, save, game), architecture (dependency-cruiser), integration (full game simulation), e2e (Playwright), fuzz (fast-check), mutation (Stryker)
5. Run npm run test:all, fix failures; run Playwright E2E; run Stryker mutation
6. Commit progress regularly (git); signal missing tools (Android SDK, sounds/music/graphics) to user
Relevant Files
- docs/PLAN.md: plan, architecture, story, checklist
- package.json: scripts and deps (name neon-outlaw)
- src/core/world.ts: main game simulation (has known bugs to fix)
- src/core/types.ts: shared types (Pickup missing ttl)
- src/game/game.ts: Game orchestrator (phases, save, snapshot)
- src/game/levels.ts, src/game/story.ts, src/game/progression.ts, src/game/save.ts: data/logic
- index.html, src/style.css: prototype shell (canvas 400x700, portrait)
- src/render/canvas.ts: NOT created — must be written
- src/main.ts: NOT created — must be written
- src/core/rng.ts, src/core/collision.ts: pure helpers
Important Context
- Working dir: C:\Users\benoi\projects\test (Windows); git repo initialized, master branch, ZERO commits so far
- No tsconfig.json, vite.config.ts, .dependency-cruiser.cjs, playwright.config.ts, stryker.config.mjs yet — test:arch, test:e2e, test:mutation will fail until created
- World uses module-level nextId counter with resetIds() for tests; Game takes optional SaveStore (MemorySaveStore for tests)
- Game.update() transitions to levelComplete/gameOver; applyUpgrade only allowed in levelComplete phase; nextLevel advances or sets victory
- World.update() spawns boss when enemiesToSpawn === 1 (boss level); enemy bullets fired via rng.chance(0.02) (boss 0.05)
- World.fireHero() spreads volley bullets with vel.x = offset * 0.5
- Game.snapshot() returns phase/level/storyText/hero/world state/availableUpgrades/save
- Canvas renderer was mid-write when cut off: it draws background (gradient, neon horizon, grid), hero (cyan glow), enemy (pink, boss bigger, HP bar), bullets, pickups, events — re-create with same design
- No tests written yet; no git commits; no Android build possible
- User asked to signal missing tools (sounds/music/graphics) — pending, not yet reported