import { describe, expect, it } from 'vitest';
import { Tension } from '../../src/audio/tension';

describe('Tension', () => {
  it('monte aussitôt au palier demandé', () => {
    const tension = new Tension();
    expect(tension.update(2, 0)).toBe(0);
    expect(tension.update(3, .1)).toBe(1);
    expect(tension.update(5, .2)).toBe(2);
    tension.reset();
    expect(tension.update(6, .3)).toBe(2);
  });

  it('redescend palier par palier après quatre secondes de calme', () => {
    const tension = new Tension();
    tension.update(5, 0);
    tension.update(0, 1);
    expect(tension.update(0, 4.9)).toBe(2);
    expect(tension.update(0, 5)).toBe(1);
    tension.update(0, 5.1);
    expect(tension.update(0, 9)).toBe(1);
    expect(tension.update(0, 9.1)).toBe(0);
  });

  it('repousse la descente si la pression revient', () => {
    const tension = new Tension();
    tension.update(3, 0);
    tension.update(1, 1);
    tension.update(2, 3);
    tension.update(1, 4);
    expect(tension.update(1, 7.9)).toBe(1);
    expect(tension.update(1, 8)).toBe(0);
  });
});
