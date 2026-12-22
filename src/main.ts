/// <reference types="vite/client" />

import { App } from '@capacitor/app';
import { Capacitor } from '@capacitor/core';
import { AudioManager, type SoundEffect } from './audio/audio';
import type { GameEvent } from './core/types';
import { fitViewport, SCENE_HEIGHT, SCENE_VIEW, SCENE_WIDTH } from './core/viewport';
import { Game, type GamePhase, type GameSnapshot } from './game/game';
import { Haptics } from './game/haptics';
import { getSkillCost, SKILLS, UPGRADES, WEAPONS } from './game/progression';
import { LocalStorageSaveStore } from './game/save';
import { getAct } from './game/story';
import { InputManager } from './input/input';
import { AimStick } from './input/stick';
import { roads } from './render/road';
import { Scene } from './render/canvas';

declare global {
  interface Window {
    __NEON_OUTLAW__?: { game: Game; input: InputManager; audio: AudioManager };
  }
}

const STEP = 1 / 60;

const numbers = new Intl.NumberFormat('fr');
const game = new Game(new LocalStorageSaveStore());
const scene = new Scene();
const shakeStorageKey = 'neon-outlaw-camera-shake';
const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
let shakeEnabled = true;
try {
  const savedShake = localStorage.getItem(shakeStorageKey);
  if (savedShake !== null) shakeEnabled = savedShake === 'true';
} catch { /* The preference remains available for this session. */ }
scene.shakeEnabled = shakeEnabled;
const aimStorageKey = 'neon-outlaw-aim';
let aimMode: 'touch' | 'stick' = 'touch';
try {
  if (localStorage.getItem(aimStorageKey) === 'stick') aimMode = 'stick';
} catch { /* Touch aiming remains the default. */ }
const audio = new AudioManager();
const haptics = new Haptics();

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  const match = document.getElementById(id);
  if (!match) throw new Error('Missing element #' + id);
  return match as T;
}

function text(node: HTMLElement, value: string): void {
  if (node.textContent !== value) node.textContent = value;
}

const canvas = element<HTMLCanvasElement>('game');
const ctx = canvas.getContext('2d', { alpha: false })!;
let view = SCENE_VIEW;
const input = new InputManager(canvas, () => {
  const hero = game.currentWorld?.heroEntity;
  return game.currentPhase === 'playing' && hero ? { ...roads[game.currentLevel].project(hero.pos), radius: hero.radius } : null;
}, SCENE_WIDTH, SCENE_HEIGHT, ({ x, y }) => {
  const world = game.currentWorld;
  if (game.currentPhase !== 'playing' || !world || world.state.duelRemaining <= 0) return false;
  const enemy = roads[game.currentLevel].target(world.enemiesList, { x, y });
  if (enemy) world.markTarget(enemy.pos.x, enemy.pos.y);
  return true;
}, (point, radius) => roads[game.currentLevel].constrain(point, radius), () => view.top, (point) => {
  const world = game.currentWorld;
  if (aimMode !== 'touch' || !world || world.state.duelRemaining > 0) return;
  const enemy = roads[game.currentLevel].target(world.enemiesList, point);
  if (enemy) world.selectTarget(enemy.id === world.state.targetId ? null : enemy.id);
});
const stickBase = element('aim-stick');
const stick = new AimStick(stickBase, element('aim-knob'));
const help = element<HTMLDialogElement>('help');
const special = element<HTMLButtonElement>('special-btn');
const duel = element<HTMLButtonElement>('duel-btn');
const duelState = element('duel-state');
const duelStatus = element('duel-status');
const duelLabel = element('duel-label');
const duelTime = element('duel-time');
const duelMeter = element('duel-meter');
const getBack = element<HTMLButtonElement>('continue-btn');
const hp = element('hud-hp');
const hpBar = element('hud-hp-bar');
const level = element('hud-level');
const score = element('hud-score');
const combo = element('hud-combo');
const wave = element('hud-wave');
const specialState = element('special-state');
const fieldWorkshop = element<HTMLDialogElement>('field-workshop');
const workshopTemplate = element<HTMLTemplateElement>('workshop-template');
const completionWorkshop = element('completion-workshop');
completionWorkshop.append(workshopTemplate.content.cloneNode(true));
const workshopContent = element('workshop-content');
const upgrades = element('upgrades');
const workshopTabs = [...workshopContent.querySelectorAll<HTMLButtonElement>('[data-workshop]')];
const weapon = element('hud-weapon');
const shield = element('hud-shield');
const shieldBar = element('hud-shield-bar');

canvas.tabIndex = -1;
const screens: Record<GamePhase, HTMLElement> = {
  menu: element('menu'),
  story: element('story-overlay'),
  playing: element('hud'),
  paused: element('pause'),
  levelComplete: element('level-complete'),
  gameOver: element('game-over'),
  victory: element('victory'),
};

let lastPhase: GamePhase | null = null;
type WorkshopTab = 'upgrades' | 'arsenal' | 'skills';
let workshopKey = '';
let workshopTab: WorkshopTab = 'upgrades';
let lastBullet = 0;
let lastEnemyBullet = 0;
let projected: ReturnType<typeof roads[number]['frame']> | undefined;
const rival = element('rival');
const rivalHp = element<HTMLProgressElement>('rival-hp');
const rivalName = element('rival-name');
let announced = -1;
let foreground = true;
let previous = performance.now();
let accumulator = 0;

const soundByEvent: Partial<Record<GameEvent['type'], SoundEffect>> = {
  kill: 'hit',
  heroHit: 'hit',
  special: 'special',
  pickup: 'pickup',
  bossPhase: 'phase',
  levelComplete: 'levelComplete',
  gameOver: 'gameOver',
  duelStart: 'duel',
  critical: 'critical',
  ricochet: 'ricochet',
  explosion: 'blast',
};

function updateHud(snapshot: GameSnapshot): void {
  const world = snapshot.world;
  const hero = game.currentWorld?.heroEntity;
  if (!world || !hero) return;
  const foe = game.currentWorld?.enemiesList.find(e =>
    e.hp > 0 && e.pos.y >= 0 && (e.kind === 'boss' || e.enemyType === 'marshal'));
  rival.hidden = !foe;
  if (foe) {
    const baron = foe.kind === 'boss';
    if (announced !== foe.id) {
      announced = foe.id;
      audio.play(baron ? 'baron' : 'marshal');
    }
    const phase = Number(foe.data.phase ?? 1);
    text(rivalName, baron ? 'Baron Neon · ' + ['Blindage', 'Surcharge', 'Furie'][phase - 1] : 'Le Marshal');
    const percent = Math.ceil(100 * foe.hp / foe.maxHp);
    if (rivalHp.value !== percent) rivalHp.value = percent;
  }
  const health = Math.round(100 * Math.max(0, hero.hp / hero.maxHp));
  const width = health + '%';
  if (hpBar.style.width !== width) {
    hpBar.style.width = width;
    hp.setAttribute('aria-valuenow', String(health));
  }
  text(level, snapshot.levelTitle);
  text(score, String(world.score).padStart(5, '0'));
  text(combo, world.combo > 1 ? '×' + world.combo : '');
  text(wave, 'Vague ' + world.wave + '/' + world.waveCount);
  text(weapon, WEAPONS.find((entry) => entry.id === world.weapon)?.name ?? '');
  shield.hidden = world.maxShield <= 0;
  if (!shield.hidden) {
    const shieldPercent = Math.round(100 * world.shield / world.maxShield);
    const shieldWidth = shieldPercent + '%';
    if (shieldBar.style.width !== shieldWidth) {
      shieldBar.style.width = shieldWidth;
      shield.setAttribute('aria-valuenow', String(shieldPercent));
    }
  }
  special.disabled = world.specialCooldown > 0;
  text(specialState, special.disabled ? Math.ceil(world.specialCooldown) + ' s' : 'Prête');
  const dueling = world.duelRemaining > 0;
  duel.disabled = dueling || world.duelCooldown > 0;
  duel.classList.toggle('engaged', dueling);
  duelStatus.hidden = !dueling;
  const readiness = 100 * (1 - world.duelCooldown / world.duelCooldownMax);
  duel.style.setProperty('--duel-ready', readiness + '%');
  text(duelState, dueling ? 'En cours' : duel.disabled ? Math.ceil(world.duelCooldown) + ' s' : 'Prêt');
  if (dueling) {
    const count = world.markedIds.length;
    text(duelLabel, count ? count + (count === 1 ? ' cible marquée' : ' cibles marquées') : 'Marquez vos cibles');
    const remaining = Math.ceil(world.duelRemaining * 10) / 10;
    text(duelTime, remaining.toLocaleString('fr', { minimumFractionDigits: 1 }) + ' s');
    duelMeter.style.width = (100 * world.duelRemaining / world.duelDuration) + '%';
  }
}

function workshopRow(name: string, description: string, caption: string, blocked: boolean, action: () => void): void {
  const button = document.createElement('button');
  const label = document.createElement('strong');
  const detail = document.createElement('small');
  const cost = document.createElement('span');
  button.className = 'upgrade';
  button.disabled = blocked;
  label.textContent = name;
  detail.textContent = description;
  cost.textContent = caption;
  button.append(label, detail, cost);
  button.onclick = () => {
    const index = [...upgrades.children].indexOf(button);
    action();
    audio.play('pickup');
    sync();
    const refreshed = upgrades.children[index] as HTMLButtonElement | undefined;
    if (refreshed && !refreshed.disabled) refreshed.focus();
    else workshopTabs.find((tab) => tab.dataset.workshop === workshopTab)?.focus();
  };
  upgrades.append(button);
}

function workshop(snap: GameSnapshot): void {
  const hero = snap.hero;
  const { credits, xp, level: rank, xpToNext } = hero;
  const key = workshopTab + JSON.stringify(hero);
  if (key === workshopKey) return;
  workshopKey = key;
  text(element('level-complete-score'), numbers.format(hero.totalScore) + ' points cumulés · Vesper niv. ' + rank + ' · ' + xp + '/' + xpToNext + ' XP');
  text(element('workshop-balance'), numbers.format(credits) + ' crédits');
  text(element('workshop-equipped'), WEAPONS.find((entry) => entry.id === hero.weapon)?.name ?? '');
  for (const tab of workshopTabs) tab.setAttribute('aria-pressed', String(tab.dataset.workshop === workshopTab));
  upgrades.replaceChildren();

  if (workshopTab === 'arsenal') {
    for (const entry of WEAPONS) {
      const owned = hero.weapons.includes(entry.id);
      const equipped = hero.weapon === entry.id;
      const label = equipped ? 'Équipé' : owned ? 'Équiper' : 'Acheter · ' + entry.cost + ' cr';
      workshopRow(entry.name, entry.description, label, equipped || (!owned && credits < entry.cost), () => {
        if (owned) game.equipWeapon(entry.id);
        else game.buyWeapon(entry.id);
      });
    }
  } else if (workshopTab === 'skills') {
    for (const entry of SKILLS) {
      const rank = hero.skills[entry.id];
      const cost = getSkillCost(hero, entry.id);
      const next = entry.rankDescriptions[Math.min(rank, entry.maxLevel - 1)];
      const detail = 'Rang ' + rank + '/' + entry.maxLevel + ' · ' + next;
      workshopRow(entry.name, detail, cost === null ? 'Maximum' : cost + ' cr', cost === null || credits < cost, () => {
        game.trainSkill(entry.id);
      });
    }
  } else {
    for (const entry of UPGRADES) {
      const owned = hero.upgrades.includes(entry.id);
      workshopRow(entry.name, entry.description, owned ? 'Installé' : entry.cost + ' cr', owned || credits < entry.cost, () => {
        game.applyUpgrade(entry.id);
      });
    }
  }
  text(element('next-level-btn'), snap.level + 1 === game.levelCount ? 'Voir le bilan' : 'Niveau suivant');
}

for (const tab of workshopTabs) {
  tab.onclick = () => {
    workshopTab = tab.dataset.workshop as WorkshopTab;
    workshop(game.snapshot());
  };
}

function sync(): void {
  const snap = game.snapshot();
  const notice = element('save-warning');
  const hideWarning = !game.sessionOnly || snap.phase === 'playing';
  if (notice.hidden !== hideWarning) notice.hidden = hideWarning;
  if (snap.phase === 'playing') updateHud(snap);
  if (snap.phase === 'levelComplete') {
    if (lastPhase !== 'levelComplete') {
      completionWorkshop.append(workshopContent);
      workshopTab = 'upgrades';
      workshopKey = '';
    }
    workshop(snap);
  } else if (snap.phase === 'story' && fieldWorkshop.open) {
    workshop(snap);
  }
  if (snap.phase === lastPhase) return;

  for (const [phase, screen] of Object.entries(screens)) screen.hidden = phase !== snap.phase;
  const active = screens[snap.phase];
  if (snap.phase === 'menu') {
    getBack.hidden = !snap.save;
    const label = snap.save ? 'Sauvegarde · ' + numbers.format(snap.save.totalScore) + ' points' : '';
    text(element('menu-save'), label);
  } else if (snap.phase === 'story') {
    workshopKey = '';
    element('chapter').style.backgroundPosition = (snap.level % 2 * 100) + '% ' + (Math.floor(snap.level / 2) * 50) + '%';
    text(element('story-act'), 'Acte ' + getAct(snap.level) + ' · Niveau ' + (snap.level + 1) + '/' + game.levelCount);
    text(element('story-title'), snap.levelTitle);
    text(element('story-text'), snap.storyText);
    element('story-guide').hidden = snap.level > 0;
  } else if (snap.phase === 'gameOver') {
    text(element('game-over-score'), numbers.format(snap.world?.score ?? 0) + ' points sur cette tentative.');
  } else if (snap.phase === 'victory') {
    if (lastPhase === 'levelComplete') audio.play('victory');
    text(element('victory-score'), numbers.format(snap.hero.totalScore) + ' points · Meilleur combo ×' + snap.hero.maxCombo);
  }
  if (snap.phase === 'playing') {
    if (lastPhase === 'story') {
      announced = -1;
      audio.play('wind');
      projected = undefined;
      scene.reset();
      lastBullet = 0;
      lastEnemyBullet = 0;
    }
    canvas.focus({ preventScroll: true });
  } else {
    input.clear();
    stick.clear();
    accumulator = 0;
    if (lastPhase !== null) active.querySelector<HTMLElement>('button:not([hidden]):not(:disabled)')?.focus({ preventScroll: true });
  }
  lastPhase = snap.phase;
}

function bind(id: string, action: () => void): void {
  element<HTMLButtonElement>(id).onclick = () => {
    audio.unlock();
    action();
    sync();
  };
}

bind('start-btn', () => {
  if (game.snapshot().save && !window.confirm('Remplacer la campagne sauvegardée par une nouvelle partie ?')) return;
  game.newGame();
});
bind('continue-btn', () => game.continueGame());
bind('story-btn', () => game.startLevel());
bind('story-workshop-btn', () => {
  element('story-workshop').append(workshopContent);
  workshopTab = 'arsenal';
  workshopKey = '';
  workshop(game.snapshot());
  fieldWorkshop.showModal();
});
bind('pause-btn', () => game.pause());
bind('resume-btn', () => game.resume());
bind('special-btn', () => game.special());
bind('duel-btn', startDuel);
bind('next-level-btn', () => game.nextLevel());
bind('restart-btn', () => game.retryLevel());

function startDuel(): void {
  if (game.currentPhase === 'playing' && game.currentWorld?.startDuel()) {
    input.clear();
    canvas.focus({ preventScroll: true });
  }
}

function syncAim(): void {
  const touch = aimMode === 'touch';
  stickBase.hidden = touch;
  for (const button of document.querySelectorAll<HTMLButtonElement>('[data-action="aim"]')) {
    text(button, 'Visée : ' + (touch ? 'toucher' : 'joystick'));
  }
  text(element('story-guide'), 'Glissez pour déplacer Vesper. Le tir est automatique. '
    + (touch ? 'Touchez un ennemi pour le prendre pour cible.' : 'Le joystick de droite choisit la cible.'));
}

function toggleAim(): void {
  aimMode = aimMode === 'touch' ? 'stick' : 'touch';
  try { localStorage.setItem(aimStorageKey, aimMode); } catch { /* Session-only preference. */ }
  stick.clear();
  game.currentWorld?.aimToward(null);
  game.currentWorld?.selectTarget(null);
  syncAim();
}

reducedMotion.addEventListener('change', syncAudio);
function syncAudio(): void {
  for (const button of document.querySelectorAll<HTMLButtonElement>('[data-action="effects"], [data-action="music"]')) {
    const music = button.dataset.action === 'music';
    const on = music ? audio.musicEnabled : audio.effectsEnabled;
    button.setAttribute('aria-pressed', String(on));
    text(button, (music ? 'Musique' : 'Effets') + (on ? ' ✓' : ' ×'));
  }
  for (const button of document.querySelectorAll<HTMLButtonElement>('[data-action="haptics"]')) {
    button.setAttribute('aria-pressed', String(haptics.isEnabled));
    text(button, 'Vibrations ' + (haptics.isEnabled ? '✓' : '×'));
  }
  for (const button of document.querySelectorAll<HTMLButtonElement>('[data-action="shake"]')) {
    button.disabled = reducedMotion.matches;
    const active = scene.shakeEnabled && !reducedMotion.matches;
    button.setAttribute('aria-pressed', String(active));
    text(button, 'Secousses ' + (active ? '✓' : '×'));
  }
}

document.querySelectorAll<HTMLButtonElement>('[data-action]').forEach((button) => {
  button.onclick = () => {
    audio.unlock();
    switch (button.dataset.action) {
      case 'menu': game.returnToMenu(); break;
      case 'music': audio.toggleMusic(); break;
      case 'effects': audio.toggleEffects(); break;
      case 'haptics': haptics.toggle(); break;
      case 'shake':
        scene.shakeEnabled = !scene.shakeEnabled;
        try { localStorage.setItem(shakeStorageKey, String(scene.shakeEnabled)); } catch { /* Session-only preference. */ }
        break;
      case 'aim': toggleAim(); break;
      case 'help': help.showModal(); break;
    }
    syncAudio();
    sync();
  };
});

function back(): void {
  if (fieldWorkshop.open) fieldWorkshop.close();
  else if (help.open) help.close();
  else if (game.currentPhase === 'playing') game.pause();
  else if (game.currentPhase === 'paused') game.resume();
  else if (game.currentPhase !== 'menu') game.returnToMenu();
  else if (Capacitor.getPlatform() === 'android') void App.exitApp().catch(() => undefined);
  sync();
}

window.addEventListener('keydown', (event) => {
  if (event.repeat || event.defaultPrevented) return;
  if (event.code === 'Escape' && game.currentPhase !== 'menu' && !help.open && !fieldWorkshop.open) {
    event.preventDefault();
    back();
  }
  if (event.code === 'Space' && game.currentPhase === 'playing' && !(event.target instanceof HTMLButtonElement)) {
    event.preventDefault();
    audio.unlock();
    game.special();
  }
  if (event.code === 'KeyD' && game.currentPhase === 'playing' && !event.altKey && !event.ctrlKey && !event.metaKey) {
    event.preventDefault();
    audio.unlock();
    startDuel();
    sync();
  }
});

function setForeground(active: boolean): void {
  foreground = active;
  haptics.setForeground(active);
  audio.setForeground(active);
  if (!active) {
    game.pause();
    input.clear();
    accumulator = 0;
    sync();
  }
}

document.addEventListener('visibilitychange', () => setForeground(document.visibilityState === 'visible'));
window.addEventListener('pagehide', () => setForeground(false));
window.addEventListener('pageshow', () => setForeground(document.visibilityState === 'visible'));
if (Capacitor.isNativePlatform()) {
  void App.addListener('appStateChange', ({ isActive }) => setForeground(isActive && !document.hidden)).catch(() => undefined);
  void App.addListener('backButton', back).catch(() => undefined);
}

function resize(): void {
  const scale = Math.min(2, window.devicePixelRatio || 1);
  canvas.width = Math.round(canvas.clientWidth * scale);
  canvas.height = Math.round(canvas.clientHeight * scale);
  view = fitViewport(canvas.width, canvas.height);
  const zoom = canvas.width / SCENE_WIDTH;
  ctx.setTransform(zoom, 0, 0, zoom, 0, -view.top * zoom);
}

new ResizeObserver(resize).observe(canvas);
resize();
syncAudio();
syncAim();
sync();

if (import.meta.env.DEV) window.__NEON_OUTLAW__ = { game, input, audio };

function simulate(): void {
  const world = game.currentWorld;
  if (!world) return;
  if (world.state.duelRemaining <= 0) {
    const target = input.getPointer();
    if (target) {
      const destination = roads[game.currentLevel].inverse(target);
      game.followTarget(destination.x, destination.y, STEP);
    } else {
      const { dx, dy } = input.getDirection();
      if (dx || dy) game.moveHero(dx * world.heroSpeed * STEP, dy * world.heroSpeed * STEP);
    }
  }
  if (aimMode === 'stick') world.aimToward(stick.direction);
  game.update(STEP);
  projected = roads[game.currentLevel].frame(world.state);
  scene.ingest(projected);
  for (const event of projected.events) {
    if (event.type === 'impact' && event.pos) {
      const data = event.data;
      const metallic = data?.coverType === 'barrier' || data?.hero ||
        ['robot', 'drone', 'rider', 'marshal', 'boss', 'explosive'].includes(String(data?.enemyType));
      audio.combat(data?.coverType === 'crate' ? 'wood' : metallic ? 'metal' : 'body', event.pos.x);
    }
    const heavyKill = event.type === 'kill' && ['boss', 'marshal'].includes(String(event.data?.enemyType));
    const sound = heavyKill ? 'blast' : soundByEvent[event.type];
    if (sound) audio.play(sound);
    if (event.type === 'duelStart') haptics.pulse('duel', game.currentPhase === 'playing');
    else if (event.type === 'heroHit') haptics.pulse('damage', game.currentPhase === 'playing');
  }
  for (const entity of projected.entities) {
    if (entity.kind === 'enemyBullet' && entity.id > lastEnemyBullet) {
      lastEnemyBullet = entity.id;
      audio.combat('enemy', entity.pos.x);
    }
    if (entity.kind === 'bullet' && entity.id > lastBullet) {
      lastBullet = entity.id;
      audio.play('shoot', world.state.weapon, entity.pos.x);
      haptics.shot(world.state.weapon, game.currentPhase === 'playing');
    }
  }
}

function frame(now: number): void {
  const elapsed = Math.min(.09, Math.max(0, (now - previous) / 1000));
  previous = now;
  const phase = game.currentPhase;
  if (foreground && phase === 'playing') {
    accumulator += elapsed;
    while (accumulator >= STEP && game.currentPhase === 'playing') {
      simulate();
      accumulator -= STEP;
    }
  } else {
    accumulator = 0;
  }

  sync();
  const world = game.currentWorld;
  if (world && game.currentPhase !== 'story' && game.currentPhase !== 'menu') {
    scene.render(ctx, projected ?? roads[game.currentLevel].frame(world.state), game.currentLevel, view);
  }
  if (foreground) {
    const active = phase === 'playing' && world;
    let pressure = 0;
    if (active) {
      const hero = world.heroEntity;
      if (hero.hp <= hero.maxHp * .35) pressure += 2;
      let visibleEnemies = 0;
      for (const enemy of world.enemiesList) {
        if (enemy.pos.y <= 0) continue;
        visibleEnemies++;
        if (enemy.kind === 'boss') pressure += 3;
      }
      for (const bullet of world.enemyBulletsList) {
        if (Math.abs(bullet.pos.x - hero.pos.x) < 100 && Math.abs(bullet.pos.y - hero.pos.y) < 160) pressure++;
      }
      if (visibleEnemies >= 6) pressure += 2;
    }
    const shopping = phase === 'levelComplete' || fieldWorkshop.open;
    const scene = shopping ? 'shop' : phase === 'menu' || phase === 'victory' ? 'menu' : 'level';
    audio.tick(!!active, (world?.state.duelRemaining ?? 0) > 0, game.currentLevel, pressure, scene);
  }
  requestAnimationFrame(frame);
}

requestAnimationFrame(frame);
