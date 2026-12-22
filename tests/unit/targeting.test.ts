import { describe, expect, it } from 'vitest';
import type { Flight } from '../../src/core/ballistics';
import type { Enemy, WeaponId } from '../../src/core/types';
import { World } from '../../src/core/world';
import { roads } from '../../src/render/road';

const STEP = 1 / 60;

function setup(...positions: [number, number][]): { world: World; enemies: Enemy[] } {
  const world = new World({ width: 400, height: 700, spawnRate: .0001, totalEnemies: 5, enemySpeed: 0,
    enemyHp: 1e6, enemyDamage: 0, boss: false, roadIndex: 0 });
  positions.forEach(([x, y], i) => world.enemiesList.push({
    id: 1000 + i, kind: 'enemy', pos: { x, y }, vel: { x: 0, y: 0 }, radius: 16, hp: 1e6, maxHp: 1e6,
    enemyType: 'bandit', speed: 0, score: 1, xp: 1, data: { fireIn: 1e6 },
  }));
  return { world, enemies: [...world.enemiesList] };
}

function run(world: World, seconds: number): void {
  for (let i = 0; i < seconds / STEP; i++) world.update(STEP);
}

/** Horizontal screen velocity of the first shot. */
function lateral(world: World): number {
  for (let i = 0; i < 90 && !world.bulletsList.length; i++) world.update(STEP);
  return (world.bulletsList[0].data.flight as Flight).velocity.x;
}

describe('target selection', () => {
  it.each<WeaponId>(['revolver', 'dual', 'shotgun', 'carbine'])('hits only the chosen enemy with the %s', (weapon) => {
    const { world, enemies: [ahead, side] } = setup([200, 430], [70, 480]);
    world.equip(weapon, {});
    expect(world.selectTarget(side.id)).toBe(true);
    run(world, 2);
    expect(side.hp).toBeLessThan(side.maxHp);
    expect(ahead.hp).toBe(ahead.maxHp);
  });

  it('keeps automatic fire until a target is chosen and after it is released', () => {
    const { world, enemies: [ahead, side] } = setup([200, 430], [70, 480]);
    run(world, 1);
    expect(ahead.hp).toBeLessThan(ahead.maxHp);
    world.selectTarget(side.id);
    expect(world.selectTarget(null)).toBe(false);
    run(world, 1);
    expect(side.hp).toBe(side.maxHp);
  });

  it('forgets a dead target and refuses unknown, dead or off-road ones', () => {
    const { world, enemies: [enemy, hidden] } = setup([200, 300], [200, -20]);
    expect(world.selectTarget(42)).toBe(false);
    expect(world.selectTarget(hidden.id)).toBe(false);
    world.selectTarget(enemy.id);
    enemy.hp = 0;
    world.update(STEP);
    expect(world.state.targetId).toBeUndefined();
    expect(world.selectTarget(enemy.id)).toBe(false);
  });

  it('covers the lane while the chosen enemy is behind Vesper', () => {
    const { world, enemies: [ahead, behind] } = setup([200, 300], [330, 680]);
    world.selectTarget(behind.id);
    run(world, 1.5);
    expect(ahead.hp).toBeLessThan(ahead.maxHp);
    expect(world.state.targetId).toBe(behind.id);
  });
});

describe('aiming stick', () => {
  it('separates distant enemies and keeps the choice once released', () => {
    const { world, enemies: [left, middle, right] } = setup([70, 150], [200, 150], [330, 150]);
    for (const [x, enemy] of [[-.3, left], [0, middle], [.3, right]] as const) {
      world.aimToward({ x, y: -1 });
      expect(world.state.targetId).toBe(enemy.id);
      world.aimToward(null);
      expect(world.state.targetId).toBe(enemy.id);
    }
  });

  it('does not flicker between neighbours', () => {
    const { world, enemies: [left] } = setup([180, 200], [220, 200]);
    world.aimToward({ x: -.05, y: -1 });
    expect(world.state.targetId).toBe(left.id);
    world.aimToward({ x: .01, y: -1 });
    expect(world.state.targetId).toBe(left.id);
  });

  it('fires along an empty direction, then returns to automatic aim', () => {
    const { world } = setup();
    world.aimToward({ x: 1, y: -1 });
    expect(world.state.targetId).toBeUndefined();
    expect(lateral(world)).toBeGreaterThan(200);
    const released = setup().world;
    released.aimToward({ x: 1, y: -1 });
    released.aimToward(null);
    expect(lateral(released)).toBeCloseTo(0, 6);
  });

  it('ignores invalid vectors and never fires backwards', () => {
    const { world } = setup([200, 300]);
    world.aimToward({ x: Number.NaN, y: 0 });
    world.aimToward({ x: 0, y: 0 });
    expect(world.state.targetId).toBeUndefined();
    world.aimToward({ x: 1, y: 1 });
    run(world, .5);
    for (const bullet of world.bulletsList) expect((bullet.data.flight as Flight).velocity.y).toBeLessThan(0);
  });

  it('exposes the chosen target to the renderer', () => {
    const { world, enemies: [side] } = setup([70, 400]);
    world.selectTarget(side.id);
    world.update(STEP);
    expect(world.heroEntity.data.aimPoint).toEqual(roads[0].project(side.pos));
    expect(roads[0].frame(world.state).targetId).toBe(side.id);
  });
});
