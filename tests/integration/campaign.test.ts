import { describe, expect, it } from 'vitest';
import { Game } from '../../src/game/game';
import { createHeroProgress } from '../../src/game/progression';
import { LocalStorageSaveStore, MemorySaveStore, createSaveData } from '../../src/game/save';

function finishCurrentLevel(game: Game, rewardXp = 500, rewardCredits = 400) {
  game.startLevel();
  if (game.currentHero.upgrades.includes('damage_1')) expect(game.currentWorld!.heroDamage).toBe(17);
  const state = game.currentWorld!.state;
  state.phase = 'levelComplete';
  state.earnedXp = rewardXp;
  state.credits = rewardCredits;
  state.score = 1000;
  state.kills = 10;
  state.maxCombo = 4;
  game.update(0);
}

describe('offline campaign lifecycle', () => {
  it('carries rewards, purchases, score and ownership through every level to victory', () => {
    const store = new MemorySaveStore();
    const game = new Game(store);
    game.newGame();
    for (let level = 0; level < game.levelCount; level++) {
      finishCurrentLevel(game);
      expect(game.currentPhase).toBe('levelComplete');
      if (level === 0) {
        // Leveling XP is retained while upgrade costs are paid in credits.
        const xp = game.currentHero.xp;
        game.applyUpgrade('damage_1');
        expect(game.currentHero.credits).toBe(300);
        expect(game.currentHero.xp).toBe(xp);
      }
      game.nextLevel();
    }
    expect(game.currentPhase).toBe('victory');
    expect(store.load()?.level).toBe(game.levelCount - 1);
    expect(game.currentHero.totalScore).toBe(6000);
    expect(game.currentHero.upgrades).toContain('damage_1');
  });

  it('restores a saved campaign in a fresh Game and exposes Continue in the menu snapshot', () => {
    const progress = createHeroProgress();
    progress.credits = 240; progress.xp = 80; progress.upgrades = ['damage_1'];
    const store = new MemorySaveStore();
    store.save(createSaveData(3, progress, 900, 12, 6));
    const fresh = new Game(store);
    expect(fresh.snapshot().save?.level).toBe(3);
    expect(fresh.continueGame()).toBe(true);
    expect(fresh.currentLevel).toBe(3);
    expect(fresh.currentHero.credits).toBe(240);
    expect(fresh.currentHero.xp).toBe(80);
    fresh.startLevel();
    expect(fresh.currentWorld!.heroDamage).toBe(17);
  });

  it('continues a purchase after a localStorage reload in a fresh Game instance', () => {
    const data = new Map<string, string>();
    globalThis.localStorage = {
      getItem: key => data.get(key) ?? null,
      setItem: (key, value) => { data.set(key, value); },
      removeItem: key => { data.delete(key); },
      clear: () => data.clear(), key: index => [...data.keys()][index] ?? null,
      get length() { return data.size; },
    } as Storage;
    const store1 = new LocalStorageSaveStore('campaign-reload');
    const first = new Game(store1);
    first.newGame(); finishCurrentLevel(first, 200, 150);
    first.applyUpgrade('damage_1');
    const second = new Game(new LocalStorageSaveStore('campaign-reload'));
    expect(second.snapshot().save?.hero.upgrades).toEqual(['damage_1']);
    expect(second.continueGame()).toBe(true);
    expect(second.currentHero.credits).toBe(50);
    expect(second.currentHero.upgrades).toEqual(['damage_1']);
  });

  it('unlocks and equips weapons, trains skills between missions, and charges once', () => {
    const store = new MemorySaveStore(); const game = new Game(store); game.newGame();
    // Workshop is available before mission one; grants here emulate retained campaign earnings.
    game.currentHero.credits = 250;
    expect(game.buyWeapon('dual')).toBe(true);
    expect(game.currentHero.weapon).toBe('revolver');
    expect(game.currentHero.credits).toBe(160);
    expect(() => game.buyWeapon('dual')).toThrow('Weapon already owned: dual');
    expect(game.equipWeapon('dual')).toBe(true);
    expect(game.trainSkill('gunslinger')).toBe(true);
    expect(game.currentHero.credits).toBe(110);
    const restored = new Game(store); expect(restored.continueGame()).toBe(true);
    expect(restored.currentHero.weapon).toBe('dual');
    expect(restored.currentHero.skills.gunslinger).toBe(1);
    expect(restored.currentHero.credits).toBe(110);
  });

  it('restores a completed-level shop checkpoint without awarding level rewards twice', () => {
    const store = new MemorySaveStore();
    const first = new Game(store); first.newGame(); finishCurrentLevel(first, 200, 300);
    const earned = first.currentHero.xp; const credits = first.currentHero.credits;
    const restored = new Game(store);
    expect(restored.continueGame()).toBe(true);
    expect(restored.currentPhase).toBe('levelComplete');
    expect(restored.currentHero.xp).toBe(earned);
    expect(restored.currentHero.credits).toBe(credits);
    restored.nextLevel();
    expect(restored.currentPhase).toBe('story');
    expect(store.load()?.level).toBe(1);
  });

  it('new game clears old progress and pause/resume preserves the running world', () => {
    const store = new MemorySaveStore();
    store.save(createSaveData(2, createHeroProgress(), 100, 1, 1));
    const game = new Game(store);
    game.newGame();
    expect(store.load()).toBeNull();
    expect(game.currentLevel).toBe(0);
    game.startLevel();
    const world = game.currentWorld;
    game.pause(); expect(game.currentPhase).toBe('paused');
    game.update(1); expect(world!.state.time).toBe(0);
    game.resume(); expect(game.currentPhase).toBe('playing');
  });
});

it('keeps the most recent checkpoint in memory when the device is full', () => {
  const stale = createSaveData(3, createHeroProgress(), 20, 1, 1);
  const game = new Game({ load: () => stale, save: () => false, clear: () => {} });
  game.newGame();
  finishCurrentLevel(game);
  game.applyUpgrade('damage_1');
  game.returnToMenu();
  expect(game.sessionOnly).toBe(true);
  expect(game.continueGame()).toBe(true);
  expect(game.currentLevel).toBe(0);
  expect(game.currentPhase).toBe('levelComplete');
  expect(game.currentHero.upgrades).toEqual(['damage_1']);
});
