import panorama from './mesa.webp';
import { SCENE_VIEW, type Viewport } from '../core/viewport';

const WIDTH = 400;
const HEIGHT = 700;
const HORIZON = 238;
const TAU = Math.PI * 2;

type Context = CanvasRenderingContext2D;

interface Palette {
  sky: string;
  horizon: string;
  sun: string;
  rock: string;
  shadow: string;
  ground: string;
  trim: string;
  light: string;
}

const palettes: readonly Palette[] = [
  { sky: '#19152d', horizon: '#bf6868', sun: '#ffd0a1', rock: '#704053', shadow: '#2c2234', ground: '#3a2936', trim: '#da8d73', light: '#ffd2a2' },
  { sky: '#111f38', horizon: '#60848e', sun: '#eddfaf', rock: '#435568', shadow: '#1e293d', ground: '#303245', trim: '#72999b', light: '#80dcc5' },
  { sky: '#291b3b', horizon: '#bd6482', sun: '#ffc0af', rock: '#874d69', shadow: '#35253e', ground: '#402b42', trim: '#c87f9d', light: '#b5c5f8' },
  { sky: '#0f1b30', horizon: '#58898f', sun: '#bde7dd', rock: '#3a6071', shadow: '#1c3041', ground: '#2c3849', trim: '#6f9ca8', light: '#83e1d3' },
  { sky: '#221633', horizon: '#865686', sun: '#f5b1d0', rock: '#68476f', shadow: '#2c2540', ground: '#3b304a', trim: '#ab7aaf', light: '#d8a9ff' },
  { sky: '#231524', horizon: '#b7505f', sun: '#ffc28e', rock: '#793d53', shadow: '#352036', ground: '#422838', trim: '#d67b72', light: '#ff9d86' },
];

function poly(ctx: Context, color: string | CanvasGradient, ...points: number[]): void {
  ctx.beginPath();
  ctx.moveTo(points[0], points[1]);
  for (let i = 2; i < points.length; i += 2) ctx.lineTo(points[i], points[i + 1]);
  ctx.closePath();
  ctx.fillStyle = color;
  ctx.fill();
}

function stroke(ctx: Context, color: string, width: number, ...points: number[]): void {
  ctx.beginPath();
  ctx.moveTo(points[0], points[1]);
  for (let i = 2; i < points.length; i += 2) ctx.lineTo(points[i], points[i + 1]);
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.stroke();
}

function ellipse(ctx: Context, color: string | CanvasGradient, x: number, y: number, rx: number, ry: number): void {
  ctx.beginPath();
  ctx.ellipse(x, y, rx, ry, 0, 0, TAU);
  ctx.fillStyle = color;
  ctx.fill();
}

function box(ctx: Context, color: string | CanvasGradient, x: number, y: number, w: number, h: number): void {
  ctx.fillStyle = color;
  ctx.fillRect(x, y, w, h);
}

function fade(ctx: Context, y1: number, y2: number, top: string, bottom: string): CanvasGradient {
  const gradient = ctx.createLinearGradient(0, y1, 0, y2);
  gradient.addColorStop(0, top);
  gradient.addColorStop(1, bottom);
  return gradient;
}

function glow(ctx: Context, x: number, y: number, radius: number, color: string): void {
  const light = ctx.createRadialGradient(x, y, 0, x, y, radius);
  light.addColorStop(0, color);
  light.addColorStop(1, '#00000000');
  ellipse(ctx, light, x, y, radius, radius);
}

function sample(seed: number): number {
  const value = Math.sin(seed * 134.627 + 9.91) * 48473.83;
  return value - Math.floor(value);
}

function mesa(ctx: Context, p: Palette, x: number, y: number, w: number, h: number): void {
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(w, h);
  poly(ctx, p.rock, 0, 0, .13, -.27, .23, -.36, .34, -.95, .41, -.98, .60, -.97, .68, -.76,
    .72, -.76, .77, -.41, .85, -.33, 1, 0);
  poly(ctx, p.shadow, .41, -.98, .45, -.67, .42, -.52, .48, -.35, .37, 0, .77, 0, .68, -.31, .69, -.45, .60, -.97);
  poly(ctx, p.trim + '52', .18, -.35, .38, -.40, .56, -.37, .77, -.41, .81, -.34, .57, -.31, .24, -.35);
  poly(ctx, p.trim + '32', .29, -.62, .45, -.67, .67, -.63, .69, -.59, .47, -.58);
  ctx.restore();
}

function sky(ctx: Context, p: Palette, level: number): void {
  const x = [294, 120, 208, 295, 101, 200][level];
  const y = [107, 108, 108, 103, 105, 129][level];
  const radius = [53, 38, 51, 36, 44, 64][level];
  box(ctx, fade(ctx, 22, HORIZON, p.sky, p.horizon), 0, 0, WIDTH, HORIZON);
  glow(ctx, x, y + 34, 129, p.sun + '4a');
  for (let i = 0; i < 80; i++) {
    ellipse(ctx, p.sun + (i % 7 ? '60' : 'a0'), sample(i * 3 + level) * WIDTH, sample(i * 7) * 182, i % 7 ? .48 : .9, .55);
  }
  ellipse(ctx, fade(ctx, y - radius, y + radius, '#fff3ce', p.sun), x, y, radius, radius);
  ctx.save();
  ctx.beginPath();
  ctx.arc(x, y, radius, 0, TAU);
  ctx.clip();
  for (let i = 0; i < 10; i++) {
    const stripe = y - radius * .2 + i * radius * .138;
    box(ctx, p.horizon + '75', x - radius, stripe, radius * 2, .5 + i * .47);
  }
  ctx.restore();
  for (let i = 0; i < 17; i++) {
    const x = sample(i * 8 + level) * 510 - 50;
    const y = 68 + sample(i * 5 + level) * 130;
    const width = 25 + sample(i * 17) * 88;
    poly(ctx, i % 2 ? p.sun + '24' : p.shadow + '34', x, y, x + width * .38, y - 1.8, x + width, y + 1, x + width * .4, y + 3);
  }
  mesa(ctx, p, -72, HORIZON + 2, 251, 63 + level * 4);
  mesa(ctx, p, 224, HORIZON + 3, 244, 83 - level * 3);
  mesa(ctx, p, 79, HORIZON + 5, 245, 27);
}

function ground(ctx: Context, p: Palette, level: number): void {
  box(ctx, fade(ctx, HORIZON, HEIGHT, p.ground, '#171725'), 0, HORIZON, WIDTH, HEIGHT - HORIZON);
  const road = fade(ctx, HORIZON, HEIGHT, p.trim + '35', p.shadow + '55');
  poly(ctx, road, 171, HORIZON, 228, HORIZON, 397, HEIGHT, 3, HEIGHT);
  for (let i = 0; i < 41; i++) {
    const depth = (i / 40) ** 2.4;
    const y = HORIZON + depth * 462;
    for (let j = 0; j < 5; j++) {
      const x = sample(i * 23 + j * 7 + level * 101) * WIDTH;
      const length = (4 + 39 * sample(i * 3 + j)) * (.3 + depth);
      stroke(ctx, j % 3 ? p.trim + '26' : '#1213228c', .45 + depth * .8, x, y, x + length, y + depth * 1.4);
    }
  }
  for (let i = 0; i < 560; i++) {
    const x = sample(i * 7 + level) * WIDTH;
    const depth = sample(i * 12);
    const y = HORIZON + depth * 462;
    box(ctx, i % 3 ? p.trim + '28' : '#11101d71', x, y, .5 + sample(i * 6) * (1 + depth * 3), .45 + depth * .65);
  }
  for (const side of [-1, 1]) {
    const edge = 200 + side * 29;
    stroke(ctx, '#1313217a', 2, edge, HORIZON, 200 + side * 204, HEIGHT);
    stroke(ctx, p.trim + '43', .7, edge + side * 2, HORIZON, 200 + side * 208, HEIGHT);
  }
}

function windowPane(ctx: Context, p: Palette, x: number, y: number, w: number, h: number): void {
  box(ctx, '#161724', x, y, w, h);
  box(ctx, fade(ctx, y, y + h, p.sun + 'ba', p.horizon + '46'), x + 1.2, y + 1.2, w - 2.4, h - 2.1);
  stroke(ctx, p.trim, .55, x - 1, y + h, x + w + 1, y + h);
  stroke(ctx, '#20192c', .7, x + w / 2, y, x + w / 2, y + h);
  stroke(ctx, '#20192c', .65, x, y + h * .37, x + w, y + h * .37);
}

function saloon(ctx: Context, p: Palette, x: number, y: number, scale: number, direction: number): void {
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(scale * direction, scale);
  poly(ctx, '#14152270', 0, 0, 110, 0, 151, -44, 53, -31, -13, -2);
  poly(ctx, p.shadow, 104, 0, 153, -49, 153, -114, 104, -98);
  poly(ctx, '#624251', 0, 0, 108, 0, 108, -103, 99, -103, 99, -115, 82, -115, 75, -122, 34, -122,
    27, -115, 9, -115, 9, -103, 0, -103);
  for (let i = 0; i < 20; i++) {
    const plankX = i * 5.7;
    stroke(ctx, i % 3 ? '#35253599' : '#d09c8255', .6, plankX, -101, plankX, 0);
  }
  for (let i = 0; i < 7; i++) {
    stroke(ctx, '#b2888069', .6, 108, -99 + i * 15, 153, -114 + i * 9.5);
  }
  stroke(ctx, p.trim, 1, 1, -104, 9, -104, 9, -115, 27, -115, 34, -122, 75, -122, 82, -115, 99, -115, 99, -104, 108, -104);
  box(ctx, '#2b2034', 9, -99, 90, 15);
  stroke(ctx, p.trim, .55, 9, -99, 99, -99, 99, -84, 9, -84, 9, -99);
  ctx.save();
  ctx.translate(54, -88);
  ctx.scale(direction, 1);
  ctx.font = 'bold 9px Georgia, serif';
  ctx.textAlign = 'center';
  ctx.fillStyle = p.light;
  ctx.fillText(direction === 1 ? 'SALOON' : 'TÉLÉGRAPHE', 0, 0);
  ctx.restore();
  windowPane(ctx, p, 16, -77, 17, 15);
  windowPane(ctx, p, 46, -77, 17, 15);
  windowPane(ctx, p, 76, -77, 17, 15);
  windowPane(ctx, p, 11, -42, 23, 24);
  windowPane(ctx, p, 72, -42, 23, 24);
  poly(ctx, '#231d30', 41, -4, 41, -39, 49, -42, 62, -42, 67, -39, 67, -4);
  for (let i = 0; i < 5; i++) stroke(ctx, p.trim + '77', .7, 44, -30 + i * 2, 54, -31 + i * 2, 64, -30 + i * 2);
  poly(ctx, '#251e2f', -8, -49, 108, -49, 154, -82, 153, -73, 111, -44, -8, -44);
  poly(ctx, '#ae746b', -8, -49, 1, -55, 107, -55, 154, -83, 154, -80, 108, -49);
  poly(ctx, '#543647', -8, 2, 112, 2, 154, -46, 159, -43, 112, 8, -8, 8);
  for (const support of [-4, 103]) {
    box(ctx, '#2d2336', support, -45, 3, 48);
    stroke(ctx, p.trim, .65, support + 2, -44, support + 2, 3);
    glow(ctx, support, -38, 11, p.sun + '83');
    box(ctx, p.light, support - 1, -40, 2, 4);
  }
  ctx.restore();
}

function mainStreet(ctx: Context, p: Palette): void {
  saloon(ctx, p, 108, 245, .44, 1);
  saloon(ctx, p, 299, 251, .51, -1);
  saloon(ctx, p, -9, 348, 1.13, 1);
  saloon(ctx, p, 409, 368, 1.25, -1);
  for (let i = 0; i < 5; i++) {
    const x = 25 + i * 28;
    const y = 383 - i * 29;
    stroke(ctx, '#251d2c', 2.2, x, y, x + 2, y - 84 + i * 9);
  }
  ctx.beginPath();
  ctx.moveTo(27, 299);
  ctx.quadraticCurveTo(100, 305, 139, 218);
  ctx.strokeStyle = '#382833';
  ctx.lineWidth = 1;
  ctx.stroke();
  for (let i = 0; i < 13; i++) {
    const side = i % 2 ? -1 : 1;
    const y = 375 + sample(i * 19) * 295;
    const x = 200 + side * (95 + (y - 375) * .32 + sample(i * 3) * 35);
    const h = 2 + sample(i * 17) * 8;
    ellipse(ctx, '#1918259c', x, y, h * 1.8, h * .33);
    stroke(ctx, '#966d6673', .75, x - h, y - h * .6, x, y, x + h * .29, y - h);
    stroke(ctx, '#a77d656b', .6, x, y, x + h, y - h * .74);
  }
}

function railway(ctx: Context, p: Palette): void {
  for (let i = 0; i < 30; i++) {
    const depth = (i / 29) ** 2.8;
    const y = HORIZON + depth * 462;
    const center = 222 + depth * 41;
    const width = 3 + depth * 56;
    stroke(ctx, '#161a28', 1 + depth * 3.75, center - width, y, center + width, y + depth * 3);
    stroke(ctx, p.trim + '71', .38 + depth * .65, center - width, y + 1, center + width, y + 1 + depth * 3);
  }
  for (const side of [-1, 1]) {
    stroke(ctx, '#161627', 2.8, 222 + side * 2, HORIZON, 263 + side * 46, HEIGHT);
    stroke(ctx, p.trim + 'a0', 1, 222 + side * 2, HORIZON, 263 + side * 46, HEIGHT);
  }
  const station = fade(ctx, 194, 319, '#374c60', '#22263b');
  poly(ctx, station, -6, 332, 95, 331, 181, 244, 181, 196, 93, 229, -6, 230);
  poly(ctx, '#26273d', 95, 229, 181, 196, 181, 244, 95, 331);
  poly(ctx, '#435568', -10, 230, 15, 200, 89, 200, 103, 211, 183, 183, 188, 195, 94, 237, -10, 237);
  stroke(ctx, p.trim, 1, -10, 231, 95, 231, 186, 192);
  stroke(ctx, p.light, 1.3, 3, 218, 91, 218, 139, 201);
  poly(ctx, '#3a4055', -5, 329, 102, 329, 186, 244, 197, 244, 112, 337, -5, 344);
  stroke(ctx, p.sun + '8a', .9, -5, 340, 112, 335, 195, 246);
  for (let i = 0; i < 5; i++) windowPane(ctx, p, 6 + 17 * i, 251, 11, 24);
  for (let i = 0; i < 5; i++) {
    const x = 354 - i * 22;
    const y = 356 - i * 26;
    const h = 104 - i * 17;
    stroke(ctx, '#171b2d', 3.4 - i * .5, x, y, x, y - h, x - 19 + i * 2, y - h);
    stroke(ctx, p.trim, .65, x + 1, y, x + 1, y - h + 1);
    glow(ctx, x - 19 + i * 2, y - h + 2, 14 - i * 2, p.light + '70');
    box(ctx, p.light, x - 21 + i * 2, y - h, 5 - i * .55, 2);
  }
}

function canyonWall(ctx: Context, p: Palette, mirror: boolean): void {
  ctx.save();
  if (mirror) {
    ctx.translate(WIDTH, -12);
    ctx.scale(-1, 1);
  }
  poly(ctx, p.shadow, -5, 87, 30, 106, 52, 97, 77, 114, 94, 162, 119, 181, 142, 223, 178, 242,
    140, 271, 104, 333, 61, 357, -5, 444);
  poly(ctx, p.rock, -4, 87, 30, 106, 52, 97, 77, 114, 94, 162, 119, 181, 142, 223, 111, 240, 98, 212,
    61, 195, 42, 155, -5, 144);
  poly(ctx, '#643e61', -5, 168, 50, 180, 59, 211, 94, 229, 110, 266, 153, 244, 173, 242, 121, 292, 82, 278,
    56, 240, -6, 236);
  poly(ctx, '#533650', -5, 260, 39, 269, 74, 311, 100, 310, 71, 346, 42, 344, -5, 326);
  for (let i = 0; i < 13; i++) {
    const y = 124 + i * 16;
    const x = i < 8 ? 38 + i * 9 : 115 - (i - 8) * 14;
    stroke(ctx, p.trim + (i % 3 ? '48' : '90'), .8, -3, y, x * .49, y + 7, x * .69, y + 22, x, y + 25);
  }
  for (let i = 0; i < 9; i++) {
    const x = sample(i + (mirror ? 19 : 0)) * 100;
    const y = 261 + sample(i * 5) * 91 + (100 - x) * .35;
    const h = 9 + sample(i * 13) * 35;
    const w = 3 + sample(i * 17) * 9;
    poly(ctx, '#6d6c9a', x - w, y, x - w * .9, y - h * .66, x + w * .14, y - h, x + w, y - h * .55, x + w * .73, y + 2);
    poly(ctx, '#9d9ec4', x - w * .9, y - h * .66, x + w * .14, y - h, x, y - h * .48, x - w, y);
    stroke(ctx, p.light + '92', .8, x - w * .9, y - h * .66, x + w * .14, y - h, x + w, y - h * .55);
  }
  ctx.restore();
}

function canyon(ctx: Context, p: Palette): void {
  poly(ctx, fade(ctx, HORIZON, HEIGHT, '#ba869354', '#50668827'), 192, 230, 207, 230, 206, 262, 231, 297, 205, 341,
    218, 390, 181, 472, 192, 515, 152, 700, 84, 700, 169, 511, 156, 472, 194, 390, 182, 344, 218, 299, 193, 265);
  canyonWall(ctx, p, false);
  canyonWall(ctx, p, true);
}

function fortressTower(ctx: Context, p: Palette, x: number, y: number, width: number, height: number): void {
  poly(ctx, p.shadow, x - 9, y, x + width + 15, y, x + width + 6, y - 28, x + width, y - height, x, y - height, x - 4, y - 28);
  poly(ctx, p.rock, x + width * .65, y - height, x + width, y - height, x + width + 15, y, x + width * .62, y);
  for (let j = 0; j < 3; j++) {
    const lineY = y - height + 28 + j * 24;
    stroke(ctx, p.trim + '62', .65, x - 2, lineY, x + width, lineY, x + width + 4, lineY - 5);
  }
  poly(ctx, '#1b293b', x - 7, y - height - 19, x + width + 6, y - height - 19, x + width + 9, y - height - 8,
    x + width, y - height + 1, x, y - height + 1, x - 9, y - height - 8);
  stroke(ctx, p.trim, 1, x - 7, y - height - 18, x + width + 6, y - height - 18);
  box(ctx, '#111726', x + width * .23, y - height + 16, width * .43, 12);
  box(ctx, p.light + 'c5', x + width * .31, y - height + 20, width * .27, 1.5);
}

function citadel(ctx: Context, p: Palette): void {
  poly(ctx, '#3f6371', 18, 251, 18, 186, 111, 169, 156, 155, 244, 155, 296, 174, 383, 187, 383, 251);
  poly(ctx, '#21364a', 18, 263, 18, 199, 110, 183, 157, 167, 243, 167, 296, 185, 383, 199, 383, 263);
  for (let x = 27; x < 381; x += 16) {
    const y = 188 + Math.abs(x - 200) * .092;
    box(ctx, '#101e2d', x, y, 8, 10);
    box(ctx, p.light + '71', x + 1, y + 2, 3, .85);
    stroke(ctx, p.trim + '6f', .65, x - 9, 246, x + 2, y + 14);
  }
  poly(ctx, '#51808a', 124, 269, 138, 202, 170, 179, 230, 179, 262, 202, 279, 269);
  poly(ctx, '#1b2c40', 140, 266, 152, 207, 177, 190, 223, 190, 247, 207, 262, 266);
  poly(ctx, '#121c2c', 159, 266, 165, 221, 181, 207, 219, 207, 235, 221, 241, 266);
  stroke(ctx, p.light, 1.15, 162, 262, 169, 223, 184, 211, 217, 211, 232, 223, 239, 262);
  for (let i = 1; i < 7; i++) stroke(ctx, p.trim + '58', .85, 164, 220 + i * 6, 236, 220 + i * 6);
  fortressTower(ctx, p, 7, 286, 51, 127);
  fortressTower(ctx, p, 89, 263, 40, 122);
  fortressTower(ctx, p, 271, 263, 40, 122);
  fortressTower(ctx, p, 344, 286, 51, 127);
  for (let i = 0; i < 8; i++) stroke(ctx, p.trim + '55', .65, 156 - i * 3, 273 + i * 4, 246 + i * 3, 273 + i * 4);
  for (let i = 0; i < 8; i++) {
    const depth = (i / 7) ** 2;
    const y = 321 + depth * 360;
    const w = 53 + depth * 138;
    stroke(ctx, '#151e2f80', 1, 200 - w, y, 200 + w, y);
    stroke(ctx, p.trim + '42', .66, 200 - w, y + 1.5, 200 + w, y + 1.5);
    for (const side of [-1, 1]) {
      box(ctx, p.light + '58', 200 + side * (w - 7) - 2, y + 3, 3 + depth * 3, .7 + depth);
    }
  }
}

function relayMast(ctx: Context, p: Palette, x: number, y: number, h: number, w: number): void {
  poly(ctx, '#232436', x - w, y, x - w * .2, y - h, x + w * .2, y - h, x + w, y);
  stroke(ctx, p.trim, 1, x - w, y, x - w * .2, y - h, x + w * .2, y - h, x + w, y);
  for (let i = 1; i < 8; i++) {
    const yy = y - i * h / 8;
    const span = w * (1 - i * .10);
    stroke(ctx, p.trim, .75, x - span, yy, x + span, yy, x - span - w * .09, yy + h / 8);
  }
  stroke(ctx, '#584560', 1.25, x, y - h, x, y - h - 22);
  box(ctx, p.light, x - 2, y - h - 21, 4, 2);
}

function relay(ctx: Context, p: Palette): void {
  stroke(ctx, '#252338', .7, 22, 234, 117, 137, 181, 249);
  stroke(ctx, '#252338', .7, 187, 238, 284, 138, 384, 241);
  relayMast(ctx, p, 117, 269, 107, 17);
  relayMast(ctx, p, 284, 272, 111, 18);
  relayMast(ctx, p, 203, 298, 156, 27);
  stroke(ctx, '#261e32', 11, 200, 211, 202, 144, 233, 124);
  ctx.save();
  ctx.translate(203, 139);
  ctx.rotate(-.43);
  ellipse(ctx, '#251c35', 0, 2, 86, 28);
  ellipse(ctx, '#8a6c96', 0, -4, 86, 28);
  ellipse(ctx, '#4a3e62', 0, -5, 82, 24);
  ellipse(ctx, '#6f5c80', 0, -5, 62, 18);
  ellipse(ctx, '#4e4169', 0, -5, 41, 12);
  stroke(ctx, p.trim, .95, -82, -5, 0, -5, 82, -5);
  stroke(ctx, p.trim, .65, 0, -29, 0, -5, 0, 19);
  stroke(ctx, '#211d36', 2, -48, -9, 0, -43, 47, -9);
  glow(ctx, 0, -43, 16, p.light + 'a5');
  ellipse(ctx, p.light, 0, -43, 2.5, 2.2);
  ctx.restore();
  for (const x of [37, 260]) {
    poly(ctx, '#2e293d', x, 307, x + 100, 307, x + 100, 265, x + 30, 249, x, 261);
    poly(ctx, '#604e6f', x, 261, x + 30, 246, x + 100, 261, x + 100, 267, x, 265);
    for (let i = 0; i < 5; i++) {
      box(ctx, '#191c2d', x + 9 + i * 18, 272, 11, 13);
      box(ctx, p.light + '9d', x + 11 + i * 18, 275, 7, 1.5);
    }
  }
  for (const side of [-1, 1]) {
    ctx.beginPath();
    ctx.moveTo(200 + side * 26, 292);
    ctx.bezierCurveTo(200 + side * 38, 390, 200 + side * 131, 344, 200 + side * 182, 549);
    ctx.strokeStyle = '#171a2c';
    ctx.lineWidth = 3.2;
    ctx.stroke();
    ctx.strokeStyle = p.trim + '83';
    ctx.lineWidth = .65;
    ctx.stroke();
  }
}

function palace(ctx: Context, p: Palette): void {
  poly(ctx, '#3c293e', 65, 260, 65, 191, 107, 191, 107, 163, 138, 163, 138, 143, 166, 143, 166, 125,
    234, 125, 234, 143, 262, 143, 262, 163, 293, 163, 293, 191, 335, 191, 335, 260);
  poly(ctx, '#6f4455', 48, 263, 48, 220, 111, 193, 139, 193, 143, 167, 169, 155, 231, 155, 257, 167, 261, 193,
    289, 193, 352, 220, 352, 263);
  stroke(ctx, p.trim, 1.15, 48, 220, 111, 193, 139, 193, 143, 167, 169, 155, 231, 155, 257, 167, 261, 193, 289, 193, 352, 220);
  poly(ctx, '#221a2d', 88, 273, 88, 223, 145, 207, 154, 176, 176, 162, 224, 162, 246, 176, 255, 207, 312, 223, 312, 273);
  poly(ctx, '#3b2740', 154, 273, 161, 206, 178, 184, 200, 174, 222, 184, 239, 206, 246, 273);
  poly(ctx, '#191929', 165, 273, 171, 210, 185, 191, 200, 183, 215, 191, 229, 210, 235, 273);
  stroke(ctx, p.light, 1.65, 165, 269, 171, 210, 185, 191, 200, 183, 215, 191, 229, 210, 235, 269);
  stroke(ctx, p.light + 'ae', .8, 174, 270, 178, 215, 190, 197, 200, 193, 210, 197, 222, 215, 226, 270);
  for (const x of [42, 109, 291, 358]) {
    poly(ctx, '#332238', x - 12, 299, x - 10, 202, x - 6, 187, x + 6, 187, x + 10, 202, x + 12, 299);
    stroke(ctx, p.trim, 1, x - 10, 298, x - 8, 203, x - 5, 188, x + 6, 188);
    for (let i = 0; i < 5; i++) box(ctx, p.light + 'bd', x - 3, 207 + i * 9, 6, 1.5);
    glow(ctx, x, 189, 14, p.light + '82');
  }
  for (let i = 0; i < 7; i++) {
    const y = 280 + i * 6.5;
    poly(ctx, i % 2 ? '#3d293c' : '#2b2236', 75 - i * 5, y, 325 + i * 5, y, 328 + i * 5, y + 6, 72 - i * 5, y + 6);
    stroke(ctx, p.trim + '70', .75, 75 - i * 5, y, 325 + i * 5, y);
  }
  for (let i = 0; i < 13; i++) {
    const depth = (i / 12) ** 1.9;
    const y = 326 + depth * 370;
    const w = 8 + depth * 48;
    poly(ctx, p.sun + '1a', 200 - w, y, 200, y + 1 + depth * 15, 200 + w, y, 200, y + 5 + depth * 15);
  }
}

const scenes = [mainStreet, railway, canyon, citadel, relay, palace] as const;
let cached: { level: number; view: Viewport; image: HTMLCanvasElement } | undefined;

// Each tile is a static plate. Moving lights and dust use the simulation clock.
const atlas = new Image();
atlas.onload = () => { cached = undefined; };
atlas.src = panorama;

// Continue the plate past its edges: a reflected sky that fades to night, and the
// featureless last part of the ground stretched towards the viewer.
const NEAR_GROUND = 560;
const REFLECTION = 13;
function extend(paint: Context, p: Palette, level: number, view: Viewport): void {
  const plate = paint.canvas;
  const row = (y: number): number => (y - view.top) * 1.5;
  if (view.bottom > HEIGHT) {
    const copy = plate.ownerDocument.createElement('canvas');
    copy.width = plate.width;
    copy.height = (HEIGHT - NEAR_GROUND) * 1.5;
    const near = copy.getContext('2d');
    near?.drawImage(plate, 0, row(NEAR_GROUND), plate.width, copy.height, 0, 0, copy.width, copy.height);
    if (near) paint.drawImage(copy, 0, NEAR_GROUND, WIDTH, view.bottom - NEAR_GROUND);
    copy.width = 0;
  }
  if (view.top < 0) {
    // A short reflection leaves no edge in the clouds before the night takes over.
    const edge = 3;
    const reach = Math.min(REFLECTION, -view.top);
    const copy = plate.ownerDocument.createElement('canvas');
    copy.width = plate.width;
    copy.height = Math.ceil(reach * 1.5);
    const high = copy.getContext('2d');
    box(paint, p.sky, 0, view.top, WIDTH, edge - view.top);
    if (high) {
      high.drawImage(plate, 0, row(edge), plate.width, copy.height, 0, 0, copy.width, copy.height);
      paint.save();
      paint.scale(1, -1);
      paint.drawImage(copy, 0, -edge, WIDTH, reach);
      paint.restore();
    }
    copy.width = 0;
    const night = paint.createLinearGradient(0, -REFLECTION, 0, 64);
    night.addColorStop(0, p.sky);
    night.addColorStop(.17, p.sky + 'b8');
    night.addColorStop(1, p.sky + '00');
    box(paint, night, 0, view.top, WIDTH, 64 - view.top);
    for (let i = 0; i < 14; i++) {
      const x = sample(i * 8 + level) * 510 - 50;
      const y = view.top * (.05 + sample(i * 5 + level) * .9);
      const width = 30 + sample(i * 17) * 100;
      poly(paint, i % 2 ? p.horizon + '30' : p.shadow + '58', x, y, x + width * .38, y - 2.4, x + width, y + 1, x + width * .4, y + 4);
    }
  }
}

function backdrop(ctx: Context, level: number, view: Viewport): HTMLCanvasElement {
  if (cached?.level === level && cached.view.top === view.top && cached.view.bottom === view.bottom) return cached.image;
  const image = ctx.canvas.ownerDocument.createElement('canvas');
  image.width = WIDTH * 1.5;
  image.height = Math.round((view.bottom - view.top) * 1.5);
  const paint = image.getContext('2d')!;
  const p = palettes[level];
  paint.scale(1.5, 1.5);
  paint.translate(0, -view.top);
  if (atlas.complete && atlas.naturalWidth) {
    const w = atlas.naturalWidth / 3;
    const h = atlas.naturalHeight / 2;
    paint.drawImage(atlas, (level % 3) * w + 2, Math.floor(level / 3) * h + 2,
      w - 4, h - 4, 0, 0, WIDTH, HEIGHT);
    box(paint, fade(paint, 0, 320, '#140b2066', '#1d132742'), 0, 0, WIDTH, HEIGHT);
  } else {
    // A playable vector backdrop is also available while the WebP decodes.
    sky(paint, p, level);
    ground(paint, p, level);
    scenes[level](paint, p);
  }
  extend(paint, p, level, view);
  const vignette = paint.createRadialGradient(199, 258, 133, 199, 280, 488);
  vignette.addColorStop(0, '#0f102000');
  vignette.addColorStop(1, '#0e1020b7');
  box(paint, vignette, 0, view.top, WIDTH, view.bottom - view.top);
  cached = { level, view, image };
  return image;
}

export function drawLandscape(ctx: Context, time: number, level: number, view: Viewport = SCENE_VIEW): void {
  if (!Number.isInteger(level) || level < 0 || level >= scenes.length) return;
  ctx.drawImage(backdrop(ctx, level, view), 0, view.top, WIDTH, view.bottom - view.top);
  if (!time) return;

  const p = palettes[level];
  ctx.save();
  for (let i = 0; i < 21; i++) {
    const x = (sample(i * 3 + level) * 430 + time * (8 + sample(i * 13) * 24)) % 430 - 15;
    const y = 170 + sample(i * 7) * 486 + Math.sin(time + i) * 2;
    stroke(ctx, i % 4 ? p.sun + '47' : p.light + '6a', .45 + sample(i * 8) * .42, x, y, x + 2 + sample(i * 9) * 6, y + .5);
  }
  ctx.globalAlpha *= .36 + .3 * Math.sin(time * 2.1);

  switch (level) {
    case 0:
      glow(ctx, 42, 221, 25, p.sun + '80');
      glow(ctx, 363, 220, 27, p.sun + '80');
      break;
    case 1:
      glow(ctx, 200, 247, 25, p.light + '82');
      box(ctx, p.light + '8a', 140, 230, 120, 1.2);
      break;
    case 2:
      for (let i = 0; i < 6; i++) {
        const y = 304 + sample(i * 8) * 60;
        const x = (i % 2 ? 28 : 372) + Math.sin(time * .62 + i * 2) * 13;
        ellipse(ctx, p.light + 'c0', x, y, 1.2, 1.2);
      }
      break;
    case 3: {
      const aim = 190 + Math.sin(time * .62) * 103;
      poly(ctx, p.light + '25', 117, 184, aim - 29, 279, aim + 29, 279);
      poly(ctx, p.light + '25', 283, 184, WIDTH - aim - 29, 279, WIDTH - aim + 29, 279);
      glow(ctx, 117, 184, 19, p.light + '8e');
      glow(ctx, 283, 184, 19, p.light + '8e');
      break;
    }
    case 4: {
      const radius = 5 + (time * 18) % 46;
      ctx.beginPath();
      ctx.arc(185, 100, radius, Math.PI * 1.17, Math.PI * 1.82);
      ctx.strokeStyle = p.light + '87';
      ctx.lineWidth = .8;
      ctx.stroke();
      break;
    }
    case 5:
      for (let i = 0; i < 5; i++) {
        const x = 186 + sample(i * 12) * 28;
        const y = 267 - (i * 13 + time * (13 + i * 3)) % 72;
        ellipse(ctx, p.light + '91', x, y, .8, 1.4);
      }
      break;
  }
  ctx.restore();
}
