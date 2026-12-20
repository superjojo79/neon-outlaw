import { describe, expect, it } from 'vitest';
import * as fc from 'fast-check';
import { World, SPECIAL_COOLDOWN } from '../../src/core/world';
import { getLevel } from '../../src/game/levels';

const STEP = 1 / 60;

describe('World — propriétés sous entrées générées', () => {
  it('conserve les vagues et les tirs quel que soit le découpage en pas entiers', () => {
    fc.assert(fc.property(
      fc.integer(),
      fc.array(fc.integer({ min: 1, max: 45 }), { minLength: 10, maxLength: 70 }),
      (seed, ticks) => {
        const config = getLevel(2);
        const individual = new World(config, seed);
        const grouped = new World(config, seed);
        const eventTypes = (world: World) => world.state.events.map(e => e.type);
        const eventsIndividually: string[] = [];
        const eventsGrouped: string[] = [];
        for (const count of ticks) {
          if (grouped.state.phase === 'playing') {
            grouped.update(count * STEP);
            eventsGrouped.push(...eventTypes(grouped));
          }
          for (let i = 0; i < count && individual.state.phase === 'playing'; i++) {
            individual.update(STEP);
            eventsIndividually.push(...eventTypes(individual));
          }
        }
        expect(grouped.state.phase).toBe(individual.state.phase);
        expect(grouped.state.time).toBeCloseTo(individual.state.time, 6);
        expect(grouped.state.enemiesToSpawn).toBe(individual.state.enemiesToSpawn);
        expect(grouped.state.kills).toBe(individual.state.kills);
        expect(grouped.state.earnedXp).toBe(individual.state.earnedXp);
        expect(grouped.state.credits).toBe(individual.state.credits);
        expect(grouped.heroHp).toBe(individual.heroHp);
        expect(eventsGrouped).toEqual(eventsIndividually);
      },
    ), { numRuns: 45, examples: [[-2147483506, [39, 18, 19, 17, 42, 41, 4, 39, 22, 44, 16, 4]]] });
  });

  it('respecte les limites, la vitesse, les récompenses et les états finaux', () => {
    const action = fc.record({
      x: fc.integer({ min: -300, max: 700 }),
      y: fc.integer({ min: -300, max: 1000 }),
      ticks: fc.integer({ min: 1, max: 16 }),
      special: fc.boolean(),
    });
    fc.assert(fc.property(
      fc.integer({ min: 0, max: 5 }),
      fc.integer(),
      fc.array(action, { minLength: 70, maxLength: 180 }),
      (level, seed, actions) => {
        const config = getLevel(level);
        const world = new World(config, seed);
        for (const { x, y, ticks, special } of actions) {
          const prev = { ...world.state };
          const before = { ...world.heroEntity.pos };
          const ready = world.state.specialCooldown === 0;
          if (special) expect(world.special()).toBe(ready && prev.phase === 'playing');
          world.followTarget(x, y, ticks * STEP);
          world.update(ticks * STEP);
          const hero = world.heroEntity;
          expect(Math.hypot(hero.pos.x - before.x, hero.pos.y - before.y)).toBeLessThanOrEqual(hero.speed * ticks * STEP + 1e-8);
          expect(hero.pos.x).toBeGreaterThanOrEqual(hero.radius);
          expect(hero.pos.x).toBeLessThanOrEqual(config.width - hero.radius);
          expect(hero.pos.y).toBeGreaterThanOrEqual(hero.radius);
          expect(hero.pos.y).toBeLessThanOrEqual(config.height - hero.radius);
          expect(hero.hp).toBeGreaterThanOrEqual(0);
          expect(hero.hp).toBeLessThanOrEqual(hero.maxHp);
          expect(world.state.enemiesToSpawn).toBeLessThanOrEqual(prev.enemiesToSpawn);
          expect(world.state.kills).toBeGreaterThanOrEqual(prev.kills);
          expect(world.state.kills + world.state.enemiesToSpawn).toBeLessThanOrEqual(config.totalEnemies);
          expect(world.state.credits).toBeGreaterThanOrEqual(prev.credits);
          expect(world.state.earnedXp).toBeGreaterThanOrEqual(prev.earnedXp);
          expect(world.state.specialCooldown).toBeGreaterThanOrEqual(0);
          expect(world.state.specialCooldown).toBeLessThanOrEqual(SPECIAL_COOLDOWN);
          if (prev.phase !== 'playing') expect(world.state).toEqual(prev);
        }
      },
    ), { numRuns: 48 });
  });
});
