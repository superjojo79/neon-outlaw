import type { Vec2 } from '../core/types';

type Side = -1 | 1;
type Grip = 'grip' | 'offGrip';

export interface ArmJoints {
  shoulder: Vec2;
  elbow: Vec2;
  hand: Vec2;
}

export interface LimbPose {
  lean?: number;
  turn?: number;
  crouch?: number;
  stride?: number;
  breathing?: number;
  recoil?: number;
  hurt?: number;
  aim?: number;
  grip?: Vec2;
  offGrip?: Vec2;
}

interface ArmCut {
  joints: ArmJoints;
  side: Side;
  edge: readonly number[];
  grip?: Grip;
  stiffness: number;
}

function cut(side: Side, joints: readonly [number, number, number, number, number, number],
  edge: readonly number[], grip?: Grip, stiffness = 1): ArmCut {
  const [sx, sy, ex, ey, hx, hy] = joints;
  return { side, joints: {
    shoulder: { x: sx, y: sy }, elbow: { x: ex, y: ey }, hand: { x: hx, y: hy },
  }, edge, grip, stiffness };
}

// Coordinates are measured in the illustrated 192 x 192 cells. The shoulder
// seam follows the torso, with the scarf, shields and armor kept on their own side.
const heroRight = cut(1, [117, 53, 131, 64, 133, 41],
  [112,47,122,44,124,39,151,35,152,69,136,79,122,77,117,70,119,63], 'grip');
const heroLongRight = cut(1, [114, 55, 127, 65, 123, 42],
  [108,51,117,43,123,36,137,35,144,64,134,75,120,75,115,70,117,63], 'grip');
const heroCuts: Readonly<Record<number, readonly ArmCut[]>> = {
  0: [
    cut(-1, [78, 64, 68, 84, 62, 103], [76,61,83,60,79,72,78,83,69,105,66,114,55,113,56,89,61,72]),
    heroRight,
  ],
  4: [
    cut(-1, [78, 52, 70, 56, 71, 41], [62,39,81,35,81,44,88,49,80,54,60,57,58,50], 'offGrip'),
    heroRight,
  ],
  8: [heroLongRight],
  12: [heroLongRight],
};

const enemyCuts: Readonly<Record<number, readonly ArmCut[]>> = {
  0: [
    cut(-1, [77, 54, 57, 78, 48, 110], [63,48,80,47,81,57,72,64,66,84,59,114,46,149,32,151,35,118,45,79,52,61]),
    cut(1, [114, 69, 123, 84, 130, 106], [111,62,123,67,135,91,139,112,128,119,119,111,118,94,112,82]),
  ],
  1: [
    cut(-1, [53, 50, 42, 78, 34, 123], [62,35,71,42,64,67,56,74,55,104,48,134,34,142,15,133,10,104,21,79,37,62,37,42], undefined, .72),
    cut(1, [139, 49, 153, 79, 160, 123], [124,37,155,33,169,42,174,64,185,87,182,117,178,134,161,143,145,134,142,108,136,78,129,66], undefined, .72),
  ],
  2: [
    cut(-1, [83, 91, 67, 87, 47, 70], [76,86,80,78,64,76,71,61,69,52,12,50,5,63,11,79,27,84,52,84,69,94,80,100], undefined, .75),
    cut(1, [107, 90, 126, 85, 151, 68], [113,86,111,78,127,76,121,63,127,52,178,51,188,60,188,76,174,84,141,83,127,94,113,100], undefined, .75),
  ],
  3: [
    cut(-1, [64, 49, 47, 75, 38, 113], [48,30,66,31,76,41,71,57,59,68,61,95,57,117,44,125,27,126,15,113,16,85,27,65,33,51], undefined, .77),
    cut(1, [122, 49, 142, 72, 152, 109], [117,31,162,28,183,34,187,154,176,168,124,168,116,158,116,58], undefined, .27),
  ],
  4: [
    cut(-1, [74, 49, 75, 63, 103, 70], [69,39,83,42,85,56,103,59,114,67,111,77,94,80,75,74,62,72,62,58], 'grip', .72),
    cut(1, [112, 50, 121, 67, 129, 81], [108,42,128,45,137,55,147,75,145,91,127,90,116,82,109,66], 'offGrip', .72),
  ],
  5: [
    cut(-1, [70, 93, 73, 118, 85, 148], [57,88,75,90,85,104,94,145,91,155,77,161,62,151,54,122,52,102], undefined, .55),
    cut(1, [128, 99, 125, 129, 115, 165], [124,94,144,95,151,109,141,144,128,180,112,184,100,175,102,156,111,123], undefined, .55),
  ],
  6: [
    cut(-1, [76, 80, 63, 67, 51, 41], [67,81,78,78,76,68,66,56,67,46,79,33,74,21,50,16,23,20,16,29,25,43,43,47,46,62], undefined, .65),
    cut(1, [114, 78, 132, 66, 144, 41], [107,76,113,82,132,72,149,56,150,46,170,41,184,28,171,20,151,17,125,20,118,31,129,42,138,46,136,56,122,67], undefined, .65),
  ],
  7: [
    cut(-1, [69, 36, 68, 50, 81, 57], [63,29,75,31,78,41,77,47,89,52,84,62,74,62,60,54,58,41], undefined, .6),
    cut(1, [118, 39, 123, 51, 112, 62], [116,31,129,37,134,51,128,62,113,68,107,59,116,47], undefined, .6),
  ],
  8: [
    cut(-1, [86, 51, 74, 57, 68, 48], [52,32,71,33,81,36,94,43,98,57,89,69,76,72,59,67,48,54], 'grip', .8),
    cut(1, [126, 71, 135, 85, 143, 101], [121,65,131,66,141,80,155,98,151,110,139,110,128,94,124,79]),
  ],
  9: [
    cut(-1, [93, 57, 69, 63, 51, 48], [30,39,53,35,62,39,81,39,97,46,100,64,90,78,69,80,50,79,30,68,27,54], 'grip', .61),
    cut(1, [146, 55, 151, 77, 163, 113], [136,44,151,43,166,53,168,67,165,83,179,93,185,114,179,128,163,132,148,121,145,105,144,87,138,67], undefined, .72),
  ],
  10: [
    cut(-1, [83, 91, 67, 86, 47, 66], [77,82,80,75,65,73,71,57,65,51,12,51,6,64,11,78,31,82,48,83,69,93,79,101], undefined, .75),
    cut(1, [107, 88, 125, 85, 151, 67], [112,80,110,75,130,74,121,58,128,51,180,52,187,63,183,79,165,85,144,84,125,94,113,99], undefined, .75),
  ],
  11: [
    cut(-1, [75, 49, 61, 58, 68, 45], [50,25,75,31,82,34,91,48,89,62,71,72,49,67,34,60,31,45,36,36], 'grip', .67),
    cut(1, [128, 46, 147, 67, 154, 102], [125,28,149,28,178,36,185,104,185,140,172,153,128,152,123,139,118,58], undefined, .24),
  ],
  12: [
    cut(-1, [59, 52, 46, 77, 77, 86], [36,26,68,25,79,40,77,58,64,67,73,76,89,81,90,98,74,105,43,94,25,85,24,64,29,56,24,45], 'grip', .58),
    cut(1, [141, 54, 146, 79, 131, 104], [129,53,141,49,157,58,168,75,155,102,134,115,117,107,129,89,132,74], 'offGrip', .57),
  ],
  13: [
    cut(-1, [67, 45, 50, 75, 42, 109], [51,26,74,28,85,41,79,54,68,65,65,86,63,107,53,126,33,123,22,113,20,89,30,75,33,54,37,37], undefined, .63),
    cut(1, [125, 45, 146, 77, 158, 109], [112,29,135,27,151,31,164,47,169,72,180,91,180,112,170,126,149,126,139,118,134,100,130,80,122,65], undefined, .63),
  ],
  14: [
    cut(-1, [65, 57, 49, 78, 41, 110], [64,40,78,46,74,60,67,71,64,86,62,108,52,124,35,124,21,113,20,91,30,79,37,66,45,55], undefined, .69),
    cut(1, [128, 57, 149, 79, 158, 110], [116,43,130,45,146,54,158,64,167,76,177,89,180,112,168,125,149,125,137,113,134,91,126,74], undefined, .69),
  ],
  15: [
    cut(-1, [62, 51, 50, 76, 42, 106], [36,29,58,30,77,37,84,46,76,61,69,71,61,95,60,108,51,126,34,127,19,114,17,91,24,77,24,63,13,57,20,42], undefined, .65),
    cut(1, [128, 52, 147, 77, 155, 108], [116,33,137,29,153,33,171,43,183,61,168,70,175,84,181,106,173,124,153,130,138,117,136,95,126,78,120,64], undefined, .65),
  ],
};

// The three raised enemy weapons have new barrels drawn by armament.ts.
// Remove the fixed opening while retaining the illustrated trigger hands.
const raisedBarrels: Readonly<Record<number, readonly number[]>> = {
  8: [48,13,62,12,70,19,77,32,70,38,61,39,56,32,47,28],
  9: [30,13,51,11,59,20,56,37,54,44,40,43,35,34,29,29],
  11: [58,15,72,14,80,20,82,31,76,42,62,41,60,32,56,27],
};

const TILE = 240;
const INSET = 7;
const CELL = 192;
const BAKE_SCALE = (TILE - 2 * INSET) / CELL;

interface Segment {
  image: HTMLCanvasElement;
  x: number;
  y: number;
}

interface Arm {
  profile: ArmCut;
  segments: readonly [Segment, Segment];
}

const atlases = new WeakMap<HTMLCanvasElement, ReadonlyMap<number, readonly Arm[]>>();

function trace(ctx: CanvasRenderingContext2D, edge: readonly number[]): void {
  ctx.beginPath();
  ctx.moveTo(edge[0], edge[1]);
  for (let i = 2; i < edge.length; i += 2) ctx.lineTo(edge[i], edge[i + 1]);
  ctx.closePath();
}

function segment(atlas: HTMLCanvasElement, cellX: number, cellY: number, profile: ArmCut,
  half: Side): Segment | undefined {
  const { shoulder, elbow, hand } = profile.joints;
  const { edge } = profile;
  const x = Math.floor(Math.min(...edge.filter((_, i) => i % 2 === 0)) * BAKE_SCALE) - 1;
  const y = Math.floor(Math.min(...edge.filter((_, i) => i % 2 === 1)) * BAKE_SCALE) - 1;
  const right = Math.ceil(Math.max(...edge.filter((_, i) => i % 2 === 0)) * BAKE_SCALE) + 1;
  const bottom = Math.ceil(Math.max(...edge.filter((_, i) => i % 2 === 1)) * BAKE_SCALE) + 1;
  const image = document.createElement('canvas');
  image.width = right - x;
  image.height = bottom - y;
  const ctx = image.getContext('2d');
  if (!ctx) return;
  ctx.translate(-x, -y);
  ctx.scale(BAKE_SCALE, BAKE_SCALE);
  trace(ctx, edge);
  ctx.clip();
  // Both slices contain the elbow seam by a few pixels. Their cuffs stay
  // contiguous when the sleeves bend, even after filtering at display size.
  const upperLength = Math.hypot(elbow.x - shoulder.x, elbow.y - shoulder.y);
  const lowerLength = Math.hypot(hand.x - elbow.x, hand.y - elbow.y);
  const axis = Math.atan2(
    (elbow.y - shoulder.y) / upperLength + (hand.y - elbow.y) / lowerLength,
    (elbow.x - shoulder.x) / upperLength + (hand.x - elbow.x) / lowerLength,
  );
  ctx.translate(elbow.x, elbow.y);
  ctx.rotate(axis);
  ctx.beginPath();
  ctx.rect(half < 0 ? -CELL * 2 : -3.2, -CELL * 2, CELL * 2 + 3.2, CELL * 4);
  ctx.clip();
  ctx.rotate(-axis);
  ctx.translate(-elbow.x, -elbow.y);
  ctx.drawImage(atlas, cellX - INSET, cellY - INSET, TILE, TILE,
    -INSET / BAKE_SCALE, -INSET / BAKE_SCALE, TILE / BAKE_SCALE, TILE / BAKE_SCALE);
  return { image, x: x / BAKE_SCALE, y: y / BAKE_SCALE };
}

/** Split the lit artwork on load and retain each cut as its own textured limb. */
export function prepareLimbs(atlas: HTMLCanvasElement, hero: boolean): void {
  if (atlases.has(atlas)) return;
  const ctx = atlas.getContext('2d');
  if (!ctx) return;
  const profiles = hero ? heroCuts : enemyCuts;
  const result = new Map<number, readonly Arm[]>();
  ctx.save();
  ctx.globalAlpha = 1;
  ctx.globalCompositeOperation = 'destination-out';
  ctx.fillStyle = '#000';
  for (const [frame, profilesForFrame] of Object.entries(profiles)) {
    const index = Number(frame);
    const x = index % 4 * TILE + INSET;
    const y = Math.floor(index / 4) * TILE + INSET;
    ctx.save();
    ctx.translate(x, y);
    ctx.scale(BAKE_SCALE, BAKE_SCALE);
    const opening = hero ? undefined : raisedBarrels[index];
    if (opening) {
      trace(ctx, opening);
      ctx.fill();
    }
    const arms: Arm[] = [];
    for (const profile of profilesForFrame) {
      const upper = segment(atlas, x, y, profile, -1);
      const lower = segment(atlas, x, y, profile, 1);
      if (upper && lower) arms.push({ profile, segments: [upper, lower] });
    }
    for (const { profile } of arms) {
      // Shade fabric beneath the sleeve. Only the outer arm can uncover the background.
      ctx.save();
      trace(ctx, profile.edge);
      ctx.clip();
      ctx.globalCompositeOperation = 'source-atop';
      ctx.fillStyle = hero ? '#371f2d' : index === 12 ? '#472a20' : '#2b1928';
      ctx.globalAlpha = .82;
      ctx.fillRect(0, 0, CELL, CELL);
      ctx.globalAlpha = 1;
      ctx.globalCompositeOperation = 'destination-out';
      const inner = hero ? 36 : index === 12 ? 59 : 43;
      const edgeX = 96 + profile.side * inner;
      ctx.fillRect(profile.side < 0 ? 0 : edgeX, 0, profile.side < 0 ? edgeX : CELL - edgeX, CELL);
      ctx.restore();
    }
    result.set(index, arms);
    ctx.restore();
  }
  ctx.restore();
  atlases.set(atlas, result);
}

/** Deform the elbow between the planted shoulder and the weapon or free hand. */
export function armJointPose(joints: ArmJoints, side: Side, stiffness: number,
  pose: LimbPose, anchor?: Vec2): ArmJoints {
  const { shoulder, elbow, hand } = joints;
  const { lean = 0, stride = 0, breathing = 0, recoil = 0, hurt = 0, aim = 0 } = pose;
  const swing = stiffness * side * stride;
  const turn = (pose.turn ?? 0) * stiffness;
  const brace = (pose.crouch ?? 0) * stiffness;
  // A gauntlet slides along the fore-end while its upper arm stays braced.
  const follow = anchor ? .36 * stiffness : .52;
  const nextHand = anchor ?? {
    x: hand.x + swing * 6 + turn * 3 - side * brace * 4 + stiffness * (lean * 3 + side * hurt * 5 + aim * 2),
    y: hand.y + swing * 4 - brace * 8 + stiffness * (breathing * 2 + recoil * 1.65 - hurt * 5),
  };
  return {
    shoulder: {
      x: shoulder.x + turn * 2 + stiffness * (lean * 1.6 + aim * 1.2 + side * hurt),
      y: shoulder.y - side * turn * 2 - brace * 1.8 + stiffness * (side * stride * 1.75 - breathing * 1.2 + recoil * .75),
    },
    elbow: {
      x: elbow.x + (nextHand.x - hand.x) * follow + stiffness * (side * breathing * 2 + aim * 4 + lean * 2),
      y: elbow.y - side * turn * 2.8 - brace * 2 + (nextHand.y - hand.y) * follow + swing * 2.3 + stiffness * (recoil * 1.75 - hurt * 3),
    },
    hand: nextHand,
  };
}

function drawSegment(ctx: CanvasRenderingContext2D, segment: Segment, from: Vec2, to: Vec2,
  nextFrom: Vec2, nextTo: Vec2): void {
  const originalAngle = Math.atan2(to.y - from.y, to.x - from.x);
  const dx = nextTo.x - nextFrom.x;
  const dy = nextTo.y - nextFrom.y;
  const stretch = Math.hypot(dx, dy) / Math.hypot(to.x - from.x, to.y - from.y);
  ctx.save();
  ctx.translate(nextFrom.x, nextFrom.y);
  ctx.rotate(Math.atan2(dy, dx));
  ctx.scale(stretch, 1);
  ctx.rotate(-originalAngle);
  ctx.translate(-from.x, -from.y);
  ctx.drawImage(segment.image, segment.x, segment.y,
    segment.image.width / BAKE_SCALE, segment.image.height / BAKE_SCALE);
  ctx.restore();
}

/** Use the same cell centre and displayed width as the torso sprite. */
export function drawLimbs(ctx: CanvasRenderingContext2D, atlas: HTMLCanvasElement, index: number,
  width: number, x: number, y: number, pose: LimbPose = {}): void {
  const arms = atlases.get(atlas)?.get(index);
  if (!arms?.length || width <= 0) return;
  const scale = width / CELL;
  const left = x - width / 2;
  const top = y - width / 2;
  ctx.save();
  ctx.translate(left, top);
  ctx.scale(scale, scale);
  for (const { profile, segments } of arms) {
    const { joints, side, stiffness, grip } = profile;
    const target = grip ? pose[grip] : undefined;
    const anchor = target && { x: (target.x - left) / scale, y: (target.y - top) / scale };
    const moved = armJointPose(joints, side, stiffness, pose, anchor);
    drawSegment(ctx, segments[0], joints.shoulder, joints.elbow, moved.shoulder, moved.elbow);
    drawSegment(ctx, segments[1], joints.elbow, joints.hand, moved.elbow, moved.hand);
  }
  ctx.restore();
}
