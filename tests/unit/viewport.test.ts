import { expect, it } from 'vitest';
import { HERO_SCALE } from '../../src/core/perspective';
import { fitViewport, MAX_FOREGROUND, SCENE_VIEW } from '../../src/core/viewport';
import { World } from '../../src/core/world';
import { getLevel } from '../../src/game/levels';
import { roads } from '../../src/render/road';

it.each([[400, 700], [360, 640], [412, 915], [390, 844], [1080, 2640]])('fills %i × %i at one uniform scale', (width, height) => {
  const { top, bottom } = fitViewport(width, height);
  expect((bottom - top) * width / 400).toBeCloseTo(height);
  expect(top).toBeLessThanOrEqual(0);
  expect(bottom).toBeGreaterThanOrEqual(700);
  expect(bottom).toBeLessThanOrEqual(700 + MAX_FOREGROUND);
});

it('keeps the whole scene for a wide or empty canvas', () => {
  expect(fitViewport(0, 0)).toEqual(SCENE_VIEW);
  expect(fitViewport(800, 700)).toEqual(SCENE_VIEW);
});

it('enlarges Vesper on screen without enlarging her collision circle', () => {
  const world = new World(getLevel(0), 1);
  world.update(1 / 60);
  const { radius, pos } = world.heroEntity;
  const drawn = roads[0].frame(world.state).entities.find(e => e.kind === 'hero')!;
  expect(radius).toBe(18);
  expect(drawn.radius).toBeCloseTo(radius * roads[0].scale(pos.y) * HERO_SCALE);

  // A round passing just outside the original circle, but inside the drawing.
  const center = roads[0].project(pos);
  const contact = radius * roads[0].scale(pos.y) * .65 + 6;
  const shoot = (offset: number): number => {
    const start = { x: center.x + offset, y: center.y - 30 };
    const velocity = { x: 0, y: 3600 };
    world.enemyBulletsList.push({
      id: 900 + offset, kind: 'enemyBullet', radius: 4, hp: 1, maxHp: 1, damage: 5, ttl: 1,
      pos: roads[0].inverse(start), vel: velocity, data: { flight: { origin: start, point: { ...start }, velocity } },
    });
    const before = world.heroHp;
    world.update(1 / 60);
    return before - world.heroHp;
  };
  expect(shoot(contact)).toBe(0);
  expect(shoot(0)).toBe(5);
});
