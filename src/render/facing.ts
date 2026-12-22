type Point = readonly [number, number];

interface HeadCut {
  outline: readonly Point[];
  axis: number;
  halfWidth: number;
  brim: number;
  neck: number;
  rearView?: boolean;
}

// Coordinates in the original 192-unit cells. The lower edges follow the
// scarf or collar, and the long-arm cuts end before the illustrated hands.
const vesper: Readonly<Record<number, HeadCut>> = {
  0: {
    outline: [[72,7], [113,7], [123,23], [123,35], [112,38], [109,41], [99,40], [87,41], [78,39], [72,34]],
    axis: 96, halfWidth: 24, brim: 33, neck: 42, rearView: true,
  },
  4: {
    outline: [[80,9], [114,7], [122,23], [122,35], [112,38], [110,42], [102,42], [94,40], [84,43], [78,37], [76,27]],
    axis: 99, halfWidth: 22, brim: 34, neck: 43, rearView: true,
  },
  8: {
    outline: [[72,6], [112,6], [121,24], [116,31], [110,36], [109,42], [101,41], [91,41], [81,43], [74,37]],
    axis: 95, halfWidth: 24, brim: 33, neck: 43, rearView: true,
  },
  12: {
    outline: [[72,6], [111,6], [118,23], [116,30], [111,37], [109,43], [100,42], [89,44], [80,44], [72,37]],
    axis: 97, halfWidth: 23, brim: 34, neck: 44, rearView: true,
  },
};

const foes: Readonly<Record<number, HeadCut>> = {
  0: {
    outline: [[63,1], [116,0], [125,13], [126,23], [109,30], [107,34], [101,37], [92,37], [82,34], [77,30], [64,25]],
    axis: 95, halfWidth: 28, brim: 24, neck: 37,
  },
  8: {
    outline: [[69,0], [118,0], [126,12], [126,21], [115,26], [113,32], [105,36], [95,36], [85,33], [78,30], [68,25], [66,17]],
    axis: 97, halfWidth: 28, brim: 23, neck: 36,
  },
  4: {
    outline: [[60,1], [106,0], [116,9], [122,18], [110,24], [106,30], [101,36], [91,36], [85,33], [81,28], [72,25], [60,21]],
    axis: 92, halfWidth: 26, brim: 21, neck: 36,
  },
  12: {
    outline: [[61,0], [123,0], [127,16], [113,25], [112,33], [104,38], [95,39], [87,36], [82,32], [79,26], [62,22]],
    axis: 96, halfWidth: 29, brim: 24, neck: 39,
  },
};

const TILE = 240;
const INSET = 7;
const SCALE = (TILE - 2 * INSET) / 192;
// At game scale one increment moves the face by less than a quarter pixel.
const TURN_STEPS = 16;
const FRONTAL_LANDMARKS = [-1, -.5, 0, .5, 1] as const;
const atlases = new WeakMap<HTMLCanvasElement, ReadonlyMap<number, FacingFrame>>();

interface FacingFrame {
  turns: HTMLCanvasElement;
  left: number;
  top: number;
  width: number;
  height: number;
}

function smoothstep(value: number): number {
  const t = Math.max(0, Math.min(1, value));
  return t * t * (3 - 2 * t);
}

/** Project the hat and face separately, while the collar stays attached. */
export function headLandmarks(yaw: number, row: number, brim: number, neck: number): readonly number[] {
  const turn = Math.max(-1, Math.min(1, yaw)) * (1 - smoothstep((row - neck + 6) / 6));
  const face = smoothstep((row - brim + 3) / 5);
  // Keep the far edge of the face in order at full turn.
  const depth = .34 + .17 * face;
  const width = 1 - Math.abs(turn) * (.075 + .09 * face);
  const slide = turn * (.12 + .04 * face);
  return FRONTAL_LANDMARKS.map(x => x * width + slide + (1 - x * x) * turn * depth);
}

function trace(ctx: CanvasRenderingContext2D, points: readonly Point[]): void {
  ctx.beginPath();
  ctx.moveTo(...points[0]);
  for (const point of points.slice(1)) ctx.lineTo(...point);
  ctx.closePath();
}

function cutHead(paint: CanvasRenderingContext2D, index: number, cut: HeadCut): FacingFrame | undefined {
  const left = Math.max(0, Math.floor(INSET + Math.min(...cut.outline.map(([x]) => x)) * SCALE) - 12);
  const top = 0;
  const width = Math.ceil(INSET + Math.max(...cut.outline.map(([x]) => x)) * SCALE) - left + 12;
  const height = Math.ceil(INSET + cut.neck * SCALE) + 2;
  const tileX = index % 4 * TILE + left;
  const tileY = Math.floor(index / 4) * TILE + top;
  const turns = document.createElement('canvas');
  turns.width = width * (2 * TURN_STEPS + 1);
  turns.height = height;
  const pieces = turns.getContext('2d', { willReadFrequently: true });
  if (!pieces) return;

  pieces.save();
  pieces.translate(INSET - left, INSET - top);
  pieces.scale(SCALE, SCALE);
  trace(pieces, cut.outline);
  pieces.fill();
  // Carry the baked rim with the hat, stopping above the scarf and collar.
  pieces.beginPath();
  pieces.rect(0, -INSET / SCALE, 192, cut.brim + 4 + INSET / SCALE);
  pieces.clip();
  trace(pieces, cut.outline);
  pieces.lineWidth = 8;
  pieces.lineJoin = 'round';
  pieces.stroke();
  pieces.restore();
  const coverage = pieces.getImageData(0, 0, width, height).data;
  const body = paint.getImageData(tileX, tileY, width, height);
  const neutral = pieces.createImageData(width, height);
  for (let i = 0; i < coverage.length; i += 4) {
    if (coverage[i + 3] < 128) continue;
    neutral.data.set(body.data.subarray(i, i + 4), i);
    body.data[i + 3] = 0;
  }
  paint.putImageData(body, tileX, tileY);
  pieces.clearRect(0, 0, width, height);
  pieces.putImageData(neutral, TURN_STEPS * width, 0);

  const axis = INSET - left + cut.axis * SCALE - .5;
  const halfWidth = cut.halfWidth * SCALE;
  for (let step = -TURN_STEPS; step <= TURN_STEPS; step++) {
    if (!step) continue;
    const yaw = step / TURN_STEPS;
    const tile = (step + TURN_STEPS) * width;
    const turned = pieces.createImageData(width, height);
    for (let y = 0; y < height; y++) {
      const localY = (y + top - INSET + .5) / SCALE;
      const landmarks = headLandmarks(yaw, localY, cut.brim, cut.neck);
      for (let x = 0, segment = 0; x < width; x++) {
        const u = (x - axis) / halfWidth;
        while (segment < landmarks.length - 2 && u > landmarks[segment + 1]) segment++;
        const weight = (u - landmarks[segment]) / (landmarks[segment + 1] - landmarks[segment]);
        const source = axis + halfWidth * (FRONTAL_LANDMARKS[segment] + weight * .5);
        sampleRow(turned.data, neutral.data, width, x, y, source);
      }
    }
    pieces.putImageData(turned, tile, 0);
    if (cut.rearView) drawVesperProfile(pieces, cut, tile, left, top, yaw, width, height);
  }
  return { turns, left, top, width, height };
}

// Filter in premultiplied alpha so the cut cannot pick up a fringe of hidden RGB.
function sampleRow(target: Uint8ClampedArray, data: Uint8ClampedArray, width: number,
  x: number, y: number, source: number): void {
  const left = Math.floor(source);
  if (left < 0 || left + 1 >= width) return;
  const a = 4 * (y * width + left);
  const b = a + 4;
  const f = source - left;
  const blendA = data[a + 3] * (1 - f);
  const blendB = data[b + 3] * f;
  const alpha = blendA + blendB;
  if (alpha < .5) return;
  const at = 4 * (y * width + x);
  for (let channel = 0; channel < 3; channel++) {
    target[at + channel] = (data[a + channel] * blendA + data[b + channel] * blendB) / alpha;
  }
  target[at + 3] = alpha;
}

function drawVesperProfile(ctx: CanvasRenderingContext2D, cut: HeadCut, tile: number,
  left: number, top: number, yaw: number, width: number, height: number): void {
  const reveal = smoothstep((Math.abs(yaw) - .18) / .82);
  if (!reveal) return;
  ctx.save();
  ctx.beginPath();
  ctx.rect(tile, 0, width, height);
  ctx.clip();
  ctx.globalCompositeOperation = 'source-atop';
  ctx.translate(tile + INSET - left, INSET - top);
  ctx.scale(SCALE, SCALE);
  const side = Math.sign(yaw);
  ctx.translate(cut.axis + side * (11.5 + 6 * reveal), cut.brim + .3);
  ctx.scale(side * reveal, 1);
  ctx.globalAlpha = reveal;
  ctx.fillStyle = '#613d39';
  trace(ctx, [[-7,1], [.5,.4], [3,3.8], [1,5], [1,7], [-4,6], [-8,3.7]]);
  ctx.fill();
  ctx.fillStyle = '#ba8369';
  trace(ctx, [[-2,2.4], [1,1.8], [3,3.8], [.5,4.2]]);
  ctx.fill();
  ctx.fillStyle = '#65d9c2';
  trace(ctx, [[-5,1.6], [.8,1.4], [1.4,2.8], [-3.6,3.3]]);
  ctx.fill();
  ctx.restore();
}

/** Split the lit head before preparing the shoulder layers. */
export function prepareFacing(atlas: HTMLCanvasElement, isVesper: boolean): void {
  if (!atlas.width || atlases.has(atlas)) return;
  const paint = atlas.getContext('2d');
  if (!paint) return;
  const frames = new Map<number, FacingFrame>();
  for (const [index, cut] of Object.entries(isVesper ? vesper : foes)) {
    const frame = cutHead(paint, Number(index), cut);
    if (!frame) continue;
    frame.turns.addEventListener('contextlost', () => { atlas.width = 0; }, { once: true });
    frames.set(Number(index), frame);
  }
  atlases.set(atlas, frames);
}

/** Draw the head at the same cell centre and displayed width as the torso. */
export function drawFacing(ctx: CanvasRenderingContext2D, atlas: HTMLCanvasElement, index: number,
  width: number, x: number, y: number, yaw: number): void {
  const frame = atlases.get(atlas)?.get(index);
  if (!frame || width <= 0) return;
  const turn = Number.isFinite(yaw) ? Math.max(-1, Math.min(1, yaw)) : 0;
  const step = Math.round(turn * TURN_STEPS) + TURN_STEPS;
  const scale = width / (TILE - 2 * INSET);
  ctx.drawImage(frame.turns, step * frame.width, 0, frame.width, frame.height,
    x + (frame.left - TILE / 2) * scale, y + (frame.top - TILE / 2) * scale,
    frame.width * scale, frame.height * scale);
}
