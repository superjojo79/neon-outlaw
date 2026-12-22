import { describe, expect, it } from 'vitest';
import { clothTransform } from '../../src/render/cloth';

describe('cloth deformation', () => {
  it('keeps the entire attachment line fixed', () => {
    const [a, b, c, d, e, f] = clothTransform(0, 40, 0, 20, { x: 1, y: -1, flutter: 0 }, 10);
    expect([a * 25 + c * 40 + e, b * 25 + d * 40 + f]).toEqual([25, 40]);
  });

  it('moves the tip and keeps the motion proportional between root and tip', () => {
    const [a, b, c, d, e, f] = clothTransform(30, 0, 10, 0, { x: 1, y: 1, flutter: 0 }, 8);
    expect(a * 10 + c * 50 + e).toBeCloseTo(18);
    expect(b * 10 + d * 50 + f).toBeCloseTo(57.2);
    expect(a * 20 + c * 50 + e).toBeCloseTo(24);
  });
});
