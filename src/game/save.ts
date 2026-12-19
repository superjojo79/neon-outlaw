/**
 * Sauvegarde — localStorage (ou mémoire pour les tests).
 */

import { UPGRADES, WEAPONS, SKILLS, type HeroProgress, type WeaponId } from './progression';

export interface SaveData {
  version: 3;
  phase: 'story' | 'levelComplete' | 'victory';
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

function cloneHero(hero: HeroProgress): HeroProgress {
  return { ...hero, upgrades: [...hero.upgrades], weapons: [...hero.weapons], skills: { ...hero.skills } };
}

export function cloneSave(data: SaveData): SaveData {
  return { ...data, hero: cloneHero(data.hero) };
}

export interface SaveStore {
  load(): SaveData | null;
  save(data: SaveData): boolean;
  clear(): void;
}

export class MemorySaveStore implements SaveStore {
  private data: SaveData | null = null;

  load(): SaveData | null {
      return this.data ? cloneSave(this.data) : null;
  }

  save(data: SaveData): boolean {
    this.data = cloneSave(data);
    return true;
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
      if (!raw || raw.length > 16384) return null;
      const parsed: unknown = JSON.parse(raw);
      const valid = validateSaveData(parsed);
      if (!valid) this.clear();
      return valid;
    } catch {
      return null;
    }
  }

  save(data: SaveData): boolean {
    try {
      localStorage.setItem(this.key, JSON.stringify(data));
      return true;
    } catch {
      return false;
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

export function createSaveData(level: number, hero: HeroProgress, totalScore: number, totalKills: number, maxCombo: number, phase: SaveData['phase'] = 'story'): SaveData {
  return {
    version: 3,
    phase,
    level,
    hero: cloneHero(hero),
    totalScore,
    totalKills,
    maxCombo,
    timestamp: Date.now(),
  };
}

/** Validate current saves and migrate v1 and v2 saves. */
export function validateSaveData(value: unknown): SaveData | null {
  if (!value || typeof value !== 'object') return null;
  const d = value as Record<string, unknown>;
  if (d.version !== undefined && d.version !== 1 && d.version !== 2 && d.version !== 3) return null;
  const h = d.hero as Record<string, unknown> | null;
  const num = (x: unknown) => typeof x === 'number' && Number.isSafeInteger(x) && x >= 0;
  if (!Number.isInteger(d.level) || !num(d.level) || (d.level as number) > 5 ||
      !num(d.totalScore) || !num(d.totalKills) || !num(d.maxCombo) || !num(d.timestamp) ||
      !h || !Number.isInteger(h.level) || !num(h.level) || h.level === 0 || (d.version !== undefined && d.version >= 2 && !num(h.credits)) || !num(h.xp) || !num(h.xpToNext) || h.xpToNext === 0 ||
      !Array.isArray(h.upgrades) || h.upgrades.some((id) => typeof id !== 'string' || !UPGRADES.some(u => u.id === id)) || new Set(h.upgrades).size !== h.upgrades.length ||
      !Number.isInteger(h.xp) || !Number.isInteger(h.xpToNext) || (h.xp as number) >= (h.xpToNext as number) ||
      !num(h.totalScore) || !num(h.totalKills) || !num(h.maxCombo)) return null;
  const phase = d.version !== undefined && d.version >= 2 ? d.phase : 'story';
  if (phase !== 'story' && phase !== 'levelComplete' && phase !== 'victory') return null;
  if (phase === 'victory' && d.level !== 5) return null;
  const weapon = (d.version === 3 ? h.weapon : 'revolver') as WeaponId;
  const weapons = d.version === 3 ? h.weapons : ['revolver'];
  const skillDefaults = { gunslinger: 0, cyber: 0, deadeye: 0 };
  const skills = d.version === 3 ? h.skills : skillDefaults;
  if (!WEAPONS.some(w => w.id === weapon) || !Array.isArray(weapons) || weapons.length > WEAPONS.length || !weapons.includes('revolver') ||
      weapons.some(id => typeof id !== 'string' || !WEAPONS.some(w => w.id === id)) || new Set(weapons).size !== weapons.length || !weapons.includes(weapon) ||
      !skills || typeof skills !== 'object' || Object.keys(skills).length !== SKILLS.length || SKILLS.some(s => !Number.isInteger((skills as Record<string, unknown>)[s.id]) || ((skills as Record<string, number>)[s.id] < 0 || (skills as Record<string, number>)[s.id] > s.maxLevel))) return null;
  return { version: 3, phase, level: d.level as number,
    hero: { level: h.level as number, xp: h.xp as number, xpToNext: h.xpToNext as number,
      credits: num(h.credits) ? h.credits as number : 0, upgrades: [...h.upgrades] as string[],
      weapon, weapons: [...weapons] as WeaponId[], skills: { ...skillDefaults, ...(skills as HeroProgress['skills']) },
      totalScore: h.totalScore as number, totalKills: h.totalKills as number, maxCombo: h.maxCombo as number },
    totalScore: d.totalScore as number, totalKills: d.totalKills as number,
    maxCombo: d.maxCombo as number, timestamp: d.timestamp as number };
}
