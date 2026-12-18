/**
 * Sauvegarde — localStorage (ou mémoire pour les tests).
 */

import type { HeroProgress } from './progression';

export interface SaveData {
  /** Niveau actuel */
  level: number;
  /** Progression du héros */
  hero: HeroProgress;
  /** Score total */
  totalScore: number;
  /** Kills total */
  totalKills: number;
  /** Combo max */
  maxCombo: number;
  /** Timestamp */
  timestamp: number;
}

export interface SaveStore {
  load(): SaveData | null;
  save(data: SaveData): void;
  clear(): void;
}

export class MemorySaveStore implements SaveStore {
  private data: SaveData | null = null;

  load(): SaveData | null {
    return this.data;
  }

  save(data: SaveData): void {
    this.data = { ...data };
  }

  clear(): void {
    this.data = null;
  }
}

export class LocalStorageSaveStore implements SaveStore {
  private key: string;

  constructor(key: string = 'neon-outlaw-save') {
    this.key = key;
  }

  load(): SaveData | null {
    try {
      const raw = localStorage.getItem(this.key);
      if (!raw) return null;
      return JSON.parse(raw) as SaveData;
    } catch {
      return null;
    }
  }

  save(data: SaveData): void {
    try {
      localStorage.setItem(this.key, JSON.stringify(data));
    } catch {
      // Ignore
    }
  }

  clear(): void {
    try {
      localStorage.removeItem(this.key);
    } catch {
      // Ignore
    }
  }
}

export function createSaveData(level: number, hero: HeroProgress, totalScore: number, totalKills: number, maxCombo: number): SaveData {
  return {
    level,
    hero,
    totalScore,
    totalKills,
    maxCombo,
    timestamp: Date.now(),
  };
}
