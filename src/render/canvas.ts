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

const THEMES = [
  ['#20132d', '#a54860', '#ffd3a0', '#4b2948', '#29203b'],
  ['#171c37', '#476b80', '#b6e8df', '#293752', '#20253e'],
  ['#2b1539', '#9d4c77', '#f7a8be', '#592747', '#30213f'],
  ['#101d2d', '#317991', '#a3f6eb', '#204a61', '#172b43'],
  ['#250f33', '#864e9e', '#e4a5f8', '#51264a', '#2d2042'],
  ['#25162d', '#993e57', '#ff9e7d', '#522140', '#2d1b3d'],
] as const;

const backdrops = new Map<number, HTMLCanvasElement>();
function backdrop(level: number): HTMLCanvasElement {
  const previous = backdrops.get(level);
  if (previous) return previous;

  const image = document.createElement('canvas');
  image.width = 400;
  image.height = 700;
  const ctx = image.getContext('2d')!;
  const cover = level < 0;
  const theme = THEMES[Math.max(0, level)] ?? THEMES[0];
  const [skyDark, skyLight, sun, mesa, ground] = theme;
  const horizon = cover ? 422 : 168;
  const sunX = cover ? 196 : 300;
  const sunY = cover ? 315 : 108;
  const sunRadius = cover ? 102 : 48;

  const sky = ctx.createLinearGradient(0, 0, 0, horizon);
  sky.addColorStop(0, skyDark);
  sky.addColorStop(.64, skyLight);
  sky.addColorStop(1, sun);
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, 400, horizon + 4);
  for (let i = 1; i < 80; i++) {
    ctx.globalAlpha = .15 + unit(i * 3) * .5;
    disk(ctx, unit(i * 5) * 400, unit(i * 7) * (horizon - 22), .45 + unit(i * 9) * .9, sun);
  }
  ctx.globalAlpha = 1;

  ctx.save();
  ctx.beginPath();
  ctx.arc(sunX, sunY, sunRadius, 0, TAU);
  ctx.clip();
  const sunset = ctx.createLinearGradient(0, sunY - sunRadius, 0, sunY + sunRadius);
  sunset.addColorStop(0, '#fff0c1');
  sunset.addColorStop(.5, sun);
  sunset.addColorStop(1, skyLight);
  ctx.fillStyle = sunset;
  ctx.fillRect(sunX - sunRadius, sunY - sunRadius, 2 * sunRadius, 2 * sunRadius);
  for (let i = 1; i < 13; i++) {
    const y = sunY - sunRadius + i * (2 * sunRadius / 13);
    ctx.fillStyle = skyLight;
    ctx.globalAlpha = .19 + i / 24;
    ctx.fillRect(sunX - sunRadius, y, 2 * sunRadius, .75 + i * .24);
  }
  ctx.restore();

  const ridge = (x: number, y: number, w: number, h: number, color: string): void => {
    shape(ctx, color, [x, y, x + w * .11, y - h * .33, x + w * .25, y - h * .43,
      x + w * .38, y - h, x + w * .61, y - h, x + w * .67, y - h * .87, x + w * .79,
      y - h * .87, x + w * .88, y - h * .32, x + w, y]);
    line(ctx, '#eb926443', [x + w * .26, y - h * .46, x + w * .68, y - h * .46, x + w * .8, y - h * .4]);
    line(ctx, '#eb926438', [x + w * .36, y - h * .76, x + w * .63, y - h * .76]);
  };
  ridge(-75, horizon, 245, cover ? 127 : 51, mesa);
  ridge(229, horizon, 251, cover ? 145 : 65, mesa);
  ridge(-17, horizon, 157, cover ? 68 : 35, ground);

  // The town combines false-front storefronts and spot-lit relay towers.
  for (let i = 0; i < 17; i++) {
    const x = i * 25 - 8;
    const spread = unit(i + 127 + level * 10);
    const tall = cover ? 14 + spread * 62 : 10 + spread * (level > 2 ? 68 : 34);
    const y = horizon - tall;
    const w = 15 + unit(i * 2) * 15;
    shape(ctx, '#1d172b', [x, horizon, x, y + 6, x + 3, y + 6, x + 3, y, x + w - 3, y,
      x + w - 3, y + 6, x + w, y + 6, x + w, horizon]);
    line(ctx, i % 2 ? '#f0919b7a' : '#76ffd874', [x + 2, y + 9, x + w - 2, y + 9]);
    if (i % 3 === 0) line(ctx, '#292135', [x + w / 2, y, x + w / 2, y - 10 - spread * 15]);
    for (let j = 0; y + 14 + j * 7 < horizon - 3; j++) {
      ctx.fillStyle = unit(i + j) > .42 ? '#f7a66baa' : '#69d1b095';
      ctx.fillRect(x + 5, y + 14 + j * 7, 2, 2);
      ctx.fillRect(x + w - 7, y + 14 + j * 7, 2, 2);
    }
  }

  const dirt = ctx.createLinearGradient(0, horizon, 0, 700);
  dirt.addColorStop(0, ground);
  dirt.addColorStop(1, '#100d1c');
  ctx.fillStyle = dirt;
  ctx.fillRect(0, horizon, 400, 700 - horizon);
  shape(ctx, '#231d32', [175, horizon, 225, horizon, 400, 700, 0, 700]);
  line(ctx, '#b078745a', [172, horizon, -10, 700]);
  line(ctx, '#b078745a', [228, horizon, 410, 700]);
  line(ctx, '#805d674e', [188, horizon, 125, 700]);
  line(ctx, '#805d674e', [212, horizon, 275, 700]);
  for (let i = 1; i < 30; i++) {
    const progress = (i / 29) ** 2.9;
    const y = horizon + progress * (700 - horizon);
    line(ctx, '#c3788042', [200 - 30 - progress * 170, y, 200 + 30 + progress * 170, y]);
  }
  for (let i = 1; i < 780; i++) {
    const x = unit(i * 2) * 400;
    const y = (i % 5 === 0 ? 0 : horizon) + unit(i * 3) * (i % 5 === 0 ? horizon : 700 - horizon);
    ctx.fillStyle = i % 3 ? '#f5b2a01b' : '#0c092850';
    ctx.fillRect(x, y, .5 + unit(i * 4) * 4, .45 + unit(i * 5) * .75);
  }
  backdrops.set(level, image);
  return image;
}

export function drawBackground(ctx: CanvasRenderingContext2D, time: number, level = -1): void {
  ctx.drawImage(backdrop(level), 0, 0);
  for (let i = 1; i < 31; i++) {
    const x = (unit(i * 8) * 400 + time * (8 + unit(i * 2) * 22)) % 400;
    const y = (level < 0 ? 285 : 150) + unit(i * 4) * (level < 0 ? 350 : 540);
    ctx.globalAlpha = .09 + unit(i) * .32;
    line(ctx, i % 3 === 0 ? TEAL : GOLD, [x, y, x + 2 + unit(i * 7) * 7, y + .5]);
  }
  ctx.globalAlpha = 1;
}

// Vesper's silhouette combines dusty fabric, hard-surface augments, and a cyan visor.
function gunslinger(ctx: CanvasRenderingContext2D, hero: boolean, color: string, portrait = false): void {
  const outline = hero ? '#8a6673' : '#b25e66';
  const coat = hero ? '#513244' : '#693648';
  const shade = hero ? '#282238' : '#3c253d';
  ctx.lineWidth = portrait ? .4 : .65;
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
  if (portrait) {
    line(ctx, '#ce9773', [-9,14,-7,10,-6,4], .45);
    line(ctx, '#c48677', [7,-7,12,-4,14,3], .48);
    line(ctx, '#a26565', [10,6,13,15,12,17], .5);
    for (let i = 0; i < 7; i++) {
      disk(ctx, -8 + unit(i * 3) * 4, -2 + i * 1.45, .22, '#d6a28d');
    }
    const scarf = ctx.createLinearGradient(-18, -1, 0, -6);
    scarf.addColorStop(0, '#542c4c');
    scarf.addColorStop(1, '#e4847a');
    ctx.fillStyle = scarf;
    ctx.beginPath();
    ctx.moveTo(2, -8);
    ctx.quadraticCurveTo(-8, -8, -13, -5);
    ctx.quadraticCurveTo(-18, -2, -24, -4);
    ctx.quadraticCurveTo(-19, 2, -12, -1);
    ctx.quadraticCurveTo(-4, -5, 2, -5);
    ctx.fill();
    line(ctx, '#f0a08a', [1,-7,-6,-6,-13,-4,-19,-3], .4);
  }
}

export function drawCover(ctx: CanvasRenderingContext2D, time: number, level = -1): void {
  drawBackground(ctx, time, level);
  if (level >= 0) return;
  ctx.save();
  ctx.translate(211, 383 + Math.sin(time * 1.6) * 1.45);
  ctx.scale(7.5, 7.5);
  ctx.shadowColor = '#1e112abf';
  ctx.shadowBlur = 18;
  gunslinger(ctx, true, TEAL, true);
  ctx.restore();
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

function heroBack(ctx: CanvasRenderingContext2D): void {
  const edge = '#8da5a2';
  ctx.lineWidth = .65;
  shape(ctx, '#191825', [-9,9,9,9,8,19,10,22,3,22,0,13,-3,22,-10,22,-8,18], edge);
  shape(ctx, '#27414a', [-6,-12,-12,-9,-16,-2,-12,7,-14,18,-8,16,-2,13,0,10,2,13,8,16,14,18,12,8,16,-2,12,-9,6,-12], edge);
  shape(ctx, '#385e61', [-11,-8,-6,-10,0,-8,6,-10,11,-8,10,-3,0,1,-10,-3]);
  shape(ctx, '#263242', [-9,-3,0,1,9,-3,9,3,5,12,0,9,-5,12,-9,3]);
  line(ctx, '#689b92', [-12,-5,-9,-4,0,-2,9,-4,12,-5], .9);
  line(ctx, TEAL, [-6,-7,-3,-5,0,-5,3,-5,6,-7], 1.15);
  line(ctx, '#667e83', [0,-1,0,8], .75);
  line(ctx, '#ba866f', [-8,5,-4,6,4,6,8,5], 1);
  shape(ctx, '#526977', [-15,-5,-15,-10,-12,-12,-10,-9,-11,-4,-14,-2], edge);
  shape(ctx, '#526977', [15,-5,15,-10,12,-12,10,-9,11,-4,14,-2], edge);
  line(ctx, TEAL, [13,-10,14,-7], .95);
  line(ctx, TEAL, [-13,-10,-14,-7], .95);
  shape(ctx, '#373144', [-12,-14,-9,-18,-5,-18,-4,-23,4,-23,6,-18,10,-18,12,-14,8,-11,-8,-11], '#cea389');
  shape(ctx, '#5e5760', [-9,-15,-5,-16,5,-16,9,-15,6,-12,-6,-12]);
  shape(ctx, '#2b2639', [-4,-22,-1,-21,3,-22,4,-18,-4,-18]);
  line(ctx, TEAL, [-5,-16,5,-16], .7);
}

function sniper(ctx: CanvasRenderingContext2D, angle: number): void {
  ctx.lineWidth = .8;
  shape(ctx, '#49394d', [-7,-11,6,-11,12,-5,9,3,7,10,5,16,-7,16,-9,10,-10,2,-13,-5], '#b68eae');
  shape(ctx, '#9c78a9', [-10,-5,-5,-11,6,-10,11,-4,9,0,-6,1]);
  shape(ctx, '#27213c', [-7,-13,6,-13,8,-9,6,-4,-7,-4,-9,-8]);
  line(ctx, '#ef9dff', [-5,-8,6,-8], 1.1);
  ctx.save();
  ctx.rotate(-angle);
  shape(ctx, '#26213c', [7,-4,10,-5,12,16,10,19,7,18,8,7], '#d9a5bd');
  line(ctx, '#f4adff', [9,1,10,8,10,16], 1);
  disk(ctx, 10, 4, 1.5, '#fff2de');
  ctx.restore();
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
  ctx.lineWidth = 1;
  shape(ctx, '#120f20b0', [-w-4,-h,w+6,-h,w+7,h+8,-w-2,h+8]);
  shape(ctx, crate ? '#604251' : '#343347', [-w,-h,w,-h,w,h,-w,h], '#9f7680');
  if (crate) {
    for (let i = -1; i <= 1; i++) line(ctx, '#ad786d', [-w + 2, i * h * .45, w - 2, i * h * .45]);
    line(ctx, '#b78c7d', [-w + 2,h - 2,w - 2,-h + 2], 2.8);
    line(ctx, '#352840', [-w + 3,-h + 3,-w + 3,h - 3], 2.1);
    line(ctx, '#352840', [w - 3,-h + 3,w - 3,h - 3], 2.1);
  } else {
    shape(ctx, '#605570', [-w,-h,-w + 5,-h-4,w-5,-h-4,w,-h,w,h,-w,h], '#ab8893');
    line(ctx, '#443b52', [-w+4,0,w-4,0], h * .95);
    for (let i = -2; i <= 2; i++) {
      const px = i * w / 3;
      line(ctx, '#d6a86e', [px - h * .26, h * .36, px + h * .26, -h * .36], 2);
    }
  }
  if (damage > .15) line(ctx, '#241a2c', [-w,-h * .3,-w * .27,-h*.23,-w*.06,h*.42,w*.32,h], 1.5);
  if (damage > .55) line(ctx, '#251827', [w*.2,-h,w*.4,-h*.38,w*.22,h*.13,w*.7,h*.46], 1.8);
  ctx.restore();
}

function actor(ctx: CanvasRenderingContext2D, entity: Hero | Enemy, time: number): void {
  const hero = entity.kind === 'hero';
  const boss = entity.kind === 'boss';
  const phase = Number(entity.data.phase ?? 1);
  const color = hero ? TEAL : boss ? [GOLD, PINK, '#ec93ff'][phase - 1] ?? GOLD : PINK;
  const { x, y } = entity.pos;
  const s = entity.radius / (boss ? 16 : 12);
  const warning = Number(entity.data.telegraph ?? 0);
  const aim = Number(entity.data.aimAngle ?? 0);
  const type = hero ? '' : entity.enemyType;
  if (type === 'sniper' && warning > 0) {
    ctx.save();
    ctx.setLineDash([6, 8]);
    ctx.globalAlpha = .45 + .22 * Math.sin(time * 40);
    line(ctx, '#f8a6ff', [x, y, x + Math.sin(aim) * 800, y + Math.cos(aim) * 800], 1.4);
    ctx.restore();
  }
  if (type === 'charger' && warning > 0) {
    ctx.save();
    ctx.globalAlpha = .5 + .25 * Math.sin(time * 35);
    line(ctx, GOLD, [x - 16, y + 23, x, y + 36, x + 16, y + 23], 2);
    ctx.restore();
  }
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(s, s);
  ctx.fillStyle = '#100a18b0';
  ctx.beginPath();
  ctx.ellipse(1, 13, 14, 5, -.11, 0, TAU);
  ctx.fill();
  if (boss || type === 'enforcer' || type === 'marshal') {
    shape(ctx, '#342640', [-9,-13,-19,-7,-22,1,-15,6,-12,15,-5,9,5,9,13,16,15,6,22,1,19,-7,9,-13], color);
    line(ctx, color, [-20,0,-14,-4,-10,-3], 1);
    line(ctx, color, [20,0,14,-4,10,-3], 1);
  }
  if (hero) {
    heroBack(ctx);
  } else if (type === 'sniper') {
    sniper(ctx, aim);
  } else if (type === 'charger') {
    charger(ctx, Boolean(entity.data.charging));
  } else if (type === 'rider') {
    rider(ctx, time);
  } else if (type === 'robot' || type === 'drone' || type === 'explosive') {
    ctx.translate(0, Math.sin(time * 8 + entity.id) * 1.4);
    robot(ctx, type === 'explosive' ? '#ffd384' : color, type !== 'robot');
    if (type === 'explosive') {
      shape(ctx, '#b8494f', [-8,6,-4,4,4,4,8,6,6,11,-6,11], '#ffd191');
      disk(ctx, 0, 7, warning > 0 ? 2.1 + Math.sin(time * 38) : 1.6, '#ffeeae');
    }
  } else {
    gunslinger(ctx, false, type === 'marshal' ? GOLD : color);
    if (type === 'marshal') {
      shape(ctx, GOLD, [0,-5,1.3,-1.7,5,-1,2.4,1.2,3,4,0,2.2,-3,4,-2.4,1.2,-5,-1,-1.3,-1.7]);
    }
  }
  ctx.restore();

  if (boss || type === 'marshal') {
    ctx.fillStyle = '#201728';
    ctx.fillRect(x - 43, y + 35, 86, 5);
    ctx.fillStyle = color;
    ctx.fillRect(x - 42, y + 36, 84 * Math.max(0, entity.hp / entity.maxHp), 3);
    if (Number(entity.data.telegraph) > 0) {
      ctx.beginPath();
      ctx.strokeStyle = color;
      ctx.globalAlpha = .6 + .2 * Math.sin(time * 17);
      ctx.lineWidth = 2;
      ctx.arc(x, y, entity.radius * (1.45 + Number(entity.data.telegraph) * .5), 0, TAU);
      ctx.stroke();
      ctx.globalAlpha = 1;
    }
  }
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
  ctx.strokeStyle = '#ffbf78';
  ctx.lineWidth = 1.85 + locking;
  for (let quarter = 0; quarter < 4; quarter++) {
    ctx.beginPath();
    ctx.arc(0, 0, r, -.57, .57);
    ctx.stroke();
    line(ctx, '#fff0bd', [r - 5, 0, r + 5, 0], 1.85);
    ctx.rotate(Math.PI / 2);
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

function duelGrade(ctx: CanvasRenderingContext2D, strength: number): void {
  ctx.save();
  ctx.globalAlpha = strength;
  const vignette = ctx.createRadialGradient(200, 320, 153, 200, 320, 416);
  vignette.addColorStop(0, '#120b1b00');
  vignette.addColorStop(.7, '#2211276a');
  vignette.addColorStop(1, '#120b1bea');
  ctx.fillStyle = vignette;
  ctx.fillRect(0, 0, 400, 700);
  const letterbox = Math.round(14 * strength);
  ctx.fillStyle = '#170e1b';
  ctx.fillRect(0, 0, 400, letterbox);
  ctx.fillRect(0, 700 - letterbox, 400, letterbox);
  const trim = '#eab07fb2';
  const inset = (1 - strength) * 29;
  line(ctx, trim, [0, 105, 28, 105, 43, 90, 142 - inset, 90]);
  line(ctx, trim, [400, 105, 372, 105, 357, 90, 258 + inset, 90]);
  line(ctx, trim, [0, 602, 27, 602, 45, 621, 106 - inset, 621]);
  line(ctx, trim, [400, 602, 373, 602, 355, 621, 294 + inset, 621]);
  ctx.restore();
}

function duelEntrance(ctx: CanvasRenderingContext2D, hero: Hero, elapsed: number): void {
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
  actor(ctx, { ...hero, pos: { x: x - p * 14, y: y + p * 10 } }, 0);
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
  const trail = rifle ? 30 : shotgun ? 9 : powered ? 23 : friendly ? 14 : 9;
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

function muzzle(ctx: CanvasRenderingContext2D, origin: Vec2, age: number, heavy: boolean, reduced: boolean): void {
  const { x, y } = origin;
  const fade = 1 - age / .17;
  const length = heavy ? 23 : 15;
  ctx.save();
  ctx.globalAlpha = fade * .88;
  shape(ctx, '#ffcf93', [x - 3,y,x - length,y - 6,x - 5,y - 10,x,y - length,x + 5,y - 10,x + length,y - 6,x + 3,y]);
  disk(ctx, x, y - 5, heavy ? 5 : 3.2, '#fff5c8');
  if (!reduced) {
    for (let i = 0; i < (heavy ? 7 : 4); i++) {
      const spread = (unit(i + 8) - .5) * 80;
      const rise = 13 + unit(i + 27) * 35;
      ctx.globalAlpha = fade * .3;
      disk(ctx, x + spread * age * 6, y - rise * age * 5, (heavy ? 3 : 1.5) + age * 16, '#ecc6a3');
    }
  }
  ctx.restore();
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
  private effects: Effect[] = [];
  private marks = new Map<number, { elapsed: number; image?: Enemy }>();
  private salvo: Salvo | null = null;
  private mostRecentBullet = 0;
  private muzzleAt = -Infinity;
  private muzzleOrigin: Vec2 = { x: 0, y: 0 };
  private muzzleHeavy = false;
  private duelEndedAt = -Infinity;
  private duelBonus = 0;
  private terminalStartedAt: number | null = null;
  private reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');

  reset(): void {
    this.effects = [];
    this.marks.clear();
    this.salvo = null;
    this.mostRecentBullet = 0;
    this.muzzleAt = -Infinity;
    this.duelEndedAt = -Infinity;
    this.terminalStartedAt = null;
  }

  ingest(state: GameState): void {
    const hero = state.entities.find(({ kind }) => kind === 'hero');
    if (hero) {
      for (const entity of state.entities) {
        if (entity.kind !== 'bullet' || entity.id <= this.mostRecentBullet) continue;
        this.mostRecentBullet = entity.id;
        this.muzzleAt = state.time;
        this.muzzleOrigin = { x: hero.pos.x, y: hero.pos.y - hero.radius };
        this.muzzleHeavy = entity.data.weapon === 'shotgun' || entity.data.weapon === 'carbine';
      }
    }
    const hits = state.events.filter(({ type, pos }) => type === 'critical' && pos);
    if (hero && hits.length) {
      const step = Math.min(.058, .2 / Math.max(1, hits.length - 1));
      const origin = { x: hero.pos.x, y: hero.pos.y - hero.radius * 1.15 };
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
      } else if (event.type !== 'critical' && (event.pos || event.type === 'heroHit')) {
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

  render(ctx: CanvasRenderingContext2D, state: GameState, level: number): void {
    drawBackground(ctx, state.time, level);
    const reduced = this.reducedMotion.matches;
    if (state.phase !== 'playing') this.terminalStartedAt ??= performance.now();
    const terminalAge = this.terminalStartedAt === null ? 0 : (performance.now() - this.terminalStartedAt) / 1000;
    const dueling = state.duelRemaining > 0;
    const elapsed = Math.max(0, state.duelDuration - state.duelRemaining);
    const salvoAge = this.salvo ? state.time - this.salvo.at + terminalAge : Infinity;
    const strength = dueling
      ? reduced ? 1 : Math.min(1, elapsed / .2) ** .65
      : reduced ? 0 : Math.max(0, 1 - (state.time - this.duelEndedAt + terminalAge) / .42);
    if (strength > 0) {
      ctx.globalAlpha = strength;
      ctx.fillStyle = '#67382965';
      ctx.fillRect(0, 0, 400, 700);
      ctx.globalAlpha = 1;
    }
    for (const entity of state.entities) {
      if (entity.kind === 'cover') cover(ctx, entity);
    }
    const muzzleAge = state.time - this.muzzleAt + terminalAge;
    for (const entity of state.entities) {
      switch (entity.kind) {
        case 'hero': {
          const recoil = !reduced && muzzleAge < .115 ? (1 - muzzleAge / .115) ** 2 * (this.muzzleHeavy ? 6 : 3) : 0;
          actor(ctx, { ...entity, pos: { x: entity.pos.x, y: entity.pos.y + recoil } } as Hero, state.time);
          if (!reduced && muzzleAge < .17) muzzle(ctx, this.muzzleOrigin, muzzleAge, this.muzzleHeavy, reduced);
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
        case 'boss':
          actor(ctx, entity as Hero | Enemy, state.time);
          break;
        case 'bullet':
        case 'enemyBullet':
          shot(ctx, entity);
          break;
        case 'pickup':
          pickup(ctx, entity as Pickup, state.time);
          break;
      }
    }
    if (strength > 0) duelGrade(ctx, strength);
    if (dueling) {
      if (!reduced && elapsed < .44) {
        const hero = state.entities.find(({ kind }) => kind === 'hero');
        if (hero) duelEntrance(ctx, hero as Hero, elapsed);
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
    this.effects = this.effects.filter(({ at }) => state.time - at < .43);
    for (const { event, at } of this.effects) {
      const t = Math.max(0, state.time - at) / .43;
      const pos = event.pos;
      if (event.type === 'heroHit') {
        ctx.globalAlpha = (1 - t) * .7;
        ctx.strokeStyle = '#fd5871';
        ctx.lineWidth = 12 * (1 - t);
        ctx.strokeRect(0, 0, 400, 700);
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
      ctx.arc(x, y, radius, 0, TAU);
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
  }
}
