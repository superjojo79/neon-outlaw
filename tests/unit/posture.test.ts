import { describe, expect, it } from 'vitest';
import { localGrip, Postures } from '../../src/render/posture';

describe('upper body and fabric', () => {
  function run(rate: number) {
    const poses = new Postures();
    const sample = (time: number, x: number, reduced = false) =>
      poses.sample(3, time, { x, y: 200 }, 20, { x: 230, y: 320 }, reduced, false);
    for (let i = 0; i < rate; i++) sample(i / rate, i * 120 / rate);
    return { poses, sample, end: sample(1, 120)! };
  }

  it('lets fabric lag behind a turn and settle independently of rendering frequency', () => {
    for (const rate of [30, 60, 120]) {
      const { end, sample } = run(rate);
      expect(end.cloth.x).toBeCloseTo(-1, 3);
      expect(sample(1 + 1 / rate, 120 - 120 / rate)!.cloth.x).toBeLessThan(0);
      for (let i = 2; i <= rate; i++) sample(1 + i / rate, 120 - 120 * i / rate);
      expect(sample(2, 0)!.cloth.x).toBeGreaterThan(.98);
      for (let i = 1; i <= rate; i++) sample(2 + i / rate, 0);
      expect(sample(3, 0)!.cloth.x).toBeCloseTo(0, 3);
    }
  });

  it('freezes during pause and clears momentum after jumps, removal and reduced motion', () => {
    const { end, sample, poses } = run(60);
    expect(sample(1, 120)).toEqual(end);
    expect(sample(1.01, 120, true)).toBeUndefined();
    expect(sample(1.02, 130)!.cloth.x).toBe(0);
    sample(1.05, 140);
    expect(sample(1.06, 290)!.cloth.x).toBe(0);
    sample(1.1, 280);
    poses.retain(new Set());
    expect(sample(1.11, 265)!.cloth.x).toBe(0);
  });

  it('keeps hands locked on both grips through rotation, lean and recoil', () => {
    for (const grip of [{ x: 10, y: -16 }, { x: -7, y: -17 }]) {
      for (const angle of [-.08, 0, .08]) {
        const p = localGrip(grip, 19, angle, .045, .92)!;
        const x = p.x + (p.y - 19) * .045;
        const y = (p.y - 19) * .92;
        expect(x * Math.cos(angle) - y * Math.sin(angle)).toBeCloseTo(grip.x, 8);
        expect(x * Math.sin(angle) + y * Math.cos(angle) + 19).toBeCloseTo(grip.y, 8);
      }
    }
  });
});
