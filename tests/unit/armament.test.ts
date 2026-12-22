import { describe, expect, it } from 'vitest';
import { muzzlePoint } from '../../src/core/ballistics';
import { drawGun, gunCycle, gunDirection } from '../../src/render/armament';

describe('weapon animation', () => {
  it('holds each barrel at ignition before the recoil starts', () => {
    for (const weapon of ['revolver', 'dual', 'left', 'shotgun', 'carbine', 'sniper', 'marshal', 'port']) {
      expect(gunCycle(weapon, .016)).toMatchObject({ recoil: 0, action: 0, returnToAim: 0 });
      expect(gunCycle(weapon, .016).flash).toBeGreaterThan(0);
      expect(gunCycle(weapon, .042).recoil).toBeGreaterThan(0);
      expect(gunCycle(weapon, .4)).toEqual({ recoil: 0, action: 0, flash: 0, returnToAim: 1 });
    }
  });

  it('cycles the pump, bolt and cylinders on distinct timings', () => {
    expect(gunCycle('shotgun', .13).recoil).toBeGreaterThan(gunCycle('carbine', .13).recoil);
    expect(gunCycle('carbine', .19).action).toBeGreaterThan(gunCycle('revolver', .19).action);
    expect(gunCycle('shotgun', .24).action).toBeGreaterThan(gunCycle('carbine', .24).action);
    expect(gunCycle('dual', .042, true)).toEqual({ recoil: 0, action: 0, flash: 0, returnToAim: 1 });
  });

  it('returns to aim across the angular seam without spinning the barrel', () => {
    const fired = Math.PI - .15;
    const aim = -Math.PI + .15;
    expect(gunDirection({ x: 0, y: 0 }, undefined, aim, fired, 0)).toBe(fired);
    expect(gunDirection({ x: 0, y: 0 }, undefined, aim, fired, .5)).toBeCloseTo(Math.PI);
  });

  it('draws the muzzle at the same projected position and bearing as the shot', () => {
    const pos = { x: 146, y: 570 };
    const radius = 16.8;
    const bearing = 2.71;
    const calls: { method: string; args: number[] }[] = [];
    const ctx = new Proxy({}, {
      get: (_target, method) => (...args: number[]) => calls.push({ method: String(method), args }),
    }) as CanvasRenderingContext2D;
    drawGun(ctx, 'shotgun', pos, radius / 12, 4, {
      at: 4, barrels: [{ name: 'shotgun', angle: bearing }],
    }, false, Math.PI);
    const localTip = calls.filter(call => call.method === 'translate')[1].args;
    const origin = muzzlePoint(pos, radius, 'shotgun');
    expect(pos.x + localTip[0] * radius / 12).toBeCloseTo(origin.x);
    expect(pos.y + localTip[1] * radius / 12).toBeCloseTo(origin.y);
    expect(calls.filter(call => call.method === 'rotate')[1].args[0]).toBeCloseTo(Math.PI - bearing);
  });
});
