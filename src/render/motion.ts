import type { Vec2 } from '../core/types';

type Side = -1 | 1;

interface FootPose extends Vec2 {
  lift: number;
}

interface FootContact extends Vec2 {
  side: Side;
  age: number;
}

export interface GaitPose {
  // Distances are relative to the width of the atlas tile as drawn.
  lean: number;
  stride: number;
  run: number;
  forward: number;
  bob: number;
  feet: readonly [FootPose, FootPose];
  contact?: FootContact;
}

interface GaitState {
  time: number;
  pos: Vec2;
  phase: number;
  strength: number;
  run: number;
  speed: number;
  travelSpeed: number;
  direction: Vec2;
  contact?: FootContact & { time: number };
}

const profiles = {
  vesper: { stride: 2.45, reach: .082, lift: .091 },
  bandit: { stride: 1.95, reach: .072, lift: .077 },
  robot: { stride: 2.05, reach: .067, lift: .084 },
  enforcer: { stride: 2.12, reach: .047, lift: .061 },
  sniper: { stride: 2.05, reach: .051, lift: .065 },
  charger: { stride: 1.76, reach: .054, lift: .099 },
  rider: { stride: 1.85, reach: .031, lift: .079 },
  marshal: { stride: 2.05, reach: .050, lift: .057 },
  boss: { stride: 2.2, reach: .047, lift: .054 },
};

function foot(phase: number, direction: Vec2, reach: number, lift: number, support: number): FootPose {
  const swing = Math.max(0, (phase - support) / (1 - support));
  // The supporting foot moves back at a constant rate in actor coordinates.
  // The free foot accelerates forward and clears the floor before it lands.
  const advance = phase < support ? 1 - 2 * phase / support : -Math.cos(Math.PI * swing);
  return {
    x: direction.x * advance * reach,
    y: direction.y * advance * reach,
    lift: Math.sin(Math.PI * swing) ** 2 * lift,
  };
}

export class GroundGait {
  private readonly actors = new Map<number, GaitState>();

  reset(): void {
    this.actors.clear();
  }

  retain(active: ReadonlySet<number>): void {
    for (const id of this.actors.keys()) {
      if (!active.has(id)) this.actors.delete(id);
    }
  }

  sample(id: number, time: number, pos: Vec2, radius: number, type: string, reduced = false, spriteWidth = radius * 2.8): GaitPose | undefined {
    const profile = profiles[type as keyof typeof profiles];
    if (reduced || !Object.hasOwn(profiles, type) || radius <= 0) {
      this.actors.delete(id);
      return;
    }
    let actor = this.actors.get(id);
    if (!actor || time < actor.time) {
      actor = { time, pos: { ...pos }, phase: (id % 8) / 8, strength: 0, run: 0, speed: 0, travelSpeed: 0, direction: { x: 0, y: 0 } };
      this.actors.set(id, actor);
    }
    const dt = time - actor.time;
    const dx = pos.x - actor.pos.x;
    const dy = pos.y - actor.pos.y;
    const distance = Math.hypot(dx, dy);
    const diameter = radius * 2;
    if (dt > .25 || distance > diameter * 3) {
      this.actors.delete(id);
      return this.sample(id, time, pos, radius, type, reduced, spriteWidth);
    }
    if (dt > 0) actor.travelSpeed = distance / dt / spriteWidth;
    const speed = actor.travelSpeed;
    const moving = speed > .08;
    if (dt > 0) {
      const target = Math.min(1, Math.max(0, (speed - .08) / .95));
      const balance = 1 - Math.exp(-dt * (target > actor.strength ? 15 : 12));
      actor.strength += (target - actor.strength) * balance;
      actor.speed += (speed - actor.speed) * balance;
      const runTarget = Math.min(1, Math.max(0, type === 'vesper' ? (speed - 1.25) / .95 : (speed - .86) / .99));
      actor.run += (runTarget - actor.run) * (1 - Math.exp(-dt * 9));
      if (moving) {
        const turn = 1 - Math.exp(-dt * 26);
        actor.direction.x += (dx / distance - actor.direction.x) * turn;
        actor.direction.y += (dy / distance - actor.direction.y) * turn;
      }
    }

    const support = .66 - .12 * actor.run;
    const maxReach = profile.reach * (.82 + .43 * actor.run);
    // Match stance travel to screen-space displacement when the sprite's
    // available leg extension and the cadence limit allow it.
    const cadence = Math.min(4.1, Math.max(1.05, speed * support / (maxReach * profile.stride)));
    const pace = cadence * Math.min(1, speed / .6);
    const reach = Math.min(maxReach * actor.strength, actor.speed * support / (2 * Math.max(.6, pace)));
    const lift = profile.lift * (.53 + .47 * actor.run) * actor.strength;

    if (dt > 0) {
      const previous = actor.phase;
      if (moving) {
        const next = previous + dt * pace;
        actor.phase = next % 1;
        const plant = Math.floor(next * 2);
        if (plant > Math.floor(previous * 2)) {
          const landing = foot(0, actor.direction, reach, lift, support);
          actor.contact = {
            side: plant % 2 ? 1 : -1,
            x: landing.x,
            y: landing.y,
            age: 0,
            time: actor.time + dt * (plant / 2 - previous) / (next - previous),
          };
        }
      } else {
        // Finish a step already in the air, then let both feet settle.
        const halfPhase = previous % .5;
        if (halfPhase > support - .5) {
          actor.phase = Math.min(previous + dt * 3, (Math.floor(previous * 2) + 1) / 2) % 1;
        }
      }
      actor.time = time;
      actor.pos = { ...pos };
    }
    if (actor.strength < .008) return;
    const left = foot(actor.phase, actor.direction, reach, lift, support);
    const right = foot((actor.phase + .5) % 1, actor.direction, reach, lift, support);
    const contact = actor.contact;
    const age = contact ? time - contact.time : Infinity;
    return {
      lean: actor.direction.x * actor.strength,
      stride: Math.sin(actor.phase * Math.PI * 2) * actor.strength,
      run: actor.run,
      forward: actor.direction.y * actor.strength,
      bob: -(Math.sin(actor.phase * Math.PI * 2) ** 2) * (.009 + .014 * actor.run) * actor.strength,
      feet: [left, right],
      contact: contact && age < .17 ? { side: contact.side, x: contact.x, y: contact.y, age } : undefined,
    };
  }
}

const TILE = 240;
const INSET = 7;

export function drawGaitSprite(ctx: CanvasRenderingContext2D, image: HTMLCanvasElement, index: number,
  width: number, x: number, y: number, gait?: GaitPose, shielded = false, crouch = 0): void {
  ctx.imageSmoothingQuality = 'medium';
  const size = width * TILE / (TILE - 2 * INSET);
  const sourceX = index % 4 * TILE;
  const sourceY = Math.floor(index / 4) * TILE;
  const left = x - size / 2;
  const top = y - size / 2;
  if (!gait && crouch <= 0) {
    ctx.drawImage(image, sourceX, sourceY, TILE, TILE, left, top, size, size);
    return;
  }
  // The top edge of each lower section stays fixed. The shear and compression
  // accumulate toward the feet, leaving the coat, rifle and shooting pose in place.
  const cut = 174;
  const upper = cut / TILE * size;
  const lower = size - upper;
  ctx.drawImage(image, sourceX, sourceY, TILE, cut, left, top, size, upper);
  const restingFoot = { x: 0, y: 0, lift: 0 };
  for (const [i, pose] of (gait?.feet ?? [restingFoot, restingFoot]).entries()) {
    const offset = i * size / 2;
    ctx.save();
    ctx.translate(left + offset, top + upper);
    if (!shielded || i === 0) {
      ctx.transform(1, 0, pose.x * width / lower, 1 + (pose.y - pose.lift) * width / lower, 0, 0);
    }
    const column = sourceX + i * TILE / 2;
    if (crouch > 0 && (!shielded || i === 0)) {
      const knee = 207;
      const half = lower / 2;
      const bend = (i === 0 ? -1 : 1) * width * .033 * Math.min(1, crouch);
      ctx.save();
      ctx.transform(1, 0, bend / half, 1, 0, 0);
      ctx.drawImage(image, column, sourceY + cut, TILE / 2, knee - cut, 0, 0, size / 2, half);
      ctx.restore();
      ctx.translate(bend, half);
      ctx.transform(1, 0, -bend / half, 1, 0, 0);
      ctx.drawImage(image, column, sourceY + knee, TILE / 2, TILE - knee, 0, 0, size / 2, half);
    } else {
      ctx.drawImage(image, column, sourceY + cut, TILE / 2, TILE - cut, 0, 0, size / 2, lower);
    }
    ctx.restore();
  }
}
