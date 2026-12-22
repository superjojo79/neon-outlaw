import type { Vec2 } from './types';
import type { Perspective } from './perspective';

// Barrel tips in actor-local coordinates, measured on the firing poses.
const tips: Record<string, Vec2> = {
  revolver: { x: 10, y: -26 }, dual: { x: 9, y: -26 }, left: { x: -7, y: -26 },
  shotgun: { x: 10, y: -24 }, carbine: { x: 11, y: -26 },
  bandit: { x: -7.5, y: -16 }, robot: { x: -10, y: -14 }, drone: { x: 0, y: 1 },
  enforcer: { x: -4, y: -10 }, sniper: { x: 12, y: 5 }, rider: { x: 0, y: -10 },
  marshal: { x: 14, y: 6 }, boss: { x: 0, y: -5 },
  port: { x: -15, y: -15 }, starboard: { x: 15, y: -15 },
};

/** One visual firing direction per physical barrel, in screen coordinates. */
export interface Discharge {
  at: number;
  barrels: { name: string; angle: number }[];
}

export function barrelTip(name: string): Vec2 {
  return tips[name] ?? { x: 0, y: 0 };
}

export function muzzlePoint(pos: Vec2, radius: number, name: string): Vec2 {
  const tip = barrelTip(name);
  const scale = radius / (['boss', 'port', 'starboard'].includes(name) ? 16 : 12);
  return { x: pos.x + tip.x * scale, y: pos.y + tip.y * scale };
}

export interface Flight {
  origin: Vec2;
  point: Vec2;
  velocity: Vec2;
}

// Freeze the bearing at discharge. Projecting each point of a world-space
// line independently would bend it on the painted road.
export function flight(road: Perspective, shooter: Vec2, radius: number, barrel: string,
  angle: number, speed: number): Flight {
  const origin = muzzlePoint(road.project(shooter), radius * road.scale(shooter.y), barrel);
  return { origin, point: { ...origin },
    velocity: { x: Math.sin(angle) * speed * .62, y: Math.cos(angle) * speed * .62 } };
}

export function bearing(from: Vec2, to: Vec2): number {
  return Math.atan2(to.x - from.x, to.y - from.y);
}
