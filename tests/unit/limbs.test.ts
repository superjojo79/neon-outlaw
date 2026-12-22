import { describe, expect, it } from 'vitest';
import { drawGun, gunGrips } from '../../src/render/armament';
import { armJointPose } from '../../src/render/limbs';

const joints = { shoulder: { x: 118, y: 55 }, elbow: { x: 129, y: 61 }, hand: { x: 133, y: 41 } };

describe('illustrated arm pose', () => {
  it('keeps neutral joints fixed and transfers recoil into the shoulder', () => {
    expect(armJointPose(joints, 1, 1, {})).toEqual(joints);
    const bent = armJointPose(joints, 1, 1, { recoil: 2, aim: .75, breathing: -.5 });
    expect(bent.shoulder.y).toBeGreaterThan(joints.shoulder.y);
    expect(bent.elbow).not.toEqual(joints.elbow);
    expect(bent.hand).not.toEqual(joints.hand);
  });

  it('moves a free arm opposite its counterpart during a stride', () => {
    const left = armJointPose(joints, -1, 1, { stride: .8 });
    const right = armJointPose(joints, 1, 1, { stride: .8 });
    expect(left.hand.x).toBeLessThan(joints.hand.x);
    expect(right.hand.x).toBeGreaterThan(joints.hand.x);
    const shield = armJointPose(joints, 1, .24, { stride: .8 });
    expect(shield.hand.x).toBeLessThan(right.hand.x);
  });

  it('uses the gun anchor during an impact and bends the elbow around it', () => {
    const anchor = { x: 137, y: 43 };
    const standing = armJointPose(joints, 1, 1, {}, anchor);
    const hit = armJointPose(joints, 1, 1, { hurt: .9, lean: .8, recoil: 2.4 }, anchor);
    expect(hit.hand).toEqual(anchor);
    expect(hit.shoulder).not.toEqual(standing.shoulder);
    expect(hit.elbow).not.toEqual(standing.elbow);
  });
});

describe('weapon hand anchors', () => {
  const pos = { x: 145, y: 510 };
  const discharge = { at: 4, barrels: [{ name: 'shotgun', angle: 2.8 }] };

  it('moves the supporting hand with the pump and holds both still in reduced motion', () => {
    const idle = gunGrips('shotgun', pos, 1, 0, undefined, false, 2.8);
    const pumping = gunGrips('shotgun', pos, 1, 4.13, discharge, false, 2.8);
    expect(pumping.offGrip).not.toEqual(idle.offGrip);
    expect(gunGrips('shotgun', pos, 1, 4.13, discharge, true, 2.8)).toEqual(idle);
    expect(gunGrips('revolver', pos, 1, 0, undefined, false, 2.8).offGrip).toBeUndefined();
  });

  it('places the stock at the same hand anchor given to the illustrated gauntlet', () => {
    const translations: Vec2Like[] = [];
    const ctx = new Proxy({}, {
      get: (_target, method) => (...args: number[]) => {
        if (method === 'translate') translations.push({ x: args[0], y: args[1] });
      },
    }) as CanvasRenderingContext2D;
    const grips = gunGrips('shotgun', pos, 1, 4.04, discharge, false, Math.PI);
    drawGun(ctx, 'shotgun', pos, 1, 4.04, discharge, false, Math.PI);
    expect(translations[0]).toEqual(grips.grip);
    expect(translations[1]).toEqual({ x: 10, y: -24 });
  });
});

interface Vec2Like {
  x: number;
  y: number;
}
