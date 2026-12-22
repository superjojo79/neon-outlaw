import { drawFacing, prepareFacing } from './facing';
import { readCoverPose, type CoverPose } from './coverPose';
import { Impacts } from './impacts';
import { Fallen } from './fallen';
import { roads } from './road';
import { SCENE_HEIGHT, SCENE_VIEW, type Viewport } from '../core/viewport';
import { muzzlePoint, type Discharge } from '../core/ballistics';
import outlaw from './outlaw.webp';
import syndicate from './syndicate.webp';
import sight from './sight.png';
import { Spectacle } from './spectacle';
import { drawLandscape } from './landscape';
import { Postures, localGrip, type Posture } from './posture';
import { prepareClothAtlas, drawClothBehind, drawClothFront } from './cloth';
import { prepareLimbs, drawLimbs, type LimbPose } from './limbs';
import { drawGun, gunCycle, gunShake, gunGrips } from './armament';
import { drawGaitSprite, GroundGait, type GaitPose } from './motion';
import type { Enemy, Entity, GameEvent, GameState, Hero, Pickup, Vec2 } from '../core/types';

const TEAL = '#76ffd8';
const GOLD = '#ffc287';
const PINK = '#fa728d';
const TAU = Math.PI * 2;

function shape(ctx: CanvasRenderingContext2D, color: string, points: number[], edge?: string): void {
  ctx.beginPath();
  ctx.moveTo(points[0], points[1]);
  for (let i = 2; i < points.length; i += 2) ctx.lineTo(points[i], points[i + 1]);
  ctx.closePath();
  ctx.fillStyle = color;
  ctx.fill();
  if (edge) {
    ctx.strokeStyle = edge;
    ctx.stroke();
  }
}

function line(ctx: CanvasRenderingContext2D, color: string, points: number[], width = 1): void {
  ctx.beginPath();
  ctx.moveTo(points[0], points[1]);
  for (let i = 2; i < points.length; i += 2) ctx.lineTo(points[i], points[i + 1]);
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.stroke();
}

function disk(ctx: CanvasRenderingContext2D, x: number, y: number, radius: number, color: string): void {
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.arc(x, y, radius, 0, TAU);
  ctx.fill();
}

function unit(seed: number): number {
  const value = Math.sin(seed * 183.37 + 3.781) * 38927.447;
  return value - Math.floor(value);
}

function gunslinger(ctx: CanvasRenderingContext2D, color: string): void {
  const outline = '#b25e66';
  const coat = '#693648';
  const shade = '#3c253d';
  ctx.lineWidth = .65;
  shape(ctx, '#151222', [-8, 3, 8, 3, 7, 15, 11, 23, 3, 23, 0, 12, -3, 23, -10, 23, -7, 15], outline);
  shape(ctx, coat, [-7,-9,-14,-4,-16,9,-12,16,-7,14,-4,5,4,5,9,16,15,19,14,7,13,-5,7,-9], outline);
  shape(ctx, '#774251', [-13,-3,-9,-7,-5,-6,-6,9,-12,14,-10,5], outline);
  shape(ctx, shade, [-5,-9,-2,-4,-4,7,3,7,6,-3,6,-9]);
  shape(ctx, '#ab6a67', [-5,-7,-2,-5,-5,2,-7,-3]);
  shape(ctx, '#ab6a67', [6,-7,3,-4,5,2,8,-2]);
  line(ctx, '#b97a69', [-10,2,-9,4,-10,11], .5);
  line(ctx, '#b97a69', [10,-1,8,2,11,12], .5);
  line(ctx, '#b18970', [-5,6,6,6], 1.15);
  shape(ctx, color, [-1,5,1.5,5,2,6,1,7.3,-1,7.3,-1.7,6]);
  shape(ctx, '#8e695c', [-5,-14,5,-14,5,-8,3,-5,-2,-5,-5,-8]);
  shape(ctx, '#272039', [-6,-14,6,-14,5,-9,3,-8,-4,-9]);
  line(ctx, color, [-3,-11,2,-11,4,-12], 1.05);
  line(ctx, '#f5ffeb', [1,-11,2.4,-11], .55);
  shape(ctx, '#292137', [-13,-14,-9,-16,-6,-16,-4,-22,3,-22,6,-17,12,-16,14,-14,6,-12,-6,-12], outline);
  shape(ctx, '#6d4254', [-12,-15,-7,-16,5,-16,12,-15,6,-14,-6,-14]);
  line(ctx, '#e3a081', [-4,-17,2,-17,5,-16.5], .7);
  shape(ctx, '#3a2941', [-3,-22,-1,-20,2,-22,3,-22,4,-19,-4,-19]);
  shape(ctx, '#423b53', [-14,3,-13,1,-11,2,-11,6,-13,9,-16,8], outline);
  shape(ctx, '#4d6170', [11,-2,15,-3,17,0,16,4,12,8,10,5], outline);
  line(ctx, color, [14,0,15,1,13,4], 1);
  shape(ctx, '#3c3048', [15,2,18,-1,21,0,20,3,17,5,15,8,12,8,12,5], outline);
  line(ctx, '#deb18d', [17,1,20,.7], .7);
}

function robot(ctx: CanvasRenderingContext2D, color: string, drone: boolean): void {
  const metal = drone ? '#5d4b68' : '#55425b';
  if (!drone) {
    shape(ctx, '#2eb7ac', [-12,-3,-6,-10,7,-10,13,-2,9,12,-9,12], '#76697b');
    shape(ctx, '#241c35', [-11,5,-7,2,-5,10,-7,15,-11,15,1,6,5,5,9,10,10,15,5,15], '#917078');
  }
  shape(ctx, metal, [-16,0,-12,-4,-8,-4,-5,-9,5,-9,9,-4,14,-4,17,0,15,6,8,6,5,10,-5,10,-8,6,-15,6], '#a67e80');
  shape(ctx, '#2b263e', [-8,-3,-5,-6,5,-6,8,-3,6,6,-6,6], '#886b7f');
  line(ctx, color, [-8,1,-4,-1,4,-1,8,1], 1.2);
  disk(ctx, 0, 1, 2.5, color);
  disk(ctx, 0, 1, 1, '#fff2db');
  line(ctx, '#ecd0a9', [-15,2,-12,2,-10,3], 1);
  line(ctx, '#ecd0a9', [15,2,12,2,10,3], 1);
  if (drone) {
    line(ctx, color, [-15,8,-11,8], 1.5);
    line(ctx, color, [12,8,16,8], 1.5);
  }
}

function heroBack(
  ctx: CanvasRenderingContext2D,
  time: number,
  weapon: GameState['weapon'],
  recoil: number,
  dueling: boolean,
  gait?: GaitPose,
): void {
  const hem = time ? Math.sin(time * 5) * 1.2 : 0;
  const longGun = weapon === 'shotgun' || weapon === 'carbine';
  ctx.lineWidth = .7;
  for (const side of [-1, 1]) {
    const foot = gait?.feet[side === -1 ? 0 : 1];
    ctx.save();
    ctx.translate(side * 5.2, 8);
    if (foot) ctx.translate(foot.x * 49, (foot.y - foot.lift) * 49);
    ctx.rotate(side * .12);
    shape(ctx, '#252437', [-3.6,-2,3.7,-2,3,8,4,13,-3.9,13,-3.3,8], '#777482');
    shape(ctx, '#403141', [-3.5,8,2.9,8,4,12,3,15,-4,15,-4.5,12], '#9f816f');
    line(ctx, '#a27964', [-3.4,11,2.7,11], .85);
    ctx.restore();
  }
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    shape(ctx, '#20454e', [0,2,9,1,11,8,13 + hem * side,19,7 + hem * side,17,1,12], '#6b9b99');
    shape(ctx, '#356872', [5,4,9,3,9,8,11 + hem * side,16,8 + hem * side,14,5,9]);
    line(ctx, '#658388', [4,7,5,11,7 + hem * side,15], .7);
    ctx.restore();
  }
  shape(ctx, '#2b575e', [-8,-11,-14,-7,-11,1,-8,9,8,9,11,1,14,-7,8,-11], '#91aaa2');
  shape(ctx, '#436e73', [-12,-7,-7,-10,0,-7,7,-10,12,-7,8,-2,0,1,-8,-2]);
  shape(ctx, '#243c4c', [-8,0,0,2,8,0,7,6,0,7,-7,6]);
  line(ctx, '#a7b3a5', [-10,-5,-6,-3,0,-1,6,-3,10,-5], .7);
  line(ctx, TEAL, [-6,-7,0,-4,6,-7], 1.2);
  line(ctx, '#bc8568', [-8,5,-5,6,4,6,8,5], 1.45);
  shape(ctx, '#bc8568', [-2,4,2,4,2,7,-2,7], '#ffe0a6');
  for (const side of [-1, 1]) {
    const armed = side === 1 || weapon === 'dual';
    const supporting = !armed && longGun;
    const forward = armed || longGun || dueling;
    ctx.save();
    ctx.translate(side * 11, -7);
    ctx.rotate(supporting ? .65 : side * (forward ? -.15 - recoil * .035 : -.2));
    shape(ctx, '#496d75', [-3,-3,3,-3,4,3,2,5,-3,4,-4,1], '#abaaa1');
    line(ctx, TEAL, [side * 2,-2,side * 3,1], 1);
    ctx.translate(side, forward ? -2 + recoil * .65 : 3);
    ctx.rotate(supporting ? .48 : forward ? side * .14 : side * .24);
    shape(ctx, '#27505e', [-2.7,-5,2.6,-5,3,3,0,6,-3,3], '#759797');
    line(ctx, '#c9aa8d', [-2.3,-4,2.4,-4], 1);
    disk(ctx, 0, forward ? -6 : 5, 2.2, '#4d3e48');
    ctx.restore();
  }
  shape(ctx, '#a45149', [-8,-11,8,-12,9,-8,4,-7,-5,-7], '#dd9072');
  shape(ctx, '#883e48', [6,-10,11,-9,16 + hem,-4,13 + hem,-4,12 + hem,-2,7,-6]);
  line(ctx, '#ef9a73', [8,-9,12 + hem,-6,15 + hem,-4], .7);
  shape(ctx, '#372e40', [-13,-14,-11,-17,-6,-18,-5,-23,0,-24,5,-23,7,-18,11,-17,13,-14,9,-11,-8,-11], '#d3ac88');
  shape(ctx, '#625660', [-10,-15,-6,-16,6,-16,10,-15,7,-12,-7,-12]);
  shape(ctx, '#4c4354', [-5,-22,0,-23,4,-22,6,-18,-5,-18]);
  line(ctx, '#e0b294', [-4,-23,0,-23.5,3,-23], .65);
  line(ctx, TEAL, [-6,-17,6,-17], .85);
}

function sniper(ctx: CanvasRenderingContext2D): void {
  ctx.lineWidth = .8;
  shape(ctx, '#49394d', [-7,-11,6,-11,12,-5,9,3,7,10,5,16,-7,16,-9,10,-10,2,-13,-5], '#b68eae');
  shape(ctx, '#9c78a9', [-10,-5,-5,-11,6,-10,11,-4,9,0,-6,1]);
  shape(ctx, '#27213c', [-7,-13,6,-13,8,-9,6,-4,-7,-4,-9,-8]);
  line(ctx, '#ef9dff', [-5,-8,6,-8], 1.1);
}

function charger(ctx: CanvasRenderingContext2D, charging: boolean): void {
  ctx.lineWidth = .8;
  const flare = charging ? '#ffe4ad' : '#ffae7b';
  shape(ctx, '#522c3d', [-10,-11,10,-11,12,10,6,16,-6,16,-12,10], '#b66b68');
  shape(ctx, '#8a4c55', [-19,-7,-14,-13,-8,-10,-6,0,-12,7,-18,4], '#d48271');
  shape(ctx, '#8a4c55', [19,-7,14,-13,8,-10,6,0,12,7,18,4], '#d48271');
  shape(ctx, '#2b2034', [-7,-14,7,-14,9,-7,6,-1,-6,-1,-9,-7], '#b67c79');
  line(ctx, flare, [-6,-7,-3,-5,3,-5,6,-7], 1.3);
  line(ctx, flare, [-16,-5,-12,-2,-9,-4], 1.4);
  line(ctx, flare, [16,-5,12,-2,9,-4], 1.4);
  if (charging) {
    line(ctx, '#f987686d', [-11,0,-12,-22,-9,-31], 2.4);
    line(ctx, '#f987686d', [11,0,12,-22,9,-31], 2.4);
  }
}

function rider(ctx: CanvasRenderingContext2D, time: number): void {
  ctx.translate(Math.sin(time * 10) * 2, 0);
  ctx.lineWidth = .85;
  shape(ctx, '#50374d', [-20,-5,-12,-12,8,-11,19,-7,24,0,15,7,9,13,-12,13,-21,6], '#c38991');
  shape(ctx, '#2b2238', [-17,-3,-9,-8,9,-7,16,-3,15,4,0,8,-15,4], '#734a62');
  shape(ctx, '#634961', [11,-7,18,-11,23,-7,24,-1,18,3,13,1], '#da887b');
  line(ctx, '#ffe092', [18,-5,22,-4], 1.4);
  line(ctx, '#f080926e', [-19,3,-29,3,-34,6], 2.8);
  line(ctx, '#ff997f8a', [-19,-1,-27,-1], 2);
  shape(ctx, '#906078', [-9,-7,-9,-12,-1,-16,7,-13,7,-7,2,-2,-7,-2], '#e8a88c');
  line(ctx, '#fff0cc', [-8,-10,-1,-9,6,-10], 1.1);
}

function cover(ctx: CanvasRenderingContext2D, entity: Entity): void {
  const { x, y } = entity.pos;
  const r = entity.radius;
  const angle = unit(entity.id) * .16 - .08;
  const damage = 1 - entity.hp / entity.maxHp;
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  const crate = entity.data.coverType === 'crate';
  const w = r * (crate ? .79 : 1.15);
  const h = r * (crate ? .72 : .49);
  const bevel = Math.max(2, r * .09);
  ctx.lineWidth = Math.max(.8, r * .035);
  // Grounding shadow and a narrow cast shadow give the cover a raised silhouette.
  shape(ctx, '#100f1ca8', [-w-4,-h+2,w+5,-h+2,w+8,h+7,-w-3,h+7]);
  if (crate) {
    const lip = Math.max(3, h * .2);
    // Deep side, plank body, and inset top edge.
    shape(ctx, '#302737', [-w,-h+lip,w,-h+lip,w,h,-w,h], '#241f30');
    shape(ctx, '#765044', [-w,-h+lip,w,-h+lip,w,h,-w,h], '#c08a68');
    shape(ctx, '#a66f54', [-w+bevel,-h+lip+bevel,w-bevel,-h+lip+bevel,w-bevel,h-bevel,-w+bevel,h-bevel], '#d3a078');
    // Three broad boards with grain cuts and dark seams.
    for (let i = -1; i <= 1; i++) {
      const py = -h + lip + (i + 1) * (h - lip) / 3;
      line(ctx, '#593b3b', [-w+bevel,py,w-bevel,py], Math.max(1, r*.025));
      line(ctx, i === 0 ? '#d2a078' : '#bc8667', [-w*.7,py+2,w*.12,py+1,w*.72,py+3], Math.max(.7,r*.018));
    }
    // Corner caps and nail heads in warm brass.
    for (const sx of [-1, 1]) for (const sy of [-1, 1]) {
      const px = sx * (w - bevel * .72), py = sy > 0 ? h - bevel : -h + lip + bevel;
      shape(ctx, '#bd9258', [px-2,py-2,px+2,py-2,px+2,py+2,px-2,py+2], '#f0ce8b');
    }
    line(ctx, '#352737', [-w+bevel,-h+lip+2,-w+bevel,h-bevel], Math.max(1.3,r*.055));
    line(ctx, '#352737', [w-bevel,-h+lip+2,w-bevel,h-bevel], Math.max(1.3,r*.055));
  } else {
    const ridge = Math.max(3, h * .25);
    // Riveted barricade with a visible upper rail and angled end plates.
    shape(ctx, '#252437', [-w,-h+ridge,w,-h+ridge,w,h,-w,h], '#171a28');
    shape(ctx, '#46515a', [-w,-h+ridge,w,-h+ridge,w-bevel,h-bevel,-w+bevel,h-bevel], '#a67a60');
    shape(ctx, '#66747a', [-w+bevel,-h+ridge+bevel,w-bevel,-h+ridge+bevel,w-bevel,h-bevel,-w+bevel,h-bevel], '#c19a70');
    shape(ctx, '#8e6e5e', [-w,-h+ridge,-w+bevel,-h+ridge+bevel,-w+bevel,h-bevel,-w,h], '#d1a878');
    shape(ctx, '#3a3b4a', [w-bevel,-h+ridge+bevel,w,-h+ridge,w,h,w-bevel,h-bevel], '#a77c63');
    line(ctx, '#292b39', [-w+bevel,0,w-bevel,0], Math.max(1.5,r*.045));
    line(ctx, '#d1a878', [-w+2,-h+ridge,w-2,-h+ridge], Math.max(2,r*.07));
    for (let i = -2; i <= 2; i++) {
      const px = i * w / 3;
      line(ctx, '#bd925c', [px-h*.22,h*.46,px+h*.22,-h*.12], Math.max(1.5,r*.045));
      line(ctx, '#f1d08b', [px-h*.22,h*.46,px+h*.22,-h*.12], Math.max(.7,r*.018));
      shape(ctx, '#efd093', [px-1.6,-h*.24,px+1.6,-h*.24,px+1.6,-h*.18,px-1.6,-h*.18]);
    }
  }
  // Health damage reveals dark splits first, then brighter splinters and metal scars.
  if (damage > .15) line(ctx, '#271d2d', [-w*.72,-h*.12,-w*.32,-h*.08,-w*.12,h*.18,w*.18,h*.26], Math.max(1.4,r*.045));
  if (damage > .4) line(ctx, '#e0a16c', [-w*.3,-h*.05,-w*.12,h*.16,w*.04,h*.1], Math.max(.8,r*.022));
  if (damage > .68) {
    line(ctx, '#201a2a', [w*.22,-h*.42,w*.12,-h*.05,w*.38,h*.12,w*.29,h*.47], Math.max(1.6,r*.05));
    line(ctx, '#e8b176', [w*.22,-h*.42,w*.12,-h*.05], Math.max(.8,r*.022));
  }
  ctx.restore();
}

function bossArmor(
  ctx: CanvasRenderingContext2D,
  marshal: boolean,
  phase: number,
  color: string,
  step: number,
  charge: number,
  recoil: number,
): void {
  const dark = marshal ? '#293c4b' : ['#483039', '#48273a', '#38233e'][phase - 1];
  const metal = marshal ? '#62747a' : ['#a68065', '#ae626f', '#9d71aa'][phase - 1];
  const rim = marshal ? '#deb68a' : ['#dcb392', '#e0a1a0', '#d6a5bb'][phase - 1];
  const lit = charge > .7 ? '#fff1cb' : color;
  ctx.lineWidth = .65;
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    ctx.translate(5, 6);
    ctx.rotate(.2 + side * step * .14);
    shape(ctx, dark, [-4,-1,5,0,6,6,4,11,-4,12,-5,7], rim);
    line(ctx, metal, [3,0,4,5,2,8], 1.4);
    shape(ctx, '#252035', [-4,9,4,9,6,14,-4,14], rim);
    ctx.restore();
  }
  ctx.translate(step * .8, recoil * -.9);
  if (marshal) {
    shape(ctx, '#3a273d', [-11,-10,-15,-5,-12,9,-14,17,-4,13,0,8,4,13,14,17,12,9,15,-5,11,-10], '#a9837d');
    shape(ctx, '#673d49', [-13,-5,-9,-5,-4,10,-10,14,-10,7]);
    shape(ctx, '#673d49', [13,-5,9,-5,4,10,10,14,10,7]);
  } else {
    for (const side of [-1, 1]) {
      ctx.save();
      ctx.scale(side, 1);
      ctx.rotate(-.07 - (phase - 1) * .17 - charge * .17);
      shape(ctx, dark, [8,-13,15,-15,21,-9,21,0,16,5,15,12,9,9,9,3], rim);
      shape(ctx, metal, [12,-12,15,-13,19,-8,18,-2,13,1,11,-6]);
      line(ctx, lit, [15,-10,17,-7,16,-3], 1);
      if (phase > 1) {
        shape(ctx, '#382b48', [13,-12,17,-19,21,-16,23,-7,21,-3,19,-8], rim);
        line(ctx, lit, [17,-17,20,-13,21,-8], 1.3);
      }
      if (phase === 3) {
        shape(ctx, '#503053', [16,3,22,-1,22,6,19,11,16,10], rim);
        line(ctx, lit, [18,6,21,3], 1.2);
      }
      ctx.restore();
    }
  }
  shape(ctx, '#251e32', [-10,-10,10,-10,12,0,8,9,-8,9,-12,0], rim);
  shape(ctx, metal, [-9,-8,9,-8,10,-3,6,6,-6,6,-10,-3]);
  shape(ctx, dark, [-8,-3,-5,-5,5,-5,8,-3,5,5,-5,5]);
  line(ctx, rim, [-6,7,6,7], 1);
  if (marshal) {
    shape(ctx, lit, [0,-5,1.3,-1.7,5,-1,2.4,1.2,3,4,0,2.2,-3,4,-2.4,1.2,-5,-1,-1.3,-1.7]);
    line(ctx, '#ffc287', [-8,-5,-5,3,-4,6], 1);
  } else {
    const core = 2.45 + phase * .43 + charge;
    disk(ctx, 0, -.4, core + 1.4, '#211b32');
    disk(ctx, 0, -.4, core, lit);
    disk(ctx, 0, -.4, core * .44, '#fff0d4');
    line(ctx, rim, [-8,-2,-6,-2,-5,3,-3,4], .7);
    line(ctx, rim, [8,-2,6,-2,5,3,3,4], .7);
  }
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.translate(side * (marshal ? 11 : 13), -5);
    ctx.rotate(side * (.22 - charge * .31 + recoil * .14 + step * .07));
    shape(ctx, metal, [-4,-3,3,-4,4,3,2,6,-3,5], rim);
    disk(ctx, 0, 4, 2.1, dark);
    ctx.translate(side * .5, 5 + charge * 2 - recoil * 1.5);
    ctx.rotate(side * (-.22 + charge * .2));
    shape(ctx, '#2b263c', [-3.6,-2,3.8,-2,4,5,2.5,12,-2.7,12,-4,4], rim);
    shape(ctx, metal, [-2.7,0,2.8,0,2.7,6,-2.5,6]);
    line(ctx, lit, [-2.5,3,2.5,3], charge > 0 ? 1.8 : .9);
    line(ctx, lit, [-2.2,11,2.2,11], charge > 0 ? 1.55 : .8);
    ctx.restore();
  }
  shape(ctx, '#2a2237', [-7,-14,7,-14,7,-8,4,-4,-4,-4,-7,-8], rim);
  if (marshal) {
    shape(ctx, '#4e4b58', [-14,-13,-10,-17,-6,-17,-5,-21,5,-21,6,-17,10,-17,14,-13,8,-11,-8,-11], rim);
    line(ctx, '#f3bd83', [-7,-16,7,-16], .8);
    line(ctx, '#fff0cd', [-4,-9,4,-9], 1.25);
  } else {
    shape(ctx, metal, [-12,-12,-12,-17,-9,-19,-6,-15,-4,-19,4,-19,6,-15,9,-19,12,-17,12,-12,7,-10,-7,-10], rim);
    shape(ctx, dark, [-8,-15,8,-15,7,-11,-7,-11]);
    line(ctx, lit, [-6,-9,-3,-7,3,-7,6,-9], 1.25);
    if (phase === 3) line(ctx, lit, [0,-18,0,-12], 1.2);
  }
}

interface ActorMotion {
  reduced?: boolean;
  weapon?: GameState['weapon'];
  dueling?: boolean;
  gait?: GaitPose;
  posture?: Posture;
  cover?: CoverPose;
}

// Bake outlines once at twice the largest expected display size. A separate
// transparent margin on every tile keeps the next frame out of the outline.
const TILE = 240;
const INSET = 7;
function lightSheet(url: string, rim: string, apertures: Record<number, number[][]>): HTMLCanvasElement {
  const atlas = document.createElement('canvas');
  atlas.width = 0;
  const image = new Image();
  image.onload = () => {
    atlas.width = atlas.height = TILE * 4;
    const paint = atlas.getContext('2d');
    if (!paint) { atlas.width = 0; return; }
    atlas.addEventListener('contextlost', () => { atlas.width = 0; }, { once: true });
    const cell = image.naturalWidth / 4;
    for (let i = 0; i < 16; i++) {
      const col = i % 4;
      const row = Math.floor(i / 4);
      const sx = Math.round(col * cell);
      const sy = Math.round(row * cell);
      paint.drawImage(image, sx, sy, Math.round((col + 1) * cell) - sx, Math.round((row + 1) * cell) - sy,
        col * TILE + INSET, row * TILE + INSET, TILE - 2 * INSET, TILE - 2 * INSET);
      if (apertures[i]) {
        paint.save();
        paint.translate(col * TILE + INSET, row * TILE + INSET);
        const scale = (TILE - 2 * INSET) / 192;
        paint.scale(scale, scale);
        paint.globalCompositeOperation = 'destination-out';
        for (const cut of apertures[i]) shape(paint, '#000', cut);
        paint.restore();
      }
    }
    const edge = document.createElement('canvas');
    edge.width = edge.height = atlas.width;
    const mask = edge.getContext('2d');
    if (!mask) { atlas.width = 0; return; }
    mask.drawImage(atlas, 0, 0);
    mask.globalCompositeOperation = 'source-in';
    mask.fillStyle = rim;
    mask.fillRect(0, 0, edge.width, edge.height);
    paint.globalCompositeOperation = 'screen';
    paint.globalAlpha = .52;
    paint.drawImage(atlas, 0, 0);
    paint.globalCompositeOperation = 'destination-over';
    paint.globalAlpha = .85;
    for (const [x, y] of [[-4, 0], [4, 0], [0, -4], [0, 2]]) paint.drawImage(edge, x, y);
    edge.width = 0;
    paint.globalCompositeOperation = 'source-over';
    paint.globalAlpha = 1;
    try {
      prepareFacing(atlas, url === outlaw);
      prepareLimbs(atlas, url === outlaw);
      prepareClothAtlas(atlas, url === outlaw ? 'vesper' : 'foes');
    } catch {
      // A WebView may deny canvas readback. Use the complete vector cast.
      atlas.width = 0;
    }
  };
  image.src = url;
  return atlas;
}

// Keep the illustrated grips and replace the barrels with moving parts.
const vesper = lightSheet(outlaw, '#72ffe4', {
  0: [[124, 5, 147, 5, 149, 40, 125, 40]],
  4: [[64, 5, 81, 5, 80, 36, 61, 39], [121, 5, 142, 5, 146, 40, 125, 40]],
  8: [[117, 18, 152, 15, 157, 36, 128, 45, 122, 36]],
  12: [[111, 21, 158, 9, 163, 27, 128, 44, 120, 35]],
});
const foes = lightSheet(syndicate, '#ffab77', {
  4: [[113, 42, 153, 55, 192, 94, 192, 124, 136, 93, 125, 74]],
  12: [[147, 91, 192, 108, 192, 139, 140, 113]],
});
const reticle = new Image();
reticle.src = sight;
const weapons = { revolver: 0, dual: 1, shotgun: 2, carbine: 3 };
const enemyFrames: Record<string, number> = {
  bandit: 0, robot: 1, drone: 2, enforcer: 3, sniper: 4, charger: 5, explosive: 6, rider: 7, marshal: 12,
};

// Lowest opaque row of each atlas tile relative to its center. Align the
// contacts across frames without changing the proportions of the sprites.
const heroFeet = [.443, .442, .442, .439];
const enemyFeet = [
  .462, .465, .207, .462, .465, .455, .334, .465,
  .471, .471, .094, .468, .478, .478, .478, .478,
];

function impulse(age: number, duration: number): number {
  return age >= 0 && age < duration ? (1 - age / duration) ** 2 : 0;
}

const shadowLayers = [
  { spread: 1.16, grounded: '#1009152b', airborne: '#10091517' },
  { spread: .9, grounded: '#10091540', airborne: '#10091521' },
  { spread: .64, grounded: '#1009154f', airborne: '#10091529' },
];

function groundShadow(ctx: CanvasRenderingContext2D, ground: number, width: number, airborne: boolean): void {
  for (const layer of shadowLayers) {
    ctx.beginPath();
    ctx.ellipse(0, ground, width * layer.spread, (airborne ? 4.3 : 3.8) * layer.spread, 0, 0, TAU);
    ctx.fillStyle = airborne ? layer.airborne : layer.grounded;
    ctx.fill();
  }
}

function layeredSprite(ctx: CanvasRenderingContext2D, atlas: HTMLCanvasElement, index: number,
  width: number, center: number, motion: ActorMotion, limbs: LimbPose, shielded = false): void {
  const cloth = motion.posture?.cloth;
  drawClothBehind(ctx, atlas, index, width, 0, center, cloth);
  drawGaitSprite(ctx, atlas, index, width, 0, center, motion.gait, shielded, limbs.crouch);
  drawFacing(ctx, atlas, index, width, 0, center, motion.posture?.yaw ?? 0);
  drawLimbs(ctx, atlas, index, width, 0, center, limbs);
  drawClothFront(ctx, atlas, index, width, 0, center, cloth);
}

function enemyWidth(type: string): number {
  return type === 'boss' ? 46 : type === 'marshal' ? 42 : type === 'enforcer' ? 35 : 40;
}

function illustrated(ctx: CanvasRenderingContext2D, entity: Hero | Enemy, motion: ActorMotion,
  time: number, warning: number, ground: number, fireAge: number, limbs: LimbPose): boolean {
  if (entity.kind === 'hero') {
    if (!vesper.width) return false;
    const row = weapons[motion.weapon ?? 'revolver'];
    layeredSprite(ctx, vesper, row * 4, 49, ground - heroFeet[row] * 49, motion, limbs);
    return true;
  }
  if (!foes.width) return false;
  const type = entity.enemyType;
  const boss = entity.kind === 'boss';
  const airborne = type === 'drone' || type === 'explosive';
  const frame = boss ? 12 + Number(entity.data.phase ?? 1) : enemyFrames[type];
  if (!Number.isInteger(frame) || frame < 0 || frame > 15) return false;
  const age = Number(entity.data.age ?? 0);
  const windup = warning > 0;
  const beat = time ? Math.sin(age * (airborne ? 6 : 8) + entity.id) : 0;
  const action = frame < 4 && (windup || (fireAge >= 0 && fireAge < .2));
  const index = frame + (action ? 8 : 0);
  const size = enemyWidth(type);
  const lift = airborne ? 13 + beat * 1.65 : 0;
  const center = ground - lift - enemyFeet[index] * size;
  layeredSprite(ctx, foes, index, size, center, motion, limbs, type === 'enforcer');
  if (warning > 0) {
    const radius = 2.7 + Math.sin(time * 31);
    disk(ctx, 0, center + 6, radius + 1, '#531123');
    disk(ctx, 0, center + 6, radius, type === 'explosive' ? GOLD : '#ff415b');
    disk(ctx, 0, center + 6, radius * .5, '#fff3b8');
  }
  return true;
}

function actor(ctx: CanvasRenderingContext2D, entity: Hero | Enemy, time: number, motion: ActorMotion = {}): void {
  const hero = entity.kind === 'hero';
  const boss = entity.kind === 'boss';
  const phase = Number(entity.data.phase ?? 1);
  const marshal = !hero && entity.enemyType === 'marshal';
  const color = hero ? TEAL : boss ? [GOLD, PINK, '#ec93ff'][phase - 1] ?? GOLD : marshal ? '#ffc977' : PINK;
  const { x, y } = entity.pos;
  const s = entity.radius / (boss ? 16 : 12);
  const warning = Number(entity.data.telegraph ?? 0);
  const charge = warning > 0 ? Math.min(1, 1 - warning / .46) : 0;
  const animationTime = motion.reduced ? 0 : time;
  const aim = Number(entity.data.aimAngle ?? 0);
  const type = hero ? '' : entity.enemyType;
  const weapon = motion.weapon ?? 'revolver';
  const discharge = entity.data.discharge as Discharge | undefined;
  const airborne = type === 'drone' || type === 'explosive';
  const fireAge = time - Number(discharge?.at ?? entity.data.firedAt ?? -Infinity);
  const hurtAge = animationTime && !hero ? time - Number(entity.data.hurtAt ?? -Infinity) : Infinity;
  const fireKick = gunCycle(hero ? weapon : type, fireAge, Boolean(motion.reduced)).recoil;
  const hurtKick = impulse(hurtAge, .15);
  if (type === 'sniper' && warning > 0) {
    ctx.save();
    ctx.setLineDash([6, 8]);
    ctx.globalAlpha = .45 + .22 * Math.sin(animationTime * 40);
    const path = entity.data.path as number[] | undefined;
    line(ctx, '#f8a6ff', path ?? [x, y, x + Math.sin(aim) * 800, y + Math.cos(aim) * 800], 1.4);
    ctx.restore();
  }
  if (type === 'charger' && warning > 0) {
    ctx.save();
    ctx.globalAlpha = .5 + .25 * Math.sin(animationTime * 35);
    line(ctx, GOLD, [x - 16, y + 23, x, y + 36, x + 16, y + 23], 2);
    ctx.restore();
  }
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(s, s);
  const ground = (boss ? 16 : 12) * 1.6;
  groundShadow(ctx, ground, boss || marshal ? 19 : type === 'enforcer' ? 16 : 12, airborne);
  const contact = motion.gait?.contact;
  if (contact) {
    const t = contact.age / .17;
    const width = hero ? 49 : 40;
    const footX = contact.side * 5 + contact.x * width;
    const footY = ground + contact.y * width;
    ctx.save();
    ctx.globalAlpha *= .39 * (1 - t);
    disk(ctx, footX + contact.side * 6 * t, footY - 4 * t, 1 + 2.8 * t, '#dba578');
    disk(ctx, footX + contact.side * 11 * t, footY - 5 * t, .6 + 1.6 * t, '#efc29b');
    ctx.restore();
  }
  ctx.save();
  const impactAge = time - Number(entity.data.impactAt ?? -Infinity);
  const side = impactAge < .16 ? Number(entity.data.impactSide ?? 0) : (entity.id % 2 ? 1 : -1);
  const reduced = Boolean(motion.reduced);
  const target = hero || (type === 'sniper' && warning > 0) ? entity.data.aimPoint as Vec2 | undefined : undefined;
  const rest = hero ? Math.PI : type === 'sniper' ? (warning > 0 ? aim : 1.1) : marshal ? .94 : 0;
  const grip = gunGrips(hero ? weapon : type, entity.pos, s, time, discharge, reduced, rest, target, !hero);
  const offGrip = hero && weapon === 'dual'
    ? gunGrips('left', entity.pos, s, time, discharge, reduced, rest, target).grip : grip.offGrip;
  const lean = motion.gait?.lean ?? 0;
  const crouch = motion.cover?.crouch ?? 0;
  const run = (motion.gait?.run ?? 0) * (1 - crouch);
  const stride = (motion.gait?.stride ?? 0) * (1 + .32 * run) * (1 - .55 * crouch);
  const turn = motion.posture?.torso ?? 0;
  const forward = motion.gait?.forward ?? 0;
  const organic = hero || ['sniper', 'rider', 'bandit', 'marshal'].includes(type);
  const breathing = organic ? motion.posture?.breathing ?? 0 : 0;
  const hurt = hero ? (reduced ? 0 : impulse(impactAge, .16)) : hurtKick;
  // Pivot about the planted feet. Counter-transform the hand anchors before
  // drawing the sleeves so shoulder movement cannot displace the muzzle.
  const rotation = hero ? 0 : side * (fireKick * .016 + hurt * .07);
  const brace = (motion.cover?.side ?? 0) * crouch;
  const shear = -(lean * (.023 + .041 * run) + turn * .024 + brace * .049) - (hero ? side * hurt * .052 : 0);
  const breadth = 1 - turn ** 2 * (organic ? .095 : .045) + crouch * .035;
  const pitch = forward * (hero ? -1 : 1);
  const stretch = 1 + breathing * .011 - (motion.gait?.bob ?? 0) - .15 * crouch
    - run * (.036 + .024 * pitch) - .013 * Math.abs(forward)
    + (hero ? -fireKick * .013 - hurt * .045 : airborne ? 0 : hurt * .023);
  ctx.translate(0, ground);
  ctx.rotate(rotation);
  ctx.transform(breadth, 0, shear, stretch, 0, 0);
  ctx.translate(0, -ground - (airborne ? fireKick * .72 + hurt * 2.3 : 0));
  const limbs: LimbPose = {
    lean, stride, turn, crouch, breathing, hurt, recoil: fireKick, aim: motion.posture?.aim ?? 0,
    grip: localGrip(grip.grip, ground, rotation, shear, stretch, breadth),
    offGrip: localGrip(offGrip, ground, rotation, shear, stretch, breadth),
  };
  // The vector cast remains playable while textures decode or if loading fails.
  if (!illustrated(ctx, entity, motion, animationTime, warning, ground, fireAge, limbs)) {
    ctx.save();
    ctx.translate(0, ground - (hero ? 23 : boss || marshal ? 18 : airborne ? 25 : 16));
    if (type === 'enforcer') {
      shape(ctx, '#342640', [-9,-13,-19,-7,-22,1,-15,6,-12,15,-5,9,5,9,13,16,15,6,22,1,19,-7,9,-13], color);
      line(ctx, color, [-20,0,-14,-4,-10,-3], 1);
      line(ctx, color, [20,0,14,-4,10,-3], 1);
    }
    if (hero) {
      heroBack(ctx, animationTime, weapon, fireKick, Boolean(motion.dueling), motion.gait);
    } else if (boss || marshal) {
      const step = animationTime ? Math.sin(Number(entity.data.age ?? 0) * (marshal ? 8 : 4)) : 0;
      bossArmor(ctx, marshal, phase, color, step, warning > 0 && motion.reduced ? .85 : charge, fireKick * .55);
    } else if (type === 'sniper') {
      sniper(ctx);
    } else if (type === 'charger') {
      charger(ctx, Boolean(entity.data.charging));
    } else if (type === 'rider') {
      rider(ctx, animationTime);
    } else if (type === 'robot' || type === 'drone' || type === 'explosive') {
      if (animationTime) ctx.translate(0, Math.sin(animationTime * 8 + entity.id) * 1.4);
      robot(ctx, type === 'explosive' ? '#ffd384' : color, type !== 'robot');
      if (type === 'explosive') {
        shape(ctx, '#b8494f', [-8,6,-4,4,4,4,8,6,6,11,-6,11], '#ffd191');
        disk(ctx, 0, 7, warning > 0 ? 2.1 + Math.sin(animationTime * 38) : 1.6, '#ffeeae');
      }
    } else {
      gunslinger(ctx, color);
    }
    ctx.restore();
  }
  ctx.restore();
  if (hero) {
    drawGun(ctx, weapon, entity.pos, s, time, discharge, reduced, Math.PI, target);
    if (weapon === 'dual') drawGun(ctx, 'left', entity.pos, s, time, discharge, reduced, Math.PI, target);
  } else if (type !== 'charger' && type !== 'explosive') {
    const mounted = boss || marshal || type === 'sniper' || type === 'drone' || type === 'rider';
    const barrels = boss && phase > 1 ? ['port', 'boss', 'starboard'] : [type];
    const armed = mounted || warning > 0 || fireAge < .2;
    for (const barrel of barrels) {
      if (armed) drawGun(ctx, barrel, entity.pos, s, time, discharge, reduced, rest, target, true);
    }
  }
  ctx.restore();

  if (boss || marshal) {
    const barY = y + entity.radius * 1.65 + 4;
    ctx.fillStyle = '#201728';
    ctx.fillRect(x - 43, barY, 86, 5);
    ctx.fillStyle = color;
    ctx.fillRect(x - 42, barY + 1, 84 * Math.max(0, entity.hp / entity.maxHp), 3);
    if (boss) {
      ctx.fillStyle = '#201728';
      ctx.fillRect(x - 15, barY, 2, 5);
      ctx.fillRect(x + 13, barY, 2, 5);
    }
    if (warning > 0) {
      ctx.save();
      const progress = motion.reduced ? 1 : charge;
      const r = entity.radius * (1.3 + .2 * progress);
      const start = Math.PI * .24;
      const end = Math.PI * .76;
      ctx.globalAlpha = .55;
      ctx.beginPath();
      ctx.strokeStyle = color;
      ctx.lineWidth = 1.2;
      ctx.arc(x, y, r, start, end);
      ctx.stroke();
      ctx.beginPath();
      ctx.globalAlpha = .96;
      ctx.lineWidth = 2;
      ctx.arc(x, y, r, Math.PI / 2 - (Math.PI / 2 - start) * progress, Math.PI / 2 + (end - Math.PI / 2) * progress);
      ctx.stroke();
      ctx.restore();
    }
  }
}

/** Open brackets, distinct from the numbered Duel marks. */
function focusMark(ctx: CanvasRenderingContext2D, entity: Entity, time: number, reduced: boolean): void {
  const { x, y } = entity.pos;
  const r = Math.max(15, entity.radius * 1.5) + (reduced ? 0 : Math.sin(time * 7) * 1.3);
  const arm = r * .42;
  ctx.save();
  ctx.lineJoin = 'round';
  for (const [width, color] of [[4.5, '#10202a'], [2, TEAL]] as const) {
    for (const sx of [-1, 1]) {
      for (const sy of [-1, 1]) {
        line(ctx, color, [x + sx * (r - arm), y + sy * r, x + sx * r, y + sy * r, x + sx * r, y + sy * (r - arm)], width);
      }
    }
  }
  ctx.restore();
}

function targetMark(
  ctx: CanvasRenderingContext2D,
  entity: Entity,
  elapsed: number,
  order: number,
  reduced: boolean,
): void {
  const { x, y } = entity.pos;
  const locking = reduced ? 0 : (1 - Math.min(1, elapsed / .2)) ** 2;
  const r = entity.radius * 1.45 + 5 + locking * 21;
  ctx.save();
  ctx.translate(x, y);
  disk(ctx, 0, 0, r - 3, '#9b482737');
  ctx.lineWidth = 1;
  ctx.rotate(-locking * .48);
  if (reticle.complete && reticle.naturalWidth) {
    const half = r * 1.28;
    ctx.drawImage(reticle, -half, -half, 2 * half, 2 * half);
  } else {
    ctx.strokeStyle = '#ffbf78';
    ctx.lineWidth = 1.85 + locking;
    for (let quarter = 0; quarter < 4; quarter++) {
      ctx.beginPath();
      ctx.arc(0, 0, r, -.57, .57);
      ctx.stroke();
      line(ctx, '#fff0bd', [r - 5, 0, r + 5, 0], 1.85);
      ctx.rotate(Math.PI / 2);
    }
  }
  ctx.restore();
  const plateY = Math.max(12, y - r - 5);
  shape(ctx, '#44252f', [x, plateY - 10, x + 10, plateY, x, plateY + 10, x - 10, plateY], GOLD);
  ctx.save();
  ctx.fillStyle = '#fff0bd';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.font = 'bold 10px monospace';
  ctx.fillText(String(order + 1), x, plateY);
  ctx.restore();
}

function duelGrade(ctx: CanvasRenderingContext2D, strength: number, view: Viewport): void {
  ctx.save();
  ctx.globalAlpha = strength;
  const vignette = ctx.createRadialGradient(200, 320, 153, 200, 320, 416);
  vignette.addColorStop(0, '#120b1b00');
  vignette.addColorStop(.7, '#2211276a');
  vignette.addColorStop(1, '#120b1bea');
  ctx.fillStyle = vignette;
  ctx.fillRect(0, view.top, 400, view.bottom - view.top);
  const letterbox = Math.round(14 * strength);
  ctx.fillStyle = '#170e1b';
  ctx.fillRect(0, view.top, 400, letterbox);
  ctx.fillRect(0, view.bottom - letterbox, 400, letterbox);
  const trim = '#eab07fb2';
  const inset = (1 - strength) * 29;
  line(ctx, trim, [0, 105, 28, 105, 43, 90, 142 - inset, 90]);
  line(ctx, trim, [400, 105, 372, 105, 357, 90, 258 + inset, 90]);
  line(ctx, trim, [0, 602, 27, 602, 45, 621, 106 - inset, 621]);
  line(ctx, trim, [400, 602, 373, 602, 355, 621, 294 + inset, 621]);
  ctx.restore();
}

function duelEntrance(ctx: CanvasRenderingContext2D, hero: Hero, elapsed: number, weapon: GameState["weapon"]): void {
  const { x, y } = hero.pos;
  const p = elapsed / .44;
  const fade = (1 - p) ** 2;
  const radius = 30 + 405 * (1 - (1 - p) ** 2);
  ctx.save();
  ctx.globalAlpha = .5 * fade;
  ctx.strokeStyle = '#ffbf83';
  ctx.lineWidth = 2.4;
  ctx.beginPath();
  ctx.arc(x, y, radius, 0, TAU);
  ctx.stroke();
  ctx.globalAlpha = .2 * fade;
  ctx.beginPath();
  ctx.arc(x, y, radius * .82, 0, TAU);
  ctx.stroke();
  line(ctx, '#ffb77c', [0, y, x - 24, y]);
  line(ctx, '#ffb77c', [x + 24, y, 400, y]);
  ctx.globalAlpha = .35 * fade;
  actor(ctx, { ...hero, pos: { x: x - p * 14, y: y + p * 10 } }, 0, { weapon });
  ctx.restore();
}

function shot(ctx: CanvasRenderingContext2D, entity: Entity): void {
  const friendly = entity.kind === 'bullet';
  const powered = friendly && entity.data.powerShot === true;
  const { x, y } = entity.pos;
  const length = Math.hypot(entity.vel.x, entity.vel.y) || 1;
  const rifle = friendly && entity.data.weapon === 'carbine';
  const shotgun = friendly && entity.data.weapon === 'shotgun';
  const twins = friendly && entity.data.weapon === 'dual';
  const trail = Math.min(Number(entity.data.travel ?? Infinity), rifle ? 30 : shotgun ? 9 : powered ? 23 : friendly ? 14 : 9);
  const dx = (entity.vel.x / length) * trail;
  const dy = (entity.vel.y / length) * trail;
  const color = rifle ? '#bde7ff' : shotgun ? '#eeb283' : twins ? '#71ffbf' : powered ? GOLD : friendly ? TEAL : '#ff996f';
  const halo = powered ? '#fbb66157' : friendly ? '#67eebc39' : '#fd825849';
  line(ctx, halo, [x - dx, y - dy, x, y], entity.radius * 1.85);
  line(ctx, color, [x - dx * .46, y - dy * .46, x, y], entity.radius * 1.25);
  disk(ctx, x, y, entity.radius * .59, '#fff4d6');
}

function pickup(ctx: CanvasRenderingContext2D, item: Pickup, time: number): void {
  const { x, y } = item.pos;
  const s = item.radius * (1 + Math.sin(time * 8) * .09);
  const health = item.pickupType === 'health';
  const color = health ? '#9effb4' : item.pickupType === 'xp' ? TEAL : GOLD;
  ctx.lineWidth = 1.35;
  shape(ctx, '#1c313d', [x,y-s,x+s,y,x,y+s,x-s,y], color);
  if (health) {
    line(ctx, color, [x - s * .43,y,x + s * .43,y], 2);
    line(ctx, color, [x,y - s * .43,x,y + s * .43], 2);
  } else {
    disk(ctx, x, y, s * .26, color);
  }
}

// The simulation removes what passes Vesper near the bottom of the scene. Fade
// it out first when the extra foreground would show it vanish.
function departure(y: number, view: Viewport): number {
  if (view.bottom <= SCENE_HEIGHT) return 1;
  return Math.max(0, Math.min(1, (682 - y) / 26));
}

interface Effect {
  event: GameEvent;
  at: number;
}

interface CriticalShot {
  origin: Vec2;
  target: Vec2;
  delay: number;
  image?: Enemy;
}

interface Salvo {
  at: number;
  shots: CriticalShot[];
}

function criticalShot(ctx: CanvasRenderingContext2D, shot: CriticalShot, age: number, reduced: boolean): void {
  const { origin, target, delay, image } = shot;
  const local = age - delay;
  const distance = Math.hypot(target.x - origin.x, target.y - origin.y);
  const flight = .05 + distance / 9100;
  const impact = local - flight;
  ctx.save();
  if (!reduced && image && impact < .23) {
    ctx.globalAlpha = .4 * (1 - Math.max(0, impact) / .23);
    actor(ctx, { ...image, pos: target, data: { ...image.data, telegraph: 0 } }, 0);
  }
  if (age < .095) {
    ctx.globalAlpha = .63 * (1 - age / .095);
    disk(ctx, target.x, target.y, 3.8, '#ffe1a4');
  }
  if (!reduced && local >= 0 && impact < .14) {
    const tip = Math.min(1, local / flight);
    const tail = Math.max(0, (local - .065) / (flight + .08));
    const dx = target.x - origin.x;
    const dy = target.y - origin.y;
    if (tip > tail) {
      const trail = [origin.x + dx * tail, origin.y + dy * tail, origin.x + dx * tip, origin.y + dy * tip];
      ctx.globalAlpha = Math.max(0, .9 - Math.max(0, impact) * 5);
      line(ctx, '#a35c725b', trail, 12);
      line(ctx, '#fdae7794', trail, 5);
      line(ctx, '#fff3c9', trail, 1.65);
      disk(ctx, trail[2], trail[3], 3, '#fff4d6');
    }
    if (local < .07) {
      ctx.globalAlpha = .77 * (1 - local / .07);
      const { x, y } = origin;
      shape(ctx, '#fff0bd', [x - 11,y,x - 3,y - 3,x,y - 13,x + 3,y - 3,x + 11,y,x + 3,y + 3,x,y + 8,x - 3,y + 3]);
    }
  }
  const impactAge = reduced ? age : impact;
  if (impactAge >= 0 && impactAge < .33) {
    const progress = impactAge / .33;
    const radius = reduced ? 17 : 8 + 34 * (1 - (1 - progress) ** 2);
    const { x, y } = target;
    ctx.globalAlpha = .83 * (1 - progress);
    ctx.strokeStyle = '#ffc386';
    ctx.lineWidth = 2.2 * (1 - progress);
    ctx.beginPath();
    ctx.arc(x, y, radius, 0, TAU);
    ctx.stroke();
    if (!reduced) {
      for (let i = 0; i < 9; i++) {
        const angle = TAU * (i / 9 + unit(i + 11) * .1);
        const reach = radius * (.65 + unit(i + 7) * .65);
        const ax = Math.cos(angle) * reach;
        const ay = Math.sin(angle) * reach;
        line(ctx, i % 3 ? '#ffb578' : '#fff1be', [x + ax * .56, y + ay * .56, x + ax, y + ay], 1.6);
      }
    }
    ctx.globalAlpha = .84 * (1 - progress);
    const blade = reduced ? 6 : 12 * (1 - progress) + 4;
    line(ctx, '#fff4c4', [x - blade, y - blade, x + blade, y + blade], 1.7);
    line(ctx, '#fff4c4', [x - blade, y + blade, x + blade, y - blade], 1.7);
  }
  ctx.restore();
}

export class Scene {
  shakeEnabled = true;
  private kickAt = -Infinity;
  private kick = 0;
  private shake(time: number, strength: number): void {
    if (this.shakeEnabled && (time - this.kickAt > .105 || strength >= this.kick)) {
      this.kickAt = time;
      this.kick = strength;
    }
  }
  private spectacle = new Spectacle();
  private fallen = new Fallen();
  private impacts = new Impacts();
  private gait = new GroundGait();
  private postures = new Postures();
  private actors = new Set<number>();
  private effects: Effect[] = [];
  private marks = new Map<number, { elapsed: number; image?: Enemy }>();
  private salvo: Salvo | null = null;
  private lastHeroShot = -Infinity;
  private duelEndedAt = -Infinity;
  private duelBonus = 0;
  private terminalStartedAt: number | null = null;
  private reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');

  reset(): void {
    this.kickAt = -Infinity;
    this.spectacle.reset();
    this.fallen.reset();
    this.impacts.reset();
    this.gait.reset();
    this.postures.reset();
    this.actors.clear();
    this.effects = [];
    this.marks.clear();
    this.salvo = null;
    this.lastHeroShot = -Infinity;
    this.duelEndedAt = -Infinity;
    this.terminalStartedAt = null;
  }

  ingest(state: GameState): void {
    this.spectacle.ingest(state);
    this.fallen.ingest(state);
    this.impacts.ingest(state);
    for (const event of state.events) {
      if (event.type === 'heroHit' || event.type === 'explosion') this.shake(state.time, 3);
      if (event.type === 'critical') this.shake(state.time, 2.4);
      if (event.type === 'kill' && ['boss', 'marshal'].includes(String(event.data?.enemyType))) this.shake(state.time, 5);
    }
    const hero = state.entities.find(({ kind }) => kind === 'hero');
    const discharge = hero?.data.discharge as Discharge | undefined;
    if (discharge && discharge.at > this.lastHeroShot) {
      this.lastHeroShot = discharge.at;
      this.shake(discharge.at, gunShake(state.weapon));
    }
    const hits = state.events.filter(({ type, pos }) => type === 'critical' && pos);
    if (hero && hits.length) {
      const step = Math.min(.058, .2 / Math.max(1, hits.length - 1));
      const origin = muzzlePoint(hero.pos, hero.radius, state.weapon);
      this.salvo = {
        at: state.time,
        shots: hits.map((event, index) => ({
          origin, target: event.pos!, delay: index * step,
          image: this.marks.get(Number(event.data?.id))?.image,
        })),
      };
    }
    for (const event of state.events) {
      if (event.type === 'mark') {
        this.marks.set(Number(event.data?.id), { elapsed: Math.max(0, state.duelDuration - state.duelRemaining) });
      } else if (event.type === 'duelStart' || event.type === 'duelEnd') {
        this.marks.clear();
        if (event.type === 'duelEnd') {
          this.duelEndedAt = state.time;
          this.duelBonus = Number(event.data?.scoreBonus ?? 0);
        }
      } else if (event.type !== 'impact' && event.type !== 'critical' && event.type !== 'hit' && (event.pos || event.type === 'heroHit')) {
        this.effects.push({ event, at: state.time });
      }
    }
    if (state.duelRemaining > 0) {
      for (const entity of state.entities) {
        const mark = this.marks.get(entity.id);
        if (mark && (entity.kind === 'enemy' || entity.kind === 'boss')) {
          mark.image = { ...entity, pos: { ...entity.pos } } as Enemy;
        }
      }
    }
    if (this.effects.length > 96) this.effects.splice(0, this.effects.length - 96);
  }

  render(ctx: CanvasRenderingContext2D, state: GameState, level: number, view: Viewport = SCENE_VIEW): void {
    const reduced = this.reducedMotion.matches;

    if (state.phase !== 'playing') this.terminalStartedAt ??= performance.now();
    const terminalAge = this.terminalStartedAt === null ? 0 : (performance.now() - this.terminalStartedAt) / 1000;
    ctx.save();
    const age = state.time + terminalAge - this.kickAt;
    if (this.shakeEnabled && !reduced && state.duelRemaining <= 0 && age >= 0 && age < .16) {
      const force = this.kick * (1 - age / .16) ** 2;
      ctx.translate(Math.sin(age * 119) * force * .55, Math.cos(age * 87) * force);
      ctx.fillStyle = '#140e1b';
      ctx.fillRect(-6, view.top - 6, 412, view.bottom - view.top + 12);
    }
    drawLandscape(ctx, reduced ? 0 : state.time, level, view);
    this.fallen.render(ctx, state, reduced, terminalAge);
    const dueling = state.duelRemaining > 0;
    const elapsed = Math.max(0, state.duelDuration - state.duelRemaining);
    const salvoAge = this.salvo ? state.time - this.salvo.at + terminalAge : Infinity;
    const strength = dueling
      ? reduced ? 1 : Math.min(1, elapsed / .2) ** .65
      : reduced ? 0 : Math.max(0, 1 - (state.time - this.duelEndedAt + terminalAge) / .42);
    if (strength > 0) {
      ctx.globalAlpha = strength;
      ctx.fillStyle = '#67382965';
      ctx.fillRect(0, view.top, 400, view.bottom - view.top);
      ctx.globalAlpha = 1;
    }
    this.actors.clear();
    for (const entity of state.entities) {
      switch (entity.kind) {
        case 'cover': cover(ctx, entity); break;
        case 'hero': {
          this.actors.add(entity.id);
          actor(ctx, entity as Hero, state.time, {
            posture: this.postures.sample(entity.id, state.time, entity.pos, entity.radius,
              entity.data.aimPoint as Vec2 | undefined, reduced, false),
            gait: this.gait.sample(entity.id, state.time, entity.pos, entity.radius, 'vesper', reduced, entity.radius * 49 / 12),
            reduced,
            weapon: state.weapon,
            dueling,
          });
          if (state.shield > 0) {
            ctx.save();
            ctx.globalAlpha = .33 + .29 * state.shield / state.maxShield;
            ctx.beginPath();
            ctx.ellipse(entity.pos.x, entity.pos.y, entity.radius * 1.55, entity.radius * 1.82, 0, Math.PI * .07, Math.PI * .93, true);
            ctx.strokeStyle = TEAL;
            ctx.lineWidth = 1.65;
            ctx.stroke();
            ctx.restore();
          }
          break;
        }
        case 'enemy':
        case 'boss': {
          const enemy = entity as Enemy;
          const pose = readCoverPose(enemy);
          this.actors.add(entity.id);
          ctx.save();
          ctx.globalAlpha = departure(enemy.pos.y, view);
          actor(ctx, enemy, state.time, { reduced, cover: reduced ? undefined : pose,
            posture: this.postures.sample(entity.id, state.time, entity.pos, entity.radius,
              entity.data.telegraph ? entity.data.aimPoint as Vec2 | undefined : undefined,
              reduced, pose.phase === 'shelter', pose.side * pose.crouch),
            gait: this.gait.sample(entity.id, state.time, entity.pos, entity.radius,
              enemy.enemyType, reduced, enemy.radius * enemyWidth(enemy.enemyType) / (enemy.kind === 'boss' ? 16 : 12)),
          });
          ctx.restore();
          break;
        }

        case 'pickup':
          ctx.save();
          ctx.globalAlpha = departure(entity.pos.y, view);
          pickup(ctx, entity as Pickup, state.time);
          ctx.restore();
          break;
      }
    }
    // The projected muzzle can be above the actor's centre. Draw shots after
    // the sprites so depth sorting cannot hide the first frames of flight.
    for (const entity of state.entities) {
      if (entity.kind === 'bullet' || entity.kind === 'enemyBullet') shot(ctx, entity);
    }
    this.gait.retain(this.actors);
    this.postures.retain(this.actors);
    ctx.save();
    this.impacts.render(ctx, state, reduced, terminalAge);
    ctx.restore();
    const focus = dueling || state.targetId === undefined ? undefined : state.entities.find(({ id }) => id === state.targetId);
    if (focus) focusMark(ctx, focus, state.time, reduced);
    if (strength > 0) duelGrade(ctx, strength, view);
    if (dueling) {
      if (!reduced && elapsed < .44) {
        const hero = state.entities.find(({ kind }) => kind === 'hero');
        if (hero) duelEntrance(ctx, hero as Hero, elapsed, state.weapon);
      }
      for (const entity of state.entities) {
        const order = state.markedIds.indexOf(entity.id);
        const mark = this.marks.get(entity.id);
        if (order >= 0) targetMark(ctx, entity, elapsed - (mark?.elapsed ?? 0), order, reduced);
      }
    }
    const bonusAge = state.time - this.duelEndedAt + terminalAge;
    if (this.duelBonus > 0 && bonusAge < 1.25) {
      ctx.save();
      ctx.globalAlpha = Math.min(1, (1.25 - bonusAge) * 4);
      ctx.textAlign = 'center';
      ctx.font = 'bold 18px sans-serif';
      ctx.lineWidth = 5;
      ctx.strokeStyle = '#21142b';
      ctx.fillStyle = GOLD;
      const label = `DUEL  +${this.duelBonus} PTS`;
      ctx.strokeText(label, 200, 125);
      ctx.fillText(label, 200, 125);
      ctx.restore();
    }
    if (this.salvo) {
      if (salvoAge > .7) this.salvo = null;
      else for (const shot of this.salvo.shots) criticalShot(ctx, shot, salvoAge, reduced);
    }
    this.spectacle.render(ctx, state, reduced, terminalAge);
    this.effects = this.effects.filter(({ at }) => state.time - at < .43);
    for (const { event, at } of this.effects) {
      const t = Math.max(0, state.time - at) / .43;
      const pos = event.pos;
      if (event.type === 'heroHit') {
        ctx.globalAlpha = (1 - t) * .7;
        ctx.strokeStyle = '#fd5871';
        ctx.lineWidth = 12 * (1 - t);
        ctx.strokeRect(0, view.top, 400, view.bottom - view.top);
        ctx.globalAlpha = 1;
      }
      if (!pos) continue;
      const { x, y } = pos;
      const special = event.type === 'special';
      const blast = event.type === 'explosion';
      const debris = event.type === 'coverBreak';
      const burst = event.type === 'kill' || event.type === 'bossPhase' || blast || debris;
      if (event.type === 'ricochet') {
        const to = event.data?.to as Vec2 | undefined;
        if (to && Number.isFinite(to.x) && Number.isFinite(to.y)) {
          ctx.globalAlpha = .74 * (1 - t);
          line(ctx, '#b9fff0', [x, y, to.x, to.y], 1.8);
          disk(ctx, to.x, to.y, 3 * (1 - t), '#e4fff0');
        }
      }
      const color = debris ? '#d5a283' : blast ? '#ffad70' : special || event.type === 'pickup' ? TEAL : burst ? PINK : GOLD;
      const radius = special || blast
        ? Number(event.data?.radius ?? 85) * Math.max(.02, t ** .62)
        : 6 + (burst ? 27 : 14) * t;
      ctx.globalAlpha = Math.max(0, (1 - t) * (special ? .85 : .7));
      ctx.strokeStyle = color;
      ctx.lineWidth = special ? 3.5 * (1 - t) : 1;
      ctx.beginPath();
      if ((special || blast) && event.data?.center) {
        const center = event.data.center as Vec2;
        const range = Number(event.data.range) * Math.max(.02, t ** .62);
        for (let i = 0; i <= 56; i++) {
          const angle = TAU * i / 56;
          const point = roads[level].project({
            x: center.x + range * Math.cos(angle), y: center.y + range * Math.sin(angle),
          });
          ctx.lineTo(point.x, point.y);
        }
      } else {
        ctx.arc(x, y, radius, 0, TAU);
      }
      ctx.stroke();
      if (debris && !reduced) {
        for (let i = 1; i <= 8; i++) {
          const angle = TAU * unit(i + 45);
          const range = (10 + 26 * unit(i + 57)) * t;
          const dx = Math.cos(angle) * range;
          const dy = Math.sin(angle) * range + t * t * 7;
          const material = event.data?.coverType === 'crate' ? '#b77b64' : '#9d8bad';
          line(ctx, material, [x + dx, y + dy, x + dx + Math.cos(angle + t) * 5, y + dy + 3], 2.6);
          ctx.globalAlpha = .15 * (1 - t);
          disk(ctx, x + dx * .8, y + dy * .8, 2.5 + t * 3, '#d9ac8a');
          ctx.globalAlpha = .65 * (1 - t);
        }
      } else if (special || burst) {
        for (let i = 1; i <= 12; i++) {
          const angle = TAU * i / 12;
          const distance = radius * (.65 + unit(i) * .6);
          disk(ctx, x + Math.cos(angle) * distance, y + Math.sin(angle) * distance, (1 - t) * 1.7, i % 3 ? color : GOLD);
        }
      }
      ctx.globalAlpha = 1;
    }
    ctx.restore();
  }
}
