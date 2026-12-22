import type { Vec2 } from '../core/types';

interface Spring {
  value: number;
  velocity: number;
}

interface History {
  x: Spring;
  y: Spring;
  time: number;
  last: Vec2;
  aim: number;
  yaw: number;
  torso: number;
}

export interface Posture {
  breathing: number;
  aim: number;
  yaw: number;
  torso: number;
  cloth: { x: number; y: number; flutter: number };
}

const clamp = (x: number) => Math.max(-1, Math.min(1, x));

// Exact damped oscillator for a constant target over the sample interval.
// Slight overshoot allows the hem to carry on after a sudden stop.
function trail(s: Spring, target: number, dt: number): number {
  const offset = s.value - target;
  const decay = Math.exp(-11 * dt);
  const a = Math.cos(13 * dt);
  const b = Math.sin(13 * dt) / 13;
  s.value = target + decay * (offset * a + (s.velocity + 11 * offset) * b);
  s.velocity = decay * (s.velocity * a - (11 * s.velocity + 290 * offset) * b);
  return clamp(s.value);
}

export class Postures {
  private readonly history = new Map<number, History>();

  reset(): void { this.history.clear(); }

  retain(active: ReadonlySet<number>): void {
    for (const id of this.history.keys()) if (!active.has(id)) this.history.delete(id);
  }

  sample(id: number, time: number, pos: Vec2, radius: number, target: Vec2 | undefined,
    reduced: boolean, sheltered: boolean, peekSide = 0): Posture | undefined {
    if (reduced || radius <= 0) {
      this.history.delete(id);
      return;
    }
    let h = this.history.get(id);
    const aim = target ? clamp((target.x - pos.x) / Math.max(35, Math.abs(target.y - pos.y)) * 2) : 0;
    if (!h || time < h.time || time - h.time > .25 || Math.hypot(pos.x - h.last.x, pos.y - h.last.y) > 6 * radius) {
      h = { time, last: { ...pos }, x: { value: 0, velocity: 0 }, y: { value: 0, velocity: 0 }, aim, yaw: aim, torso: aim * .5 };
      this.history.set(id, h);
    }
    const dt = time - h.time;
    if (dt > 0) {
      const travel = 6 * radius * dt;
      trail(h.x, sheltered ? 0 : clamp((h.last.x - pos.x) / travel), dt);
      trail(h.y, sheltered ? 0 : clamp((h.last.y - pos.y) / travel), dt);
      h.aim += (aim - h.aim) * (1 - Math.exp(-dt * 16));
      // Look into the turn first. The shoulder girdle catches up as weight shifts.
      const dx = pos.x - h.last.x;
      const dy = pos.y - h.last.y;
      const lateral = dx / Math.max(Math.hypot(dx, dy), radius * dt * 3);
      const look = clamp(lateral * (target ? .52 : 1) + h.aim * .72 + peekSide * .65);
      h.yaw += (look - h.yaw) * (1 - Math.exp(-dt * 20));
      h.torso += (h.yaw - h.torso) * (1 - Math.exp(-dt * 9));
      h.time = time;
      h.last.x = pos.x;
      h.last.y = pos.y;
    }
    const phase = id * 2.4;
    const wind = Math.sin(time * 5.2 + phase) * .63 + Math.sin(time * 9.1 + id) * .37;
    const speed = Math.min(1, Math.hypot(h.x.value, h.y.value));
    return {
      breathing: Math.sin(time * (2.12 + (id % 5) * .086) + phase) * (1 - speed * .55),
      aim: h.aim, yaw: h.yaw, torso: h.torso,
      cloth: { x: clamp(h.x.value), y: clamp(h.y.value), flutter: wind * (sheltered ? .12 : .34 + speed * .66) },
    };
  }
}

// Undo the transform about the feet so a hand stays attached to the stock
// even while the chest leans and compresses independently of the weapon.
export function localGrip(point: Vec2 | undefined, ground: number, rotation: number,
  shear: number, stretch: number, breadth = 1): Vec2 | undefined {
  if (!point) return;
  const c = Math.cos(rotation);
  const s = Math.sin(rotation);
  const y = ((point.y - ground) * c - point.x * s) / stretch;
  return { x: (point.x * c + (point.y - ground) * s - shear * y) / breadth, y: ground + y };
}
