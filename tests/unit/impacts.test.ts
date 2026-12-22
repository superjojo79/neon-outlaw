import { describe, expect, it, vi } from 'vitest';
import type { GameState } from '../../src/core/types';
import { Impacts } from '../../src/render/impacts';

function state(time: number, events: GameState['events']): GameState {
  return { time, entities: [], score: 0, combo: 0, maxCombo: 0, comboTimer: 0, level: 1,
    enemiesToSpawn: 0, kills: 0, earnedXp: 0, credits: 0, specialCooldown: 0, wave: 0,
    waveCount: 0, duelRemaining: 0, duelDuration: 0, duelCooldownMax: 0, shield: 0,
    maxShield: 0, weapon: 'revolver', duelCooldown: 0, markedIds: [], phase: 'playing', events } as GameState;
}

function context(): CanvasRenderingContext2D {
  return {
    globalAlpha: 1, fillStyle: '', strokeStyle: '', lineWidth: 1,
    beginPath: vi.fn(), ellipse: vi.fn(), fill: vi.fn(), moveTo: vi.fn(), lineTo: vi.fn(), stroke: vi.fn(),
  } as unknown as CanvasRenderingContext2D;
}

describe('Impacts', () => {
  it('draws a flash and material particles once, then lets the effect expire', () => {
    const impacts = new Impacts();
    const ctx = context();
    const events: GameState['events'] = [{ type: 'impact', pos: { x: 50, y: 30 }, data: {
      direction: { x: 1, y: 0 }, enemyType: 'robot', radius: 12, damage: 8,
    } }];
    impacts.ingest(state(1, events));
    impacts.render(ctx, state(1, events), false);
    const particleStrokes = vi.mocked(ctx.stroke).mock.calls.length;
    expect(ctx.fill).toHaveBeenCalled();
    expect(particleStrokes).toBeGreaterThan(0);
    impacts.render(ctx, state(1, events), false);
    expect(ctx.stroke).toHaveBeenCalledTimes(2 * particleStrokes);
    impacts.render(ctx, state(2, events), false);
    expect(ctx.stroke).toHaveBeenCalledTimes(2 * particleStrokes);
  });

  it('keeps only the brief flash with reduced motion enabled', () => {
    const impacts = new Impacts();
    const ctx = context();
    const events: GameState['events'] = [{ type: 'impact', pos: { x: 8, y: 9 }, data: {
      direction: { x: 0, y: 1 }, coverType: 'crate', coverBreak: true,
    } }];
    impacts.render(ctx, state(0, events), true);
    expect(ctx.fill).toHaveBeenCalledTimes(1);
    expect(ctx.stroke).not.toHaveBeenCalled();
    impacts.render(ctx, state(.2, events), true);
    expect(ctx.fill).toHaveBeenCalledTimes(1);
  });

  it('clears queued effects on reset', () => {
    const impacts = new Impacts();
    const events: GameState['events'] = [{ type: 'impact', pos: { x: 8, y: 9 }, data: { hero: true } }];
    impacts.ingest(state(0, events));
    impacts.reset();
    const ctx = context();
    impacts.render(ctx, state(.2, []), false);
    expect(ctx.fill).not.toHaveBeenCalled();
    expect(ctx.stroke).not.toHaveBeenCalled();
  });
});
