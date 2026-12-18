import { describe, expect, it } from 'vitest';
import { Game } from '../../src/game/game';
import { MemorySaveStore } from '../../src/game/save';
import { getAct, getStoryBeat } from '../../src/game/story';

describe('Commandes de campagne', () => {
  it('refuse les transitions et achats hors phase', () => {
    const game = new Game();
    expect(game.load()).toBe(false);
    expect(game.special()).toBe(false);
    game.startLevel();
    game.nextLevel();
    game.applyUpgrade('damage_1');
    game.pause();
    game.resume();
    game.retryLevel();
    expect(game.currentPhase).toBe('menu');
    expect(game.currentHero.upgrades).toEqual([]);
    expect(new Game(new MemorySaveStore()).continueGame()).toBe(false);
  });

  it('fige les déplacements et les tirs spéciaux pendant une pause', () => {
    const game = new Game();
    game.start();
    game.startLevel();
    game.moveHeroTo(200, 400);
    game.moveHero(10, -5);
    game.pause();
    game.start();
    game.moveHeroTo(100, 100);
    game.moveHero(10, 5);
    game.followTarget(80, 90, 1);
    expect(game.special()).toBe(false);
    expect(game.currentWorld?.heroEntity.pos).toEqual({ x: 210, y: 395 });
    expect(game.currentPhase).toBe('paused');
  });

  it('rejoue le niveau perdu sans créditer les gains de la tentative', () => {
    const store = new MemorySaveStore();
    const game = new Game(store);
    game.start();
    game.startLevel();
    const world = game.currentWorld!;
    world.state.credits = 200;
    world.state.score = 950;
    world.heroEntity.hp = 0;
    game.update(1 / 60);
    expect(game.currentPhase).toBe('gameOver');
    expect(store.load()?.totalScore).toBe(0);
    expect(store.load()?.hero.credits).toBe(0);
    game.retryLevel();
    game.startLevel();
    expect(game.currentWorld?.heroHp).toBe(100);
    expect(game.currentPhase).toBe('playing');
  });

  it('associe chaque niveau à un acte et à un récit', () => {
    const game = new Game();
    for (let i = 0; i < game.levelCount; i++) {
      expect(getAct(i)).toBe(Math.floor(i / 2) + 1);
      expect(getStoryBeat(i).text.length).toBeGreaterThan(30);
    }
    expect(() => getStoryBeat(game.levelCount)).toThrow();
  });
});
