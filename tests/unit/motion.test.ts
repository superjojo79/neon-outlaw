import { describe, expect, it, vi } from 'vitest';
import { drawGaitSprite, GroundGait } from '../../src/render/motion';

describe('ground gait', () => {
  it('alternates contacts after moving and always keeps a supporting foot', () => {
    const gait = new GroundGait();
    const contacts: number[] = [];
    for (let frame = 0; frame < 110; frame++) {
      const pose = gait.sample(1, frame / 60, { x: 2 * frame, y: 0 }, 12, 'vesper');
      if (!pose) continue;
      expect(Math.min(pose.feet[0].lift, pose.feet[1].lift)).toBe(0);
      if (pose.contact && contacts.at(-1) !== pose.contact.side) contacts.push(pose.contact.side);
    }
    expect(contacts.length).toBeGreaterThan(5);
    expect(contacts.slice(0, 4)).toEqual([1, -1, 1, -1]);
  });

  it('settles when a moving actor stops and restarts smoothly', () => {
    const gait = new GroundGait();
    const pos = { x: 0, y: 0 };
    for (let frame = 0; frame < 30; frame++) {
      pos.y = frame * 2;
      gait.sample(2, frame / 60, pos, 16, 'robot');
    }
    expect(gait.sample(2, .5, pos, 16, 'robot')).toBeDefined();
    for (let frame = 31; frame <= 65; frame++) {
      gait.sample(2, frame / 60, pos, 16, 'robot');
    }
    expect(gait.sample(2, 1.1, pos, 16, 'robot')).toBeUndefined();
    const resumed = gait.sample(2, 1.12, { x: 0, y: pos.y + 2 }, 16, 'robot');
    expect(resumed).toBeDefined();
    expect(Math.max(...resumed!.feet.map(({ lift }) => lift))).toBeLessThan(.02);
  });

  it('skips airborne actors and clears history for disabled motion and removed actors', () => {
    const gait = new GroundGait();
    const start = { x: 0, y: 0 };
    const end = { x: 6, y: 0 };
    expect(gait.sample(2, 0, start, 10, 'drone')).toBeUndefined();
    expect(gait.sample(2, .03, end, 10, 'drone')).toBeUndefined();
    gait.sample(3, 0, start, 10, 'vesper');
    expect(gait.sample(3, .03, end, 10, 'vesper')).toBeDefined();
    expect(gait.sample(3, .04, end, 10, 'vesper', true)).toBeUndefined();
    expect(gait.sample(3, .05, end, 10, 'vesper')).toBeUndefined();
    expect(gait.sample(3, .08, start, 10, 'vesper')).toBeDefined();
    gait.retain(new Set());
    expect(gait.sample(3, .1, end, 10, 'vesper')).toBeUndefined();
  });

  it('draws the selected upper frame before transforming the lower strips', () => {
    const save = vi.fn();
    const restore = vi.fn();
    const translate = vi.fn();
    const transform = vi.fn();
    const drawImage = vi.fn();
    const ctx = { save, restore, translate, transform, drawImage } as unknown as CanvasRenderingContext2D;
    const atlas = {} as HTMLCanvasElement;
    const moving = { lean: 0, stride: 0, feet: [{ x: -.04, y: 0, lift: .03 }, { x: .04, y: 0, lift: 0 }] } as const;
    drawGaitSprite(ctx, atlas, 11, 40, 0, 0, moving, true);
    expect(drawImage.mock.calls[0].slice(0, 5)).toEqual([atlas, 720, 480, 240, 174]);
    expect(drawImage.mock.invocationCallOrder[0]).toBeLessThan(transform.mock.invocationCallOrder[0]);
    expect(transform).toHaveBeenCalledTimes(1);
    expect(save).toHaveBeenCalledTimes(2);
    expect(restore).toHaveBeenCalledTimes(2);
  });
});
