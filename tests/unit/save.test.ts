import { describe, it, expect, vi } from 'vitest';
import { validateSaveData, LocalStorageSaveStore, createSaveData } from '../../src/game/save';
import { createHeroProgress } from '../../src/game/progression';

describe('versioned campaign saves', () => {
  const memoryStorage = () => {
    const data = new Map<string, string>();
    vi.stubGlobal('localStorage', { getItem: (k: string) => data.get(k) ?? null, setItem: (k: string, v: string) => data.set(k, v), removeItem: (k: string) => data.delete(k) });
  };
  it('creates v3 data with detached hero state', () => {
    const hero = createHeroProgress(); hero.credits = 55;
    const save = createSaveData(2, hero, 12, 3, 2);
    expect(save.version).toBe(3); expect(save.hero.credits).toBe(55);
    hero.credits = 0; expect(save.hero.credits).toBe(55);
  });
  it('migrates valid v1 data and defaults credits to zero', () => {
    memoryStorage();
    const hero = createHeroProgress() as unknown as Record<string, unknown>; delete hero.credits;
    localStorage.setItem('save-test', JSON.stringify({ level: 1, hero, totalScore: 0, totalKills: 0, maxCombo: 0, timestamp: 1 }));
    const save = new LocalStorageSaveStore('save-test').load();
    expect(save?.version).toBe(3); expect(save?.hero.credits).toBe(0);
  });
  it('preserves v2 campaign progress and initializes the arsenal', () => {
    const saved = createSaveData(3, createHeroProgress(), 540, 10, 4, 'levelComplete');
    const hero: Partial<typeof saved.hero> = { ...saved.hero, credits: 220 };
    delete hero.weapons;
    delete hero.weapon;
    delete hero.skills;
    expect(validateSaveData({ ...saved, version: 2, hero })).toEqual({
      ...saved, hero: { ...saved.hero, credits: 220 },
    });
  });
  it('rejects broken v3 loadouts and ranks', () => {
    const saved = createSaveData(0, createHeroProgress(), 0, 0, 0);
    for (const patch of [
      { weapon: 'dual' }, { weapons: ['revolver', 'revolver'] }, { weapons: ['revolver', 'unknown'] },
      { weapon: 'dual', weapons: ['dual'] }, { skills: null },
      ...[-1, 0.5, 4].map(deadeye => ({ skills: { ...saved.hero.skills, deadeye } })),
    ]) {
      expect(validateSaveData({ ...saved, hero: { ...saved.hero, ...patch } })).toBeNull();
    }
  });
  it('clears malformed and unsupported saves', () => {
    memoryStorage();
    const store = new LocalStorageSaveStore('save-test');
    localStorage.setItem('save-test', '{bad'); expect(store.load()).toBeNull();
    localStorage.setItem('save-test', JSON.stringify({ version: 99 })); expect(store.load()).toBeNull();
    expect(localStorage.getItem('save-test')).toBeNull();
  });
  it('rejects unknown or duplicate upgrade ids and fractional XP thresholds', () => {
    memoryStorage();
    const store = new LocalStorageSaveStore('save-test');
    const hero = createHeroProgress();
    const base = { version: 2, phase: 'story', level: 0, hero, totalScore: 0, totalKills: 0, maxCombo: 0, timestamp: 1 };
    for (const upgrades of [['mystery'], ['damage_1', 'damage_1']]) {
      localStorage.setItem('save-test', JSON.stringify({ ...base, hero: { ...hero, upgrades } }));
      expect(store.load()).toBeNull();
    }
    localStorage.setItem('save-test', JSON.stringify({ ...base, hero: { ...hero, xpToNext: 100.5 } }));
    expect(store.load()).toBeNull();
  });
});
