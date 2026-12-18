# Plan de travail — NEON OUTLAW (shoot'm'all far-west cyberpunk)

## Vision
Jeu de shoot'm'all portrait, univers far-west cyberpunk. Le héros (gunslinger cyber)
doit arrêter un syndicat de bandits-robots. Progression du héros, difficulté croissante,
story fil conducteur entre les niveaux.

## Stack
- Prototype web : TypeScript + Vite + Canvas 2D (logique pure séparée du rendu)
- Tests : Vitest (unitaires), architecture (dependency-cruiser), intégration (simulation),
  E2E (Playwright)
- Fuzzing : fast-check (property-based)
- Mutation : StrykerJS
- Android : Capacitor (à signaler — Android SDK non installé)

## Architecture cible
```
src/
  core/        # moteur : entités, monde, boucle, collision (pur, testable)
  game/        # règles : niveaux, progression, story, upgrades
  render/      # canvas (non testé unitairement, couvert par E2E)
  input/       # tactile/souris
  audio/       # (à signaler — pas de sons/musique)
  data/        # configs de niveaux, story, upgrades
tests/
  unit/        # logique pure
  architecture/# règles d'imports
  integration/ # simulation de partie complète
  e2e/         # Playwright (prototype)
  fuzz/        # fast-check
```

## Story (fil conducteur)
- Acte 1 — "Le Dernier Saloon" : le héros Vesper tombe sur Red Mesa, ville assiégée.
- Acte 2 — "La Ligne des Neons" : le syndicat "The Dust Syndicate" progresse.
- Acte 3 — "Le Baron Neon" : boss final, le Baron Neon.

## Progression du héros
- XP / niveaux, 3 branches d'upgrades (arme, armure, soin), déblocage d'armes.
- Sauvegarde locale (localStorage).

## Difficulté croissante
- 6 niveaux : ennemis de plus en plus rapides/résistants, nouveaux types, boss.

## Checklist
- [ ] Prototype HTML jouable
- [ ] Tests unitaires
- [ ] Tests architecture
- [ ] Tests intégration
- [ ] Tests E2E
- [ ] Fuzzing
- [ ] Mutation
- [ ] Story + progression
- [ ] Signaler outils manquants (sons/musique/graphismes, Android SDK)
