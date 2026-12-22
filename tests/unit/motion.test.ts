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

  it('blends walk to run and follows a reversal without flipping on one frame', () => {
    const gait = new GroundGait();
    const pos = { x: 0, y: 0 };
    let frame = 0;
    const advance = (count: number, dy: number) => {
      let pose;
      for (let step = 0; step < count; step++) {
        pos.y += dy;
        pose = gait.sample(2, frame++ / 60, pos, 15, 'vesper', false, 49);
      }
      return pose!;
    };
    expect(advance(35, 1).run).toBe(0);
    const accelerating = advance(1, 3.5);
    expect(accelerating.run).toBeGreaterThan(0);
    expect(accelerating.run).toBeLessThan(.25);
    expect(advance(50, 3.5).run).toBeGreaterThan(.95);
    expect(advance(1, -3.5).forward).toBeGreaterThan(0);
    expect(advance(20, -3.5).forward).toBeLessThan(-.9);
  });

  it('bends crouched knees in opposite directions and returns each shin to its foot', () => {
    const transform = vi.fn();
    const drawImage = vi.fn();
    const ctx = { save: vi.fn(), restore: vi.fn(), translate: vi.fn(), transform, drawImage } as unknown as CanvasRenderingContext2D;
    drawGaitSprite(ctx, {} as HTMLCanvasElement, 0, 40, 0, 0, undefined, false, 1);
    expect(drawImage).toHaveBeenCalledTimes(5);
    const bends = transform.mock.calls.map(([, , shear]) => shear).filter(Boolean);
    expect(bends[0]).toBeLessThan(0);
    expect(bends).toEqual([bends[0], -bends[0], -bends[0], bends[0]]);
  });

  it('draws the selected upper frame before transforming the lower strips', () => {
    const save = vi.fn();
    const restore = vi.fn();
    const translate = vi.fn();
    const transform = vi.fn();
    const drawImage = vi.fn();
    const ctx = { save, restore, translate, transform, drawImage } as unknown as CanvasRenderingContext2D;
    const atlas = {} as HTMLCanvasElement;
    const moving = { lean: 0, stride: 0, run: 0, forward: 0, bob: 0, feet: [{ x: -.04, y: 0, lift: .03 }, { x: .04, y: 0, lift: 0 }] } as const;
    drawGaitSprite(ctx, atlas, 11, 40, 0, 0, moving, true);
    expect(drawImage.mock.calls[0].slice(0, 5)).toEqual([atlas, 720, 480, 240, 174]);
    expect(drawImage.mock.invocationCallOrder[0]).toBeLessThan(transform.mock.invocationCallOrder[0]);
    expect(transform).toHaveBeenCalledTimes(1);
    expect(save).toHaveBeenCalledTimes(2);
    expect(restore).toHaveBeenCalledTimes(2);
  });
});
