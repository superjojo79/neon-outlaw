import { describe, expect, it } from 'vitest';
import type { Entity } from '../../src/core/types';
import { World } from '../../src/core/world';
import { getLevel } from '../../src/game/levels';
import { roads } from '../../src/render/road';

function foe(x: number, y: number, id = 1): Entity {
  return { id, kind: 'enemy', pos: { x, y }, radius: 16, hp: 1, maxHp: 1, vel: { x: 0, y: 80 }, data: {} };
}

describe('road perspective', () => {
  for (const [level, road] of roads.entries()) {
    it('widens from the painted horizon and round trips touch input, level ' + (level + 1), () => {
      const horizon = road.project({ x: 200, y: 0 });
      expect(horizon.y + 14).toBe([266, 273, 265, 286, 268, 251][level]);
      let width = 0;
      for (let y = 0; y <= 700; y += 10) {
        const span = road.project({ x: 400, y }).x - road.project({ x: 0, y }).x;
        expect(span).toBeGreaterThan(width);
        width = span;
        for (const x of [18, 200, 382]) {
          const point = road.project({ x, y });
          const inverse = road.inverse(point);
          expect(point.y).toBeGreaterThanOrEqual(horizon.y);
          expect(inverse.x).toBeCloseTo(x, 6);
          expect(inverse.y).toBeCloseTo(y, 6);
        }
      }
      expect(width).toBeCloseTo(400);
      expect(road.inverse(road.constrain({ x: -50, y: 5 }, 18)).y).toBeCloseTo(18);
      expect(road.scale(570)).toBeGreaterThan(road.scale(50));
    });
  }

  it('draws far to near and leaves simulation coordinates untouched', () => {
    const state = new World(getLevel(0), 1).state;
    const near = foe(90, 490);
    const far = foe(280, 80, 2);
    state.entities = [near, foe(200, -2, 3), far];
    state.events = [{ type: 'ricochet', pos: far.pos, data: { to: near.pos } }];
    const view = roads[0].frame(state);
    expect(view.entities.map(e => e.id)).toEqual([2, 1]);
    expect(view.events[0].pos).toEqual(view.entities[0].pos);
    expect(view.events[0].data?.to).toEqual(view.entities[1].pos);
    expect(near.pos).toEqual({ x: 90, y: 490 });
    expect(state.entities).toHaveLength(3);
  });

  it('selects the nearest visible Duel target and rejects taps in the sky', () => {
    const first = foe(45, 80);
    const second = foe(120, 80, 2);
    const point = roads[1].project(second.pos);
    expect(roads[1].target([first, second], point)).toBe(second);
    expect(roads[1].target([first, second], { x: point.x, y: 100 })).toBeUndefined();
  });
});

it('keeps actors legible without enlarging projectiles or collision radii', () => {
  const state = new World(getLevel(1), 1).state;
  const distant = foe(200, 0);
  const close = foe(200, 620, 2);
  const bullet: Entity = { ...close, id: 3, kind: 'bullet', radius: 4 };
  state.entities = [distant, close, bullet];
  const [a, b, shot] = roads[1].frame(state).entities;
  expect(a.radius).toBeGreaterThan(9);
  expect(b.radius).toBeGreaterThan(21);
  expect(shot.radius).toBeLessThan(4.1);
  expect(shot.pos).toEqual(b.pos);
  expect(close.radius).toBe(16);
  expect(roads[1].target(state.entities, a.pos)).toBe(distant);
});

it('keeps every pellet on its launch line while Vesper moves on all six roads', () => {
  for (const [level, road] of roads.entries()) {
    for (const weapon of ['dual', 'revolver', 'carbine', 'shotgun'] as const) {
      const world = new World({ ...getLevel(level), cover: [] }, 42);
      world.equip(weapon, {});
      world.moveHeroTo(105, 610);
      world.update(1 / world.heroFireRate);
      const shots = road.frame(world.state).entities.filter(e => e.kind === 'bullet');
      expect(shots).toHaveLength(world.heroVolley);
      if (weapon === 'dual') expect(shots[0].pos.x).toBeLessThan(shots[1].pos.x);
      for (let frame = 1; frame <= 12; frame++) {
        world.moveHeroTo(105 + frame * 4, 610);
        world.update(1 / 60);
        const view = road.frame(world.state);
        for (const shot of shots) {
          const point = view.entities.find(e => e.id === shot.id)!.pos;
          expect(point.x).toBeCloseTo(shot.pos.x + shot.vel.x * frame / 60, 6);
          expect(point.y).toBeCloseTo(shot.pos.y + shot.vel.y * frame / 60, 6);
        }
      }
    }
  }
});
