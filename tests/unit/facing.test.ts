import { describe, expect, it } from 'vitest';
import { headLandmarks } from '../../src/render/facing';

const brim = 24;
const neck = 39;
const neutral = [-1, -.5, 0, .5, 1];

describe('head projection', () => {
  it('keeps the neutral sprite and pins the collar through the turn', () => {
    expect(headLandmarks(0, brim + 3, brim, neck)).toEqual(neutral);
    for (const yaw of [-1, -.5, .5, 1]) {
      expect(headLandmarks(yaw, neck, brim, neck)).toEqual(neutral);
    }
  });

  it('preserves landmark order and mirrors both sides throughout the turn', () => {
    for (let turn = 1; turn <= 16; turn++) {
      for (let row = brim - 3; row <= neck; row++) {
        const right = headLandmarks(turn / 16, row, brim, neck);
        const left = headLandmarks(-turn / 16, row, brim, neck);
        for (let index = 0; index < right.length; index++) {
          expect(right[index]).toBeCloseTo(-left[left.length - 1 - index]!, 10);
          if (index > 0) expect(right[index]).toBeGreaterThan(right[index - 1]!);
        }
      }
    }
  });
});
