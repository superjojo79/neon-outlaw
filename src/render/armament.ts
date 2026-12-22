import { barrelTip, bearing, type Discharge } from '../core/ballistics';
import type { Vec2 } from '../core/types';

const profiles = {
  revolver: { length: 8, width: 2.9, kick: 1.6, returnAt: .105, cycleAt: .175, stroke: 1, flash: .058, shake: .85 },
  dual: { length: 7.5, width: 2.65, kick: 1.2, returnAt: .081, cycleAt: .112, stroke: .8, flash: .047, shake: .52 },
  shotgun: { length: 13, width: 3.9, kick: 3.7, returnAt: .157, cycleAt: .285, stroke: 3.5, flash: .091, shake: 2.6 },
  carbine: { length: 15, width: 3, kick: 2.6, returnAt: .115, cycleAt: .234, stroke: 3.2, flash: .066, shake: 1.65 },
  bandit: { length: 5, width: 3, kick: 1.6, returnAt: .106, cycleAt: .19, stroke: 1.3, flash: .064, shake: 0 },
  robot: { length: 5, width: 4.3, kick: 2, returnAt: .138, cycleAt: .193, stroke: 1.7, flash: .072, shake: 0 },
  drone: { length: 4, width: 3.3, kick: 1.2, returnAt: .111, cycleAt: .17, stroke: 1, flash: .06, shake: 0 },
  enforcer: { length: 5, width: 4.6, kick: 2.8, returnAt: .165, cycleAt: .26, stroke: 2.1, flash: .084, shake: 0 },
  sniper: { length: 9.5, width: 2.75, kick: 2, returnAt: .149, cycleAt: .288, stroke: 3.3, flash: .066, shake: 0 },
  rider: { length: 4, width: 3.2, kick: 1.1, returnAt: .103, cycleAt: .175, stroke: 1.1, flash: .054, shake: 0 },
  marshal: { length: 9, width: 3.45, kick: 2.9, returnAt: .162, cycleAt: .3, stroke: 2.85, flash: .084, shake: 0 },
  boss: { length: 4, width: 5.2, kick: 2.7, returnAt: .192, cycleAt: .33, stroke: 2.6, flash: .103, shake: 0 },
  port: { length: 5, width: 5.6, kick: 3, returnAt: .203, cycleAt: .36, stroke: 3.1, flash: .103, shake: 0 },
};

function profile(name: string) {
  if (name === 'left') return profiles.dual;
  if (name === 'starboard') return profiles.port;
  return profiles[name as keyof typeof profiles] ?? profiles.bandit;
}

function smooth(amount: number): number {
  const clamped = Math.max(0, Math.min(1, amount));
  return clamped * clamped * (3 - 2 * clamped);
}

const ignition = .018;

export function gunCycle(name: string, age: number, reduced = false) {
  const { kick, returnAt, cycleAt, stroke, flash } = profile(name);
  if (age < 0 || reduced) return { recoil: 0, action: 0, flash: 0, returnToAim: 1 };
  const recoil = smooth((age - ignition) / .025) * (1 - smooth((age - .032) / (returnAt - .032)));
  const cycleStart = returnAt * .53;
  const travel = (age - cycleStart) / (cycleAt - cycleStart);
  const action = smooth(travel * 2.7) * (1 - smooth((travel - .38) / .62));
  return {
    recoil: recoil * kick,
    action: action * stroke,
    flash: Math.max(0, 1 - age / flash),
    returnToAim: smooth((age - flash) / (cycleAt - flash)),
  };
}

export function gunShake(name: string): number {
  return profile(name).shake;
}

export function gunDirection(origin: Vec2, target: Vec2 | undefined, rest: number, fired: number | undefined, blend: number): number {
  const aim = target ? bearing(origin, target) : rest;
  if (fired === undefined) return aim;
  const difference = aim - fired;
  return fired + Math.atan2(Math.sin(difference), Math.cos(difference)) * blend;
}

function box(ctx: CanvasRenderingContext2D, color: string, x: number, y: number, w: number, h: number): void {
  ctx.fillStyle = color;
  ctx.fillRect(x, y, w, h);
}

function contour(ctx: CanvasRenderingContext2D, color: string, vertices: number[]): void {
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.moveTo(vertices[0], vertices[1]);
  for (let i = 2; i < vertices.length; i += 2) ctx.lineTo(vertices[i], vertices[i + 1]);
  ctx.closePath();
  ctx.fill();
}

function stock(ctx: CanvasRenderingContext2D, tip: Vec2, grip: Vec2, angle: number, reach: number, width: number, hostile: boolean): void {
  const end = { x: tip.x - Math.sin(angle) * reach, y: tip.y - Math.cos(angle) * reach };
  const length = Math.hypot(end.x - grip.x, end.y - grip.y);
  ctx.save();
  ctx.translate(grip.x, grip.y);
  ctx.rotate(Math.atan2(end.y - grip.y, end.x - grip.x));
  contour(ctx, '#291c24', [-1,-width*.58, 1,-width*.67, length + 1,-width*.34, length + 1,width*.34, 1,width*.67, -1,width*.52]);
  contour(ctx, hostile ? '#825742' : '#6e4a3e', [-.5,-width*.41, 1,-width*.47, length + 1,-width*.22, length + 1,width*.24, 1,width*.45, 0,width*.37]);
  contour(ctx, '#c0936e', [0,-width*.36, 1,-width*.41, length + 1,-width*.2, 1,-width*.22]);
  ctx.restore();
}

const grips: Record<string, Vec2> = {
  revolver: { x: 9.6, y: -17 },
  dual: { x: 9.1, y: -17 },
  left: { x: -7.3, y: -17 },
  shotgun: { x: 8.8, y: -15.7 },
  carbine: { x: 8.8, y: -15.8 },
  bandit: { x: -5.9, y: -9.5 },
  robot: { x: -9.7, y: -9.5 },
  enforcer: { x: -5.5, y: -5.5 },
  sniper: { x: 1.8, y: -5.2 },
  marshal: { x: -2.6, y: -3.4 },
};

function gunPose(name: string, pos: Vec2, scale: number, at: number, discharge: Discharge | undefined,
  reduced: boolean, rest: number, target?: Vec2, hostile = false) {
  const tip = barrelTip(name);
  const fire = discharge?.barrels.find(barrel => barrel.name === name);
  const age = fire && discharge ? at - discharge.at : Infinity;
  const cycle = gunCycle(name, age, reduced);
  const origin = { x: pos.x + tip.x * scale, y: pos.y + tip.y * scale };
  const direction = gunDirection(origin, target, rest, fire?.angle, cycle.returnToAim);
  const angle = direction + cycle.recoil * (hostile ? -.026 : .041);
  const { length, width } = profile(name);
  const long = name === 'shotgun' || name === 'carbine' || name === 'marshal' || name === 'sniper';
  return { tip, cycle, angle, length, width, long };
}

function movedGrip(name: string, angle: number, recoil: number): Vec2 | undefined {
  const hand = grips[name];
  if (!hand) return;
  const travel = recoil * .72;
  return { x: hand.x - Math.sin(angle) * travel, y: hand.y - Math.cos(angle) * travel };
}

function foreEnd(length: number, action: number): number {
  return length * .49 + action + 1.65;
}

/** Actor-local hand anchors, with the same recoil and direction as the weapon art. */
export function gunGrips(name: string, pos: Vec2, scale: number, at: number, discharge: Discharge | undefined,
  reduced: boolean, rest: number, target?: Vec2, hostile = false): { grip?: Vec2; offGrip?: Vec2 } {
  const { tip, cycle, angle, length, long } = gunPose(name, pos, scale, at, discharge, reduced, rest, target, hostile);
  const grip = movedGrip(name, angle, cycle.recoil);
  if (!grip || !long) return { grip };
  // The supporting hand rides the fore-end as the pump moves along the barrel.
  if (!hostile && (name === 'shotgun' || name === 'carbine')) {
    const distance = cycle.recoil + foreEnd(length, name === 'shotgun' ? cycle.action : 0);
    return { grip, offGrip: {
      x: tip.x - Math.sin(angle) * distance, y: tip.y - Math.cos(angle) * distance,
    } };
  }
  const reach = cycle.recoil + length * .82;
  const end = { x: tip.x - Math.sin(angle) * reach, y: tip.y - Math.cos(angle) * reach };
  const reachAlongStock = .88;
  return { grip, offGrip: {
    x: grip.x + (end.x - grip.x) * reachAlongStock,
    y: grip.y + (end.y - grip.y) * reachAlongStock,
  } };
}

function flame(ctx: CanvasRenderingContext2D, strength: number, size: number, hostile: boolean): void {
  const width = size * (.19 + .52 * strength);
  const reach = 2 + size * (.7 + .28 * strength);
  ctx.save();
  ctx.globalAlpha *= .92 * strength;
  ctx.fillStyle = hostile ? '#ff8b67' : '#fcb564';
  ctx.beginPath();
  ctx.moveTo(-width * .28, 0);
  ctx.lineTo(-width, -reach * .58);
  ctx.lineTo(-width * .29, -reach * .44);
  ctx.lineTo(0, -reach);
  ctx.lineTo(width * .29, -reach * .44);
  ctx.lineTo(width, -reach * .55);
  ctx.lineTo(width * .28, 0);
  ctx.fill();
  ctx.fillStyle = '#fff6db';
  ctx.beginPath();
  ctx.ellipse(0, -reach * .27, width * .32, reach * .29, 0, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

/** Draw the barrel about its screen-space firing point. The mechanism behind
 * that point can travel independently from the body and planted feet. */
export function drawGun(
  ctx: CanvasRenderingContext2D, name: string, pos: Vec2, scale: number, at: number,
  discharge: Discharge | undefined, reduced: boolean, rest: number, target?: Vec2, hostile = false,
): void {
  const { tip, cycle, angle, length, width, long } = gunPose(name, pos, scale, at, discharge, reduced, rest, target, hostile);
  const rim = hostile ? '#d6a68c' : '#ccb199';
  const metal = hostile ? '#66545b' : '#566167';
  const grip = movedGrip(name, angle, cycle.recoil);
  if (grip) stock(ctx, tip, grip, angle, cycle.recoil + length * .82, width, hostile);
  ctx.save();
  ctx.translate(tip.x, tip.y);
  ctx.rotate(Math.PI - angle);
  ctx.translate(0, cycle.recoil);
  const half = width / 2;
  const collar = width * .37;
  const barrel = width * (long ? .24 : .34);
  const shoulder = length * .55;
  contour(ctx, '#211b22', [
    -collar,-.12, collar,-.12, collar + .22,1.05, barrel + .22,1.35,
    barrel + .24,shoulder - .55, half + .2,shoulder, half + .21,length - .6,
    half * .66,length + .3, -half *.76,length + .36, -half - .23,length - .55,
    -half - .23,shoulder, -barrel - .23,shoulder - .55, -barrel - .23,1.35, -collar - .22,1.05,
  ]);
  contour(ctx, metal, [
    -collar,.25, collar,.25, collar,1, barrel,1.3, barrel,shoulder - .3,
    half,shoulder + .23, half,length - .73, half * .58,length - .05, -half *.64,length - .05,
    -half,length - .64, -half,shoulder + .24, -barrel,shoulder - .26, -barrel,1.31, -collar,1,
  ]);
  contour(ctx, rim, [-barrel,.99, -barrel + .49,1.16, -barrel + .38,shoulder - .5, -half + .32,shoulder + .35, -half,shoulder + .23, -barrel,shoulder - .26]);
  box(ctx, '#211c24', -collar * .8, 0, collar * 1.6, .9);
  box(ctx, rim, -collar, .68, collar * 2, .38);
  box(ctx, '#ac8268', barrel * .36, length * .26, .37, length * .17);
  const actionY = length * .49 + cycle.action;
  if (name === 'shotgun') {
    ctx.translate(0, actionY);
    contour(ctx, '#3b2523', [-half*.81,0, half*.78,0, half*1.03,.82, half*.86,3.8, -half*.93,3.8, -half*1.04,.89]);
    contour(ctx, '#985438', [-half*.75,.25, half*.7,.25, half*.85,.95, half*.69,3.52, -half*.76,3.52, -half*.88,.87]);
    for (const rib of [1.05, 2.08, 3.06]) {
      box(ctx, '#bc8564', -half * .71, rib, width * .61, .26);
    }
    ctx.translate(0, -actionY);
  } else if (name === 'carbine' || name === 'sniper' || name === 'marshal') {
    box(ctx, '#303338', -half * .78, length * .63, width * .75, length * .26);
    box(ctx, '#493a3a', half * .25, actionY, half * .83 + cycle.action * .16, 1.3);
    box(ctx, rim, half * .36, actionY + .24, half * .65 + cycle.action * .15, .55);
    box(ctx, hostile ? '#e2aca4' : '#85daca', -barrel * .28, length * .27, .39, 1.05);
  } else {
    ctx.fillStyle = '#584449';
    ctx.beginPath();
    ctx.ellipse(0, actionY + length * .19, half, length * .19, 0, 0, Math.PI * 2);
    ctx.fill();
    box(ctx, rim, -half * .79 + cycle.action * .15, actionY + .66, width * .58, .48);
    box(ctx, '#302730', -half * .48 + cycle.action * .15, actionY + 1.44, width * .35, .59);
  }
  // Vesper's far sleeve is hidden by the torso in the rear-view illustration.
  // Show the leather glove wrapping around the fore-end, in barrel coordinates.
  if (!hostile && long) {
    ctx.save();
    ctx.translate(0, foreEnd(length, name === 'shotgun' ? cycle.action : 0));
    contour(ctx, '#281825', [-half - .8,-1.2, -.3,-1.8, .7,-1, .5,1.3, -half,2, -half - 1,.8]);
    contour(ctx, '#814638', [-half - .5,-1, -.4,-1.4, .3,-.9, .1,1, -half,1.6, -half - .6,.7]);
    for (const finger of [-1, -.25, .5]) box(ctx, '#d99460', -half, finger, half * .85, .3);
    ctx.restore();
  }
  if (cycle.flash > 0) flame(ctx, cycle.flash, width * 2.35 + length * .17, hostile);
  ctx.restore();
}
