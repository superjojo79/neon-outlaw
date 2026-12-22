import { approachLane, separateGroup } from '../../src/core/spacing';
import { Perspective } from '../../src/core/perspective';
import { describe, expect, it } from 'vitest';
import { distance } from '../../src/core/collision';
import { moveGround } from '../../src/core/tactics';
import type { Enemy, Entity, Hero } from '../../src/core/types';
import { readCoverPose } from '../../src/render/coverPose';

const dt = 1 / 60;
const width = 400;
const hero: Hero = {
  id: 1, kind: 'hero', pos: { x: 200, y: 640 }, vel: { x: 0, y: 0 },
  radius: 16, hp: 100, maxHp: 100, data: {},
  speed: 100, damage: 5, fireRate: 1, volley: 1, armor: 0,
};

function enemy(overrides: Partial<Enemy> = {}): Enemy {
  return {
    id: 2, kind: 'enemy', enemyType: 'bandit', pos: { x: 200, y: 100 }, vel: { x: 0, y: 85 },
    radius: 16, hp: 30, maxHp: 30, data: {}, speed: 85, score: 100, xp: 50, ...overrides,
  };
}

function crate(): Entity {
  return {
    id: 4, kind: 'cover', pos: { x: 200, y: 220 }, vel: { x: 0, y: 0 },
    radius: 23, hp: 45, maxHp: 45, data: {},
  };
}

describe('ground tactics', () => {
  it('lowers while approaching, moves low on both sides, and stands before the shot', () => {
    for (const [heroX, side] of [[180, 1], [220, -1]] as const) {
      const bandit = enemy();
      const obstacle = crate();
      const target = { ...hero, pos: { ...hero.pos, x: heroX } };
      const samples = [];
      for (let frame = 0; frame < 250; frame++) {
        moveGround(bandit, [bandit], [obstacle], target, width, dt);
        const pose = readCoverPose(bandit);
        samples.push({ ...pose, x: bandit.pos.x });
        if (pose.phase === 'fire') break;
      }
      const approach = samples.filter(sample => sample.phase === 'approach');
      const shelter = samples.filter(sample => sample.phase === 'shelter');
      const peek = samples.filter(sample => sample.phase === 'peek');
      expect(approach[0]?.crouch).toBe(0);
      expect(approach.at(-1)?.crouch).toBeGreaterThan(0.5);
      expect(shelter.at(-1)?.crouch).toBe(1);
      expect(peek[0]?.side).toBe(side);
      expect(peek.some(sample => sample.crouch > 0.9 && (sample.x - obstacle.pos.x) * side > 15)).toBe(true);
      expect(peek.at(-1)?.crouch).toBe(0);
      expect(samples.at(-1)).toMatchObject({ phase: 'fire', crouch: 0, side });
      for (let i = 1; i < samples.length; i++) {
        expect(Math.abs(samples[i]!.crouch - samples[i - 1]!.crouch)).toBeLessThan(0.16);
      }
    }
  });

  it('steers a rider around an obstacle with continuous, acceleration-limited movement', () => {
    const rider = enemy({ enemyType: 'rider' });
    const obstacle = crate();
    for (let frame = 0; frame < 300; frame++) {
      const previousX = rider.pos.x;
      const previousVelocity = rider.vel.x;
      moveGround(rider, [rider], [obstacle], hero, width, dt);
      expect(Math.abs(rider.vel.x - previousVelocity)).toBeLessThanOrEqual(360 * dt + 1e-8);
      expect(Math.abs(rider.pos.x - previousX)).toBeLessThanOrEqual(rider.speed * 1.45 * dt + 1e-8);
      expect(distance(rider.pos, obstacle.pos)).toBeGreaterThan(rider.radius + obstacle.radius);
    }
    expect(rider.pos.y).toBeGreaterThan(obstacle.pos.y + obstacle.radius + rider.radius);
  });

  it('reserves one cover per living enemy and releases it after a pause and a clear shot', () => {
    const first = enemy({ data: { fireIn: 2 } });
    const second = enemy({ id: 3, pos: { x: 225, y: 100 } });
    const obstacle = crate();
    const enemies = [first, second];
    let shelteredFrames = 0;
    let stationaryFrames = 0;
    let emerged = false;
    for (let frame = 0; frame < 310; frame++) {
      moveGround(first, enemies, [obstacle], hero, width, dt);
      moveGround(second, enemies, [obstacle], hero, width, dt);
      if (first.data.coverId === obstacle.id) expect(second.data.coverId).toBeUndefined();
      if (first.data.sheltered) {
        shelteredFrames++;
        if (first.vel.x === 0 && first.vel.y === 0) stationaryFrames++;
      } else if (shelteredFrames > 0 && first.data.coverId === obstacle.id) {
        emerged = true;
        expect(Math.abs(first.pos.x - obstacle.pos.x)).toBeGreaterThan(obstacle.radius);
        expect(first.data.fireIn).toBeLessThanOrEqual(0.25);
      }
    }
    expect(stationaryFrames).toBeGreaterThan(20);
    expect(shelteredFrames).toBeLessThan(170);
    expect(emerged).toBe(true);
    expect(first.data.coverId).toBeUndefined();
    expect(first.pos.y).toBeGreaterThan(obstacle.pos.y);
  });

  it('resumes movement as soon as its shelter is destroyed', () => {
    const bandit = enemy();
    const obstacle = crate();
    for (let frame = 0; frame < 120 && !bandit.data.sheltered; frame++) {
      moveGround(bandit, [bandit], [obstacle], hero, width, dt);
    }
    expect(bandit.data.sheltered).toBe(true);
    const y = bandit.pos.y;
    obstacle.hp = 0;
    moveGround(bandit, [bandit], [obstacle], hero, width, dt);
    expect(bandit.data.coverId).toBeUndefined();
    expect(bandit.data.sheltered).toBe(false);
    expect(bandit.pos.y).toBeGreaterThan(y);
  });

  it('leaves aiming snipers and speed-zero enemies in place', () => {
    const sniper = enemy({ enemyType: 'sniper', data: { telegraph: 0.6 } });
    const immobile = enemy({ id: 3, speed: 0 });
    for (const actor of [sniper, immobile]) {
      moveGround(actor, [sniper, immobile], [crate()], hero, width, dt);
      expect(actor.pos).toEqual({ x: 200, y: 100 });
    }
  });
});

describe('group spacing', () => {
  const rails = new Perspective(1);
  it('chooses a free lane behind recent arrivals', () => {
    const lead = enemy({ pos: { x: 200, y: 10 } });
    expect(Math.abs(approachLane(200, 16, [lead], width) - 200)).toBeGreaterThan(80);
    expect(approachLane(200, 16, [], width)).toBe(200);
  });

  it('separates identical silhouettes without jumps and keeps locked aim steady', () => {
    const left = enemy();
    const right = enemy({ id: 3 });
    const group = [left, right];
    for (let i = 0; i < 80; i++) {
      const before = left.pos.x;
      separateGroup(group, [], rails, width, dt);
      expect(Math.abs(left.pos.x - before)).toBeLessThan(2);
    }
    expect(rails.project(right.pos).x - rails.project(left.pos).x).toBeGreaterThan(22);
    const locked = enemy({ enemyType: 'sniper', data: { telegraph: .3 } });
    separateGroup([locked, enemy({ id: 4 })], [], rails, width, dt);
    expect(locked.pos.x).toBe(200);
  });
});
