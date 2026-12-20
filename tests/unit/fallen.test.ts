import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import type { Entity, GameEvent, GameState } from '../../src/core/types';
import { Fallen } from '../../src/render/fallen';

function kill(id: number, x = 170, enemyType = 'robot', phase = 1): GameEvent {
  return { type: 'kill', pos: { x, y: 450 }, data: { id, enemyType, phase, radius: 12 } };
}

function frame(time: number, events: GameEvent[] = [], entities: Entity[] = []): GameState {
  return { time, events, entities } as GameState;
}

function canvas() {
  const sprite = vi.fn();
  const rotate = vi.fn();
  const translate = vi.fn();
  const opacity: number[] = [];
  const ctx = {
    globalAlpha: 1,
    save: vi.fn(),
    restore: vi.fn(function (this: CanvasRenderingContext2D) { this.globalAlpha = 1; }),
    translate,
    scale: vi.fn(),
    rotate,
    beginPath: vi.fn(),
    ellipse: vi.fn(),
    fill: vi.fn(),
    drawImage: (...args: unknown[]) => {
      opacity.push(ctx.globalAlpha);
      sprite(...args);
    },
  };
  return { ctx: ctx as unknown as CanvasRenderingContext2D, sprite, rotate, translate, opacity };
}

describe('fallen enemies', () => {
  beforeAll(() => {
    vi.stubGlobal('Image', class {
      naturalWidth = 1600;
      naturalHeight = 1600;
      src = '';
    });
  });
  afterAll(() => vi.unstubAllGlobals());

  it('starts on the projected ground and settles into a horizontal pose', () => {
    const fallen = new Fallen();
    fallen.ingest(frame(5, [kill(1)]));
    const { ctx, rotate, translate } = canvas();
    fallen.render(ctx, frame(5), false, 0);
    fallen.render(ctx, frame(6), false, 0);
    expect(rotate.mock.calls[0][0]).toBe(0);
    expect(rotate.mock.calls[1][0]).toBeGreaterThan(1.4);
    expect(translate.mock.calls[0][1] + .465 * 40).toBeCloseTo(450 + 1.6 * 12);
    expect(translate.mock.calls[1][1]).toBeGreaterThan(translate.mock.calls[0][1]);
  });

  it('waits for the Duel impact and renders the landed pose immediately with reduced motion', () => {
    const fallen = new Fallen();
    const hero = { kind: 'hero', pos: { x: 200, y: 600 }, radius: 12 } as Entity;
    fallen.ingest(frame(5, [
      { type: 'critical', pos: { x: 170, y: 450 }, data: { id: 1 } },
      kill(1),
    ], [hero]));
    const { ctx, rotate } = canvas();
    fallen.render(ctx, frame(5.04), false, 0);
    fallen.render(ctx, frame(5.2), false, 0);
    fallen.render(ctx, frame(5), true, 0);
    expect(rotate.mock.calls[0][0]).toBe(0);
    expect(rotate.mock.calls[1][0]).toBeGreaterThan(0);
    expect(rotate.mock.calls[2][0]).toBeGreaterThan(rotate.mock.calls[1][0]);
  });

  it('draws four distinct grounded bandit poses and holds the last one', () => {
    const fallen = new Fallen();
    fallen.ingest(frame(5, [kill(1, 150, 'bandit')]));
    const { ctx, sprite } = canvas();
    for (const time of [5, 5.13, 5.26, 5.4, 6.7, 7.5]) fallen.render(ctx, frame(time), false, 0);
    expect(sprite.mock.calls.map(args => args[1])).toEqual([0, 400, 800, 1200, 1200]);
  });

  it('uses the defeated boss phase and fades during a terminal freeze', () => {
    const fallen = new Fallen();
    fallen.ingest(frame(5, [kill(1, 200, 'boss', 3)]));
    const { ctx, opacity, sprite } = canvas();
    fallen.render(ctx, frame(5), false, 2.15);
    expect(opacity[0]).toBeCloseTo(.5);
    expect(sprite.mock.calls[0].slice(1, 5)).toEqual([1200, 1200, 400, 400]);
    fallen.render(ctx, frame(5), false, 2.4);
    expect(sprite).toHaveBeenCalledTimes(1);
  });

  it('starts the ricochet target falling after the direct target', () => {
    const fallen = new Fallen();
    const hero = { kind: 'hero', pos: { x: 200, y: 600 }, radius: 12 } as Entity;
    fallen.ingest(frame(5, [
      { type: 'critical', pos: { x: 170, y: 450 }, data: { id: 1 } },
      kill(1),
      { type: 'ricochet', pos: { x: 170, y: 450 }, data: { to: { x: 220, y: 450 } } },
      kill(3, 220),
    ], [hero]));
    const { ctx, rotate } = canvas();
    fallen.render(ctx, frame(5.09), false, 0);
    expect(rotate.mock.calls[0][0]).toBeGreaterThan(0);
    expect(rotate.mock.calls[1][0]).toBe(0);
    fallen.render(ctx, frame(5.2), false, 0);
    expect(rotate.mock.calls[3][0]).toBeGreaterThan(0);
  });

  it('bounds the number of bodies and clears them when reset', () => {
    const fallen = new Fallen();
    fallen.ingest(frame(5, Array.from({ length: 60 }, (_, i) => kill(i, i))));
    const { ctx, sprite, translate } = canvas();
    fallen.render(ctx, frame(5), false, 0);
    expect(sprite).toHaveBeenCalledTimes(32);
    expect(translate.mock.calls[0][0]).toBe(28);
    fallen.reset();
    fallen.render(ctx, frame(5), false, 0);
    expect(sprite).toHaveBeenCalledTimes(32);
  });
});
