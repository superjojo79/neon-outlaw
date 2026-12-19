/**
 * Machine à états du jeu — orchestre le monde, la story, la progression.
 */

import { World } from '../core/world';
import type { GameState } from '../core/types';
import { getLevel, getLevelCount } from './levels';
import { getStoryBeat } from './story';
import { createHeroProgress, addXp, applyUpgrade, getUpgradeEffect, getAvailableUpgrades, buyWeapon as purchaseWeapon, trainSkill as purchaseSkill, WEAPONS, type HeroProgress, type Upgrade, type WeaponId } from './progression';
import { cloneSave, createSaveData, type SaveData, type SaveStore } from './save';

export type GamePhase = 'menu' | 'story' | 'playing' | 'paused' | 'levelComplete' | 'gameOver' | 'victory';

export interface GameSnapshot {
  phase: GamePhase;
  level: number;
  levelTitle: string;
  storyText: string;
  hero: HeroProgress;
  world: GameState | null;
  availableUpgrades: Upgrade[];
  save: SaveData | null;
}

export class Game {
  private world: World | null = null;
  private level: number = 0;
  private hero: HeroProgress = createHeroProgress();
  private phase: GamePhase = 'menu';
  private saveStore: SaveStore | null = null;
  private totalScore = 0;
  private totalKills = 0;
  private maxCombo = 0;
  sessionOnly = false;
  private cachedSave: SaveData | null = null;

  constructor(saveStore: SaveStore | null = null) {
    this.saveStore = saveStore;
    // Read once for the menu's Continue state; never touch storage from snapshot/render.
    this.cachedSave = saveStore?.load() ?? null;
  }

  get currentLevel(): number {
    return this.level;
  }

  get currentPhase(): GamePhase {
    return this.phase;
  }

  get currentHero(): HeroProgress {
    return this.hero;
  }

  get currentWorld(): World | null {
    return this.world;
  }

  get levelCount(): number {
    return getLevelCount();
  }

  /** Démarre la partie (menu -> story) */
  start(): void {
    if (this.phase !== 'menu') return;
    this.phase = 'story';
  }

  newGame(): void { this.restart(); this.phase = 'story'; this.saveStore?.clear(); this.cachedSave = null; this.sessionOnly = false; }
  continueGame(): boolean { return this.load(); }
  retryLevel(): void { if (this.phase === 'gameOver') { this.world = null; this.phase = 'story'; } }
  returnToMenu(): void {
    this.world = null; this.phase = 'menu';
    this.level = 0; this.hero = createHeroProgress();
    this.totalScore = 0; this.totalKills = 0; this.maxCombo = 0;
  }
  pause(): void { if (this.phase === 'playing') this.phase = 'paused'; }
  resume(): void { if (this.phase === 'paused') this.phase = 'playing'; }

  /** Démarre le niveau actuel (story -> playing) */
  startLevel(): void {
    if (this.phase !== 'story') return;
    const config = getLevel(this.level);
    this.world = new World(config, this.level + 1);
    for (const id of this.hero.upgrades) this.world.applyUpgrade(getUpgradeEffect(id));
    this.world.equip(this.hero.weapon, this.hero.skills);
    this.phase = 'playing';
  }

  /** Update de la simulation */
  update(dt: number): void {
    if (this.phase !== 'playing' || !this.world) return;
    this.world.update(dt);
    const state = this.world.state;
    if (state.phase === 'levelComplete') {
      this.phase = 'levelComplete';
      this.totalScore += state.score;
      this.totalKills += state.kills;
      this.maxCombo = Math.max(this.maxCombo, state.maxCombo);
      // Ajouter XP
      this.hero = addXp({ ...this.hero, credits: this.hero.credits + state.credits }, state.earnedXp);
      this.hero = { ...this.hero, totalScore: this.totalScore, totalKills: this.totalKills, maxCombo: this.maxCombo };
      // Sauvegarder
      this.save();
    } else if (state.phase === 'gameOver') {
      this.phase = 'gameOver';
      this.save();
    }
  }

  /** Applique un upgrade */
  applyUpgrade(upgradeId: string): void {
    if (!this.canChangeLoadout()) return;
    this.hero = applyUpgrade(this.hero, upgradeId);
    const effect = getUpgradeEffect(upgradeId);
    if (this.world) {
      this.world.applyUpgrade(effect);
    }
    this.save();
  }

  private canChangeLoadout(): boolean { return this.phase === 'story' || this.phase === 'levelComplete'; }
  buyWeapon(id: string): boolean {
    if (!this.canChangeLoadout()) return false;
    const updated = purchaseWeapon(this.hero, id);
    this.hero = updated;
    this.save();
    return true;
  }
  equipWeapon(id: string): boolean {
    if (!this.canChangeLoadout() || !WEAPONS.some(w => w.id === id) || !this.hero.weapons.includes(id as WeaponId)) return false;
    this.hero = { ...this.hero, weapon: id as WeaponId };
    this.save();
    return true;
  }
  trainSkill(id: string): boolean {
    if (!this.canChangeLoadout()) return false;
    this.hero = purchaseSkill(this.hero, id);
    this.save();
    return true;
  }

  /** Passe au niveau suivant */
  nextLevel(): void {
    if (this.phase !== 'levelComplete') return;
    if (this.level + 1 >= getLevelCount()) {
      this.phase = 'victory';
      this.save();
      return;
    }
    this.level++;
    this.phase = 'story';
    this.save();
  }

  /** Recommence la partie */
  restart(): void {
    this.level = 0;
    this.hero = createHeroProgress();
    this.phase = 'menu';
    this.world = null;
    this.totalScore = 0;
    this.totalKills = 0;
    this.maxCombo = 0;
    this.cachedSave = null;
  }

  /** Déplace le héros */
  moveHero(dx: number, dy: number): void {
    if (this.phase === 'playing' && this.world) this.world.moveHero(dx, dy);
  }

  moveHeroTo(x: number, y: number): void {
    if (this.phase === 'playing' && this.world) this.world.moveHeroTo(x, y);
  }

  special(): boolean { return this.phase === 'playing' && !!this.world?.special(); }
  followTarget(x: number, y: number, dt: number): void { if (this.phase === 'playing') this.world?.followTarget(x, y, dt); }

  /** Sauvegarde */
  private save(): void {
    if (!this.saveStore) return;
    const savedPhase = this.phase === 'victory' ? 'victory' : this.phase === 'levelComplete' ? 'levelComplete' : 'story';
    const data = createSaveData(this.level, this.hero, this.totalScore, this.totalKills, this.maxCombo, savedPhase);
    this.sessionOnly = !this.saveStore.save(data);
    this.cachedSave = data;
  }

  /** Charge la sauvegarde */
  load(): boolean {
    if (!this.saveStore) return false;
    const data = this.cachedSave ? cloneSave(this.cachedSave) : null;
    if (!data) return false;
    this.world = null;
    this.level = data.level;
    this.hero = data.hero;
    this.totalScore = data.totalScore;
    this.totalKills = data.totalKills;
    this.maxCombo = data.maxCombo;
    this.hero = { ...this.hero, totalScore: data.totalScore, totalKills: data.totalKills, maxCombo: data.maxCombo };
    this.cachedSave = data;
    this.phase = data.phase;
    return true;
  }

  /** Snapshot pour le rendu */
  snapshot(): GameSnapshot {
    const config = getLevel(this.level);
    const story = getStoryBeat(this.level);
    return {
      phase: this.phase,
      level: this.level,
      levelTitle: config.title,
      storyText: story.text,
      hero: this.hero,
      world: this.world ? this.world.state : null,
      availableUpgrades: getAvailableUpgrades(this.hero),
      save: this.cachedSave,
    };
  }
}
