# Tâche 2 — Renderer Canvas 2D, découpée en 4 étapes

Objectif : créer `src/render/canvas.ts`, le renderer du jeu (ne modifie jamais la logique).
Chaque étape est confiée à un sous-agent, une seule à la fois. Chaque étape **étend** le fichier
existant et se termine par une vérification de compilation.

Commande de vérification (à chaque étape) :

```
npx tsc --noEmit --strict --target ES2022 --module ESNext --moduleResolution bundler src/render/canvas.ts src/core/types.ts src/core/world.ts src/core/rng.ts src/core/collision.ts
```

Palette imposée (issue de `src/style.css`) :
- Fond : `#0a0a0f`, violet profond `#1a0a2e`, bleu nuit `#1a1a2e`
- Rose néon : `#ff2d78`, rose clair `#ff6b9d`
- Cyan : `#00ffff`
- Texte : `#e0e0e0`, gris `#888`

Canvas : 400 × 700 (portrait). Les coordonnées du monde = coordonnées canvas.

---

## Étape 2.1 — Squelette, palette, background

Créer `src/render/canvas.ts` avec :

1. Un export `PALETTE` (objet `as const`) contenant les couleurs ci-dessus.
2. Un export `drawBackground(ctx: CanvasRenderingContext2D, width: number, height: number, time: number): void` :
   - dégradé vertical sombre (violet profond en haut → noir en bas) ;
   - une ligne d'horizon néon (rose/cyan) vers ~35 % de la hauteur ;
   - une grille en perspective sous l'horizon (lignes qui convergent vers un point de fuite au centre de l'horizon), avec un léger défilement animé par `time` ;
   - éventuellement quelques étoiles/points fixes en haut.
3. Aucune dépendance autre que le canvas 2D. Pas d'import DOM.

Vérifier la compilation.

---

## Étape 2.2 — Héros et ennemis

Ajouter au fichier existant :

1. `drawHero(ctx: CanvasRenderingContext2D, hero: Hero): void` :
   - glow cyan (`shadowBlur` + `shadowColor`) ;
   - silhouette de cowboy/outlaw simple (cercle corps + chapeau), orientation vers le haut ;
   - petit indicateur de vie au-dessus si `hp < maxHp` (barre cyan).
2. `drawEnemy(ctx: CanvasRenderingContext2D, enemy: Enemy): void` :
   - glow rose ;
   - `bandit` = silhouette simple, `robot` = forme carrée/anguleuse, `boss` = plus grand (rayon déjà 40) ;
   - si `kind === 'boss'` ou `enemyType === 'boss'` : barre de HP au-dessus (fond sombre + remplissage rose, largeur proportionnelle à `hp/maxHp`).
3. Importer les types `Hero`, `Enemy` depuis `../core/types`.

Vérifier la compilation.

---

## Étape 2.3 — Balles et pickups

Ajouter au fichier existant :

1. `drawBullet(ctx, bullet: Bullet): void` — petit trait/ellipse cyan avec glow, orienté vers le haut.
2. `drawEnemyBullet(ctx, bullet: Bullet): void` — petit projectile rose/orange avec glow, orienté vers le bas.
3. `drawPickup(ctx, pickup: Pickup): void` :
   - `health` = croix rose/verte avec glow ;
   - `xp` = losange cyan avec glow ;
   - pulsation légère basée sur `pickup.ttl` (optionnel, simple).
4. Importer `Bullet`, `Pickup` depuis `../core/types`.

Vérifier la compilation.

---

## Étape 2.4 — Événements, composition, vérification finale

Ajouter au fichier existant :

1. `drawEvents(ctx: CanvasRenderingContext2D, events: GameEvent[], width: number, height: number): void` :
   - `kill` = petite explosion/étincelle rose à `pos` ;
   - `heroHit` = flash rouge/vignette sur les bords ;
   - `pickup` = petite étincelle cyan/verte à `pos` ;
   - `levelComplete` / `gameOver` / `victory` = texte centré (couleurs néon).
   - Les événements n'ont pas de durée propre : un simple rendu basé sur la présence dans le tableau suffit (le tableau est réinitialisé à chaque frame par `World.update`).
2. `renderGame(ctx: CanvasRenderingContext2D, state: GameState, width: number, height: number): void` :
   - appelle `drawBackground` ;
   - parcourt `state.entities` et dispatch selon `kind` vers `drawHero` / `drawEnemy` / `drawBullet` / `drawEnemyBullet` / `drawPickup` ;
   - appelle `drawEvents(ctx, state.events, width, height)`.
   - Important : `state.entities` contient le héros, les ennemis, les balles, les balles ennemies et les pickups. Le héros est `kind === 'hero'`, les ennemis `kind === 'enemy' | 'boss'`, etc.
3. Vérifier la compilation.

---

## Contraintes communes

- Ne jamais modifier la logique du jeu ni les autres fichiers.
- Ne pas créer d'autres fichiers que `src/render/canvas.ts`.
- Ne pas lancer de tests (aucun test n'existe encore).
- Ne pas commiter.
- Respecter la palette et le style far-west cyberpunk.
