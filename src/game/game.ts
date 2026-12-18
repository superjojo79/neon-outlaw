/**
 * Machine à états du jeu — orchestre le monde, la story, la progression.
 */

import { World } from '../core/world';
import type { WorldConfig, GameState } from '../core/types';
import { getLevel, getLevelCount } from './levels';
import { getStoryBeat } from './story';
import { createHeroProgress, addXp, applyUpgrade, getUpgradeEffect, getAvailableUpgrades, type HeroProgress, type Upgrade } from './progression';
import { createSaveData, type SaveData, type SaveStore } from './save';

export type GamePhase = 'menu' | 'story' | 'playing' | 'levelComplete' | 'gameOver' | 'victory';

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

  constructor(saveStore: SaveStore | null = null) {
    this.saveStore = saveStore;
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

  /** Démarre le niveau actuel (story -> playing) */
  startLevel(): void {
    if (this.phase !== 'story') return;
    const config = getLevel(this.level);
    this.world = new World(config, this.level + 1);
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
      this.hero = addXp(this.hero, state.kills * 50);
      // Sauvegarder
      this.save();
    } else if (state.phase === 'gameOver') {
      this.phase = 'gameOver';
    }
  }

  /** Applique un upgrade */
  applyUpgrade(upgradeId: string): void {
    if (this.phase !== 'levelComplete') return;
    this.hero = applyUpgrade(this.hero, upgradeId);
    const effect = getUpgradeEffect(upgradeId);
    if (this.world) {
      this.world.applyUpgrade(effect);
    }
  }

  /** Passe au niveau suivant */
  nextLevel(): void {
    if (this.phase !== 'levelComplete') return;
    if (this.level + 1 >= getLevelCount()) {
      this.phase = 'victory';
      return;
    }
    this.level++;
    this.phase = 'story';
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
  }

  /** Déplace le héros */
  moveHero(dx: number, dy: number): void {
    if (this.world) this.world.moveHero(dx, dy);
  }

  moveHeroTo(x: number, y: number): void {
    if (this.world) this.world.moveHeroTo(x, y);
  }

  /** Sauvegarde */
  private save(): void {
    if (!this.saveStore) return;
    const data = createSaveData(this.level, this.hero, this.totalScore, this.totalKills, this.maxCombo);
    this.saveStore.save(data);
  }

  /** Charge la sauvegarde */
  load(): void {
    if (!this.saveStore) return;
    const data = this.saveStore.load();
    if (!data) return;
    this.level = data.level;
    this.hero = data.hero;
    this.totalScore = data.totalScore;
    this.totalKills = data.totalKills;
    this.maxCombo = data.maxCombo;
    this.phase = 'story';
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
      save: this.saveStore ? this.saveStore.load() : null,
    };
  }
}
