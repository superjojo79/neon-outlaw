export interface ClothPose {
  x: number;
  y: number;
  flutter: number;
}

type Point = readonly [number, number];
type Axis = 'x' | 'y';

interface Panel {
  outline: readonly Point[];
  axis: Axis;
  root: number;
  tip: number;
  sway: number;
  behind?: boolean;
}

interface Cutout {
  canvas: HTMLCanvasElement;
  left: number;
  top: number;
  panel: Panel;
}

const TILE = 240;
const INSET = 7;
const SCALE = (TILE - 2 * INSET) / 192;

function scarf(bottom: number, root = 60): Panel {
  return {
    outline: [[22, 27], [root, 28], [root, bottom], [20, bottom]],
    axis: 'x', root, tip: 26, sway: 10,
  };
}

function hem(outline: readonly Point[], root: number, tip: number, behind = false): Panel {
  return { outline, axis: 'y', root, tip, sway: 8, behind };
}

const vesperHems = [
  hem([[69, 105], [82, 105], [76, 136], [71, 151], [32, 158], [38, 133]], 105, 150),
  hem([[117, 104], [133, 103], [160, 148], [134, 158], [120, 147]], 104, 149),
];

const vesper: Record<number, readonly Panel[]> = {
  0: [scarf(77), ...vesperHems],
  4: [scarf(87, 52), ...vesperHems],
  8: [scarf(78), ...vesperHems],
  12: [scarf(83), ...vesperHems],
};

// Select the exposed ends of coats. The fronts of the thighs, armor and guns
// stay on the original sheet, and armored enemies without coats have no panels.
const foes: Record<number, readonly Panel[]> = {
  0: [hem([[124, 101], [152, 100], [182, 136], [168, 182], [137, 181], [126, 150]], 101, 175, true)],
  4: [
    hem([[51, 96], [68, 105], [66, 144], [68, 171], [21, 174], [22, 143]], 96, 169, true),
    hem([[118, 114], [139, 112], [172, 168], [150, 177], [117, 172], [113, 144]], 112, 173, true),
  ],
  7: [
    hem([[66, 72], [70, 107], [64, 130], [18, 123], [19, 102]], 72, 126, true),
    hem([[126, 71], [172, 91], [183, 123], [135, 131], [129, 109]], 71, 126, true),
  ],
  8: [
    hem([[49, 103], [73, 101], [57, 147], [70, 169], [4, 161], [2, 139]], 101, 161, true),
    hem([[121, 106], [140, 113], [177, 154], [156, 178], [133, 171]], 106, 170, true),
  ],
  12: [
    hem([[45, 111], [66, 112], [60, 151], [62, 175], [0, 174], [0, 147]], 111, 172, true),
    hem([[136, 122], [153, 122], [192, 177], [132, 182], [126, 155]], 122, 176, true),
  ],
};

const bossHems = [
  hem([[56, 114], [76, 106], [66, 144], [59, 186], [21, 183], [32, 149]], 109, 182, true),
  hem([[120, 110], [131, 118], [173, 180], [135, 187], [119, 151]], 110, 183, true),
];

foes[13] = bossHems;
foes[14] = bossHems;
foes[15] = bossHems;

const clothAtlases = new WeakMap<HTMLCanvasElement, ReadonlyMap<number, readonly Cutout[]>>();

function tileCoordinate(value: number): number {
  return INSET + value * SCALE;
}

function cutPanel(paint: CanvasRenderingContext2D, index: number, panel: Panel): Cutout | undefined {
  const x = index % 4 * TILE;
  const y = Math.floor(index / 4) * TILE;
  const xs = panel.outline.map(([value]) => tileCoordinate(value));
  const ys = panel.outline.map(([, value]) => tileCoordinate(value));
  const left = Math.floor(Math.min(...xs));
  const top = Math.floor(Math.min(...ys));
  const width = Math.ceil(Math.max(...xs)) - left;
  const height = Math.ceil(Math.max(...ys)) - top;
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const mask = canvas.getContext('2d');
  if (!mask) return;
  mask.beginPath();
  mask.moveTo(xs[0] - left, ys[0] - top);
  for (let i = 1; i < xs.length; i++) mask.lineTo(xs[i] - left, ys[i] - top);
  mask.closePath();
  mask.fill();
  const coverage = mask.getImageData(0, 0, width, height).data;
  const body = paint.getImageData(x + left, y + top, width, height);
  const piece = mask.createImageData(width, height);
  // Assign each pixel to exactly one layer so the neutral pose reunites the art.
  for (let i = 0; i < coverage.length; i += 4) {
    if (coverage[i + 3] < 128) continue;
    piece.data.set(body.data.subarray(i, i + 4), i);
    body.data[i + 3] = 0;
  }
  mask.putImageData(piece, 0, 0);
  paint.putImageData(body, x + left, y + top);
  return { canvas, left, top, panel };
}

export function prepareClothAtlas(atlas: HTMLCanvasElement, kind: 'vesper' | 'foes'): void {
  if (!atlas.width || clothAtlases.has(atlas)) return;
  const paint = atlas.getContext('2d');
  if (!paint) return;
  const frames = new Map<number, Cutout[]>();
  for (const [frame, panels] of Object.entries(kind === 'vesper' ? vesper : foes)) {
    const index = Number(frame);
    const pieces: Cutout[] = [];
    for (const panel of panels) {
      const piece = cutPanel(paint, index, panel);
      if (piece) pieces.push(piece);
    }
    frames.set(index, pieces);
  }
  clothAtlases.set(atlas, frames);
}

export function clothTransform(rootX: number, rootY: number, tipX: number, tipY: number, pose: ClothPose,
  sway: number): [number, number, number, number, number, number] {
  const dx = (pose.x + .26 * pose.flutter) * sway;
  const dy = (.9 * pose.y + .42 * pose.flutter) * sway;
  const alongX = rootX !== tipX ? 1 / (tipX - rootX) : 0;
  const alongY = alongX === 0 ? 1 / (tipY - rootY) : 0;
  const anchor = -rootX * alongX - rootY * alongY;
  return [1 + dx * alongX, dy * alongX, dx * alongY, 1 + dy * alongY, dx * anchor, dy * anchor];
}

function drawCloth(ctx: CanvasRenderingContext2D, atlas: HTMLCanvasElement, index: number, width: number,
  x: number, y: number, behind: boolean, pose?: ClothPose): void {
  const pieces = clothAtlases.get(atlas)?.get(index);
  if (!pieces?.length) return;
  const scale = width / (TILE - 2 * INSET);
  const half = TILE * scale / 2;
  for (const { canvas, left, top, panel } of pieces) {
    if (Boolean(panel.behind) !== behind) continue;
    ctx.save();
    ctx.imageSmoothingQuality = 'medium';
    ctx.translate(x - half, y - half);
    ctx.scale(scale, scale);
    if (pose) {
      const root = tileCoordinate(panel.root);
      const tip = tileCoordinate(panel.tip);
      const matrix = panel.axis === 'x'
        ? clothTransform(root, 0, tip, 0, pose, panel.sway * SCALE)
        : clothTransform(0, root, 0, tip, pose, panel.sway * SCALE);
      ctx.transform(...matrix);
    }
    ctx.drawImage(canvas, left, top);
    ctx.restore();
  }
}

export function drawClothBehind(ctx: CanvasRenderingContext2D, atlas: HTMLCanvasElement, index: number,
  width: number, x: number, y: number, pose?: ClothPose): void {
  drawCloth(ctx, atlas, index, width, x, y, true, pose);
}

export function drawClothFront(ctx: CanvasRenderingContext2D, atlas: HTMLCanvasElement, index: number,
  width: number, x: number, y: number, pose?: ClothPose): void {
  drawCloth(ctx, atlas, index, width, x, y, false, pose);
}
