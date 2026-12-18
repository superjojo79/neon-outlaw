/**
 * NEON OUTLAW — Point d'entrée du jeu.
 * Étape 3.3 : boucle requestAnimationFrame + rendu Canvas 2D + input + HUD + audio.
 * Étape 3.4 : câblage des overlays UI (menu, story, level-complete + upgrades,
 * game-over, victory), synchronisés à chaque frame depuis `game.snapshot()`.
 */

import { Game, type GameSnapshot, type GamePhase } from './game/game';
import { LocalStorageSaveStore, type SaveData } from './game/save';
import { getAct } from './game/story';
import type { Upgrade } from './game/progression';
import { drawBackground, renderGame } from './render/canvas';
import { InputManager } from './input/input';
import { AudioManager, type SoundEffect } from './audio/audio';
import type { GameEvent } from './core/types';

/** Pas de temps maximal (s) pour éviter les sauts après un onglet inactif. */
const MAX_DT = 0.05;

/** Vitesse de repli du héros (px/s) si le monde n'est pas encore initialisé. */
const DEFAULT_HERO_SPEED = 260;

/** Références DOM du HUD. */
interface HudElements {
  score: HTMLDivElement;
  combo: HTMLDivElement;
  hpBar: HTMLDivElement;
  level: HTMLDivElement;
}

/** Références DOM des overlays et de leurs boutons. */
interface OverlayElements {
  menu: HTMLDivElement;
  menuSave: HTMLDivElement;
  startBtn: HTMLButtonElement;

  storyOverlay: HTMLDivElement;
  storyAct: HTMLDivElement;
  storyTitle: HTMLDivElement;
  storyText: HTMLDivElement;
  storyBtn: HTMLButtonElement;

  levelComplete: HTMLDivElement;
  levelCompleteTitle: HTMLDivElement;
  levelCompleteScore: HTMLDivElement;
  upgrades: HTMLDivElement;
  nextLevelBtn: HTMLButtonElement;

  gameOver: HTMLDivElement;
  gameOverTitle: HTMLDivElement;
  gameOverScore: HTMLDivElement;
  restartBtn: HTMLButtonElement;

  victory: HTMLDivElement;
  victoryTitle: HTMLDivElement;
  victoryScore: HTMLDivElement;
  victoryRestartBtn: HTMLButtonElement;
}

/** État interne de synchronisation des overlays entre deux frames. */
interface OverlayState {
  lastPhase: GamePhase | null;
  upgradeKey: string;
}

/** Effet sonore associé à chaque type d'événement de frame. */
const EVENT_SOUND: Partial<Record<GameEvent['type'], SoundEffect>> = {
  pickup: 'pickup',
  kill: 'hit',
  heroHit: 'hit',
  levelComplete: 'levelComplete',
  gameOver: 'gameOver',
};

/** Partie exposée sur `window.__NEON_OUTLAW__` pour le débogage et les tests E2E. */
interface NeonOutlawDebug {
  game: Game;
  input: InputManager;
  audio: AudioManager;
}

declare global {
  interface Window {
    __NEON_OUTLAW__?: NeonOutlawDebug;
  }
}

/** Récupère un élément HTMLDivElement du DOM ou lève une erreur explicite. */
function requireDivElement(id: string): HTMLDivElement {
  const el = document.getElementById(id);
  if (!(el instanceof HTMLDivElement)) {
    throw new Error(`NEON OUTLAW: élément #${id} introuvable dans le DOM.`);
  }
  return el;
}

/** Récupère un élément HTMLButtonElement du DOM ou lève une erreur explicite. */
function requireButtonElement(id: string): HTMLButtonElement {
  const el = document.getElementById(id);
  if (!(el instanceof HTMLButtonElement)) {
    throw new Error(`NEON OUTLAW: bouton #${id} introuvable dans le DOM.`);
  }
  return el;
}

/** Écrit un texte uniquement s'il a changé (évite de repeindre le DOM à chaque frame). */
function setText(el: HTMLElement, text: string): void {
  if (el.textContent !== text) el.textContent = text;
}

/** Met à jour le HUD (score, combo, barre de HP, niveau) depuis le snapshot courant. */
function updateHud(hud: HudElements, snap: GameSnapshot, game: Game): void {
  const world = snap.world;

  // Score
  setText(hud.score, String(world ? world.score : 0));

  // Combo : masqué tant que combo <= 1
  const combo = world ? world.combo : 0;
  if (combo > 1) {
    setText(hud.combo, `x${combo} COMBO`);
    hud.combo.classList.remove('hidden');
  } else {
    setText(hud.combo, '');
    hud.combo.classList.add('hidden');
  }

  // Barre de HP : héros depuis les entités, repli sur les getters du World
  let hp = 1;
  let maxHp = 1;
  const heroEntity = world?.entities.find((entity) => entity.kind === 'hero');
  if (heroEntity) {
    hp = heroEntity.hp;
    maxHp = heroEntity.maxHp;
  } else if (game.currentWorld) {
    hp = game.currentWorld.heroHp;
    maxHp = game.currentWorld.heroMaxHp;
  }
  const ratio = maxHp > 0 ? Math.max(0, Math.min(1, hp / maxHp)) : 0;
  const width = `${Math.round(ratio * 1000) / 10}%`;
  if (hud.hpBar.style.width !== width) hud.hpBar.style.width = width;

  // Niveau
  setText(hud.level, `NIVEAU ${snap.level + 1} — ${snap.levelTitle}`);
}

/** Joue les sons correspondant aux événements de la frame (tableau réinitialisé chaque update). */
function playEventSounds(audio: AudioManager, snap: GameSnapshot): void {
  const world = snap.world;
  if (!world) return;
  for (const event of world.events) {
    const effect = EVENT_SOUND[event.type];
    if (effect) audio.play(effect);
  }
}

/** Texte de #menu-save à partir de la sauvegarde éventuelle. */
function formatSaveLabel(save: SaveData | null): string {
  if (!save) return 'Aucune sauvegarde';
  const levelLabel = `niveau ${save.level + 1}`;
  const heroLabel = save.hero ? ` — héros niv. ${save.hero.level}` : '';
  return `Sauvegarde : ${levelLabel}${heroLabel} — score ${save.totalScore}`;
}

/** Construit les boutons d'upgrade dans #upgrades pour la liste et l'XP courants. */
function renderUpgrades(
  container: HTMLDivElement,
  upgrades: Upgrade[],
  heroXp: number,
  game: Game,
  state: OverlayState,
): void {
  container.replaceChildren();

  if (upgrades.length === 0) {
    const empty = document.createElement('div');
    empty.textContent = 'Aucune amélioration disponible.';
    container.appendChild(empty);
  }

  for (const upgrade of upgrades) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'upgrade-btn';
    btn.disabled = heroXp < upgrade.cost;

    const name = document.createElement('div');
    name.textContent = upgrade.name;
    const desc = document.createElement('div');
    desc.textContent = upgrade.description;
    const cost = document.createElement('div');
    cost.textContent = `Coût : ${upgrade.cost} XP`;
    btn.append(name, desc, cost);

    btn.addEventListener('click', () => {
      try {
        game.applyUpgrade(upgrade.id);
      } catch {
        // Upgrade refusée (phase/XP) : on rafraîchit simplement la liste.
      }
      // Rafraîchit immédiatement la liste avec le nouvel état du héros.
      const nextSnap = game.snapshot();
      renderUpgrades(container, nextSnap.availableUpgrades, nextSnap.hero.xp, game, state);
    });

    container.appendChild(btn);
  }

  state.upgradeKey = upgradesKeyFrom(upgrades, heroXp);
}

/** Clé de comparaison de la liste d'upgrades affichable. */
function upgradesKeyFrom(upgrades: Upgrade[], heroXp: number): string {
  return `${heroXp}:${upgrades.map((u) => u.id).join(',')}`;
}

function upgradesKey(snap: GameSnapshot): string {
  return upgradesKeyFrom(snap.availableUpgrades, snap.hero.xp);
}

/** Synchronise la visibilité et le contenu des overlays selon la phase courante. */
function syncOverlays(
  overlays: OverlayElements,
  snap: GameSnapshot,
  game: Game,
  state: OverlayState,
): void {
  const phase = snap.phase;
  const levelEntered = phase === 'levelComplete' && state.lastPhase !== 'levelComplete';

  overlays.menu.classList.toggle('hidden', phase !== 'menu');
  overlays.storyOverlay.classList.toggle('hidden', phase !== 'story');
  overlays.levelComplete.classList.toggle('hidden', phase !== 'levelComplete');
  overlays.gameOver.classList.toggle('hidden', phase !== 'gameOver');
  overlays.victory.classList.toggle('hidden', phase !== 'victory');

  switch (phase) {
    case 'menu': {
      setText(overlays.menuSave, formatSaveLabel(snap.save));
      // La liste d'upgrades sera reconstruite à la prochaine entrée en levelComplete.
      state.upgradeKey = '';
      break;
    }
    case 'story': {
      setText(overlays.storyAct, `ACTE ${getAct(snap.level)}`);
      setText(overlays.storyTitle, snap.levelTitle);
      setText(overlays.storyText, snap.storyText);
      break;
    }
    case 'levelComplete': {
      const worldScore = snap.world ? snap.world.score : 0;
      const totalScore = snap.save ? snap.save.totalScore : worldScore;
      setText(overlays.levelCompleteTitle, 'NIVEAU TERMINÉ');
      setText(
        overlays.levelCompleteScore,
        `Score du niveau : ${worldScore} — Score total : ${totalScore}`,
      );

      const key = upgradesKey(snap);
      if (levelEntered || state.upgradeKey !== key) {
        renderUpgrades(overlays.upgrades, snap.availableUpgrades, snap.hero.xp, game, state);
      }
      break;
    }
    case 'gameOver': {
      const worldScore = snap.world ? snap.world.score : 0;
      setText(overlays.gameOverTitle, 'GAME OVER');
      setText(overlays.gameOverScore, `Score : ${worldScore}`);
      break;
    }
    case 'victory': {
      const totalScore = snap.save ? snap.save.totalScore : snap.world ? snap.world.score : 0;
      setText(overlays.victoryTitle, 'VICTOIRE');
      setText(overlays.victoryScore, `Score total : ${totalScore}`);
      break;
    }
    case 'playing':
      break;
  }

  state.lastPhase = phase;
}

/** Câble les boutons des overlays sur les transitions de `Game`. */
function bindOverlayButtons(
  overlays: OverlayElements,
  game: Game,
  input: InputManager,
): void {
  overlays.startBtn.addEventListener('click', () => {
    if (game.snapshot().save) {
      game.load();
    } else {
      game.start();
    }
  });

  overlays.storyBtn.addEventListener('click', () => {
    game.startLevel();
    input.clearPointer();
  });

  overlays.nextLevelBtn.addEventListener('click', () => {
    game.nextLevel();
  });

  overlays.restartBtn.addEventListener('click', () => {
    game.restart();
  });

  overlays.victoryRestartBtn.addEventListener('click', () => {
    game.restart();
  });
}

/** Récupère toutes les références DOM des overlays. */
function getOverlayElements(): OverlayElements {
  return {
    menu: requireDivElement('menu'),
    menuSave: requireDivElement('menu-save'),
    startBtn: requireButtonElement('start-btn'),

    storyOverlay: requireDivElement('story-overlay'),
    storyAct: requireDivElement('story-act'),
    storyTitle: requireDivElement('story-title'),
    storyText: requireDivElement('story-text'),
    storyBtn: requireButtonElement('story-btn'),

    levelComplete: requireDivElement('level-complete'),
    levelCompleteTitle: requireDivElement('level-complete-title'),
    levelCompleteScore: requireDivElement('level-complete-score'),
    upgrades: requireDivElement('upgrades'),
    nextLevelBtn: requireButtonElement('next-level-btn'),

    gameOver: requireDivElement('game-over'),
    gameOverTitle: requireDivElement('game-over-title'),
    gameOverScore: requireDivElement('game-over-score'),
    restartBtn: requireButtonElement('restart-btn'),

    victory: requireDivElement('victory'),
    victoryTitle: requireDivElement('victory-title'),
    victoryScore: requireDivElement('victory-score'),
    victoryRestartBtn: requireButtonElement('victory-restart-btn'),
  };
}

/** Lance la boucle de jeu (une frame = input → update → rendu → HUD → overlays → audio). */
function startGameLoop(
  canvas: HTMLCanvasElement,
  ctx: CanvasRenderingContext2D,
  game: Game,
  input: InputManager,
  audio: AudioManager,
  hud: HudElements,
  overlays: OverlayElements,
  overlayState: OverlayState,
): void {
  let lastTime = performance.now();

  const frame = (now: number): void => {
    // dt en secondes, borné à [0, MAX_DT]
    const elapsed = (now - lastTime) / 1000;
    const dt = Math.min(Math.max(elapsed, 0), MAX_DT);
    lastTime = now;

    const wasPlaying = game.currentPhase === 'playing';

    if (wasPlaying) {
      // Input : le pointeur (drag) est prioritaire sur le clavier
      const pointer = input.getPointer();
      if (pointer) {
        game.moveHeroTo(pointer.x, pointer.y);
      } else {
        const dir = input.getDirection();
        if (dir.dx !== 0 || dir.dy !== 0) {
          const speed = game.currentWorld?.heroEntity.speed ?? DEFAULT_HERO_SPEED;
          game.moveHero(dir.dx * speed * dt, dir.dy * speed * dt);
        }
      }

      // Simulation (Game.update appelle World.update)
      game.update(dt);
    }

    const snap = game.snapshot();

    // Audio : uniquement la frame où le monde a été mis à jour (évite de rejouer
    // les events levelComplete/gameOver figés dans les phases non-jouantes).
    if (wasPlaying) playEventSounds(audio, snap);

    // Rendu
    if (snap.world) {
      renderGame(ctx, snap.world, canvas.width, canvas.height);
    } else {
      drawBackground(ctx, canvas.width, canvas.height, now / 1000);
    }

    // HUD
    updateHud(hud, snap, game);

    // Overlays UI (menu, story, level-complete, game-over, victory)
    syncOverlays(overlays, snap, game, overlayState);

    requestAnimationFrame(frame);
  };

  requestAnimationFrame(frame);
}

/** Initialise le canvas, les managers, le HUD et la boucle de jeu. */
function bootstrap(): void {
  const canvasEl = document.getElementById('game');
  if (!(canvasEl instanceof HTMLCanvasElement)) {
    throw new Error('NEON OUTLAW: canvas #game introuvable dans le DOM.');
  }

  const ctx = canvasEl.getContext('2d');
  if (!ctx) {
    throw new Error('NEON OUTLAW: contexte Canvas 2D indisponible pour #game.');
  }

  const hud: HudElements = {
    score: requireDivElement('hud-score'),
    combo: requireDivElement('hud-combo'),
    hpBar: requireDivElement('hud-hp-bar'),
    level: requireDivElement('hud-level'),
  };

  const overlays = getOverlayElements();
  const overlayState: OverlayState = { lastPhase: null, upgradeKey: '' };

  const game = new Game(new LocalStorageSaveStore());
  const input = new InputManager(canvasEl);
  const audio = new AudioManager();

  // Hook de débogage / E2E (les overlays s'appuient sur ce même `game`).
  window.__NEON_OUTLAW__ = { game, input, audio };

  bindOverlayButtons(overlays, game, input);

  startGameLoop(canvasEl, ctx, game, input, audio, hud, overlays, overlayState);
}

if (typeof document !== 'undefined') {
  bootstrap();
}
