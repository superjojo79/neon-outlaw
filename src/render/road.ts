import { Perspective, routes } from '../core/perspective';
import type { Entity, GameEvent, GameState, Vec2 } from '../core/types';

// Barrel tips in actor-local coordinates, measured on the firing poses.
const tips: Record<string, Vec2> = {
  revolver: { x: 10, y: -26 }, dual: { x: 9, y: -26 }, left: { x: -7, y: -26 },
  shotgun: { x: 14, y: -26 }, carbine: { x: 17, y: -26 },
  bandit: { x: -8, y: -11 }, robot: { x: -10, y: -9 }, drone: { x: 0, y: -8 },
  enforcer: { x: -5, y: -8 }, sniper: { x: 18, y: 3 }, rider: { x: 0, y: -6 },
  marshal: { x: 19, y: 5 }, boss: { x: 0, y: -4 },
};

export function barrelTip(name: string): Vec2 {
  return tips[name] ?? { x: 0, y: 0 };
}

export function muzzlePoint(pos: Vec2, radius: number, name: string): Vec2 {
  const tip = barrelTip(name);
  const scale = radius / (name === 'boss' ? 16 : 12);
  return { x: pos.x + tip.x * scale, y: pos.y + tip.y * scale };
}

interface Launch extends Vec2 { radius: number; x0: number; y0: number; barrel: string }

export class Road extends Perspective {
  private objectScale(y: number): number {
    return Math.min(1.05, .39 + .65 * Math.max(0, y / 700));
  }

  // Pick by screen distance. An inverse-projected touch alone would require
  // pixel-perfect taps on the far end of the road.
  target(entities: readonly Entity[], point: Vec2): Entity | undefined {
    let best: Entity | undefined;
    let distance = Infinity;
    for (const e of entities) {
      if ((e.kind !== 'enemy' && e.kind !== 'boss') || e.hp <= 0 || e.pos.y < 0 || e.pos.y > 700) continue;
      const center = this.project(e.pos);
      const delta = Math.hypot(center.x - point.x, center.y - point.y);
      if (delta <= 23 + e.radius * this.scale(e.pos.y) && delta < distance) {
        best = e;
        distance = delta;
      }
    }
    return best;
  }

  private entity(e: Entity): Entity {
    const pos = this.project(e.pos);
    const projectile = e.kind === 'bullet' || e.kind === 'enemyBullet';
    const actor = e.kind === 'hero' || e.kind === 'enemy' || e.kind === 'boss';
    const scale = actor ? this.scale(e.pos.y) : this.objectScale(e.pos.y);
    const radius = e.radius * (projectile || e.kind === 'pickup' ? Math.max(.77, scale) : scale);
    let vel = e.vel;
    let data = e.data;
    if (projectile) {
      const next = this.project({ x: e.pos.x + e.vel.x / 60, y: e.pos.y + e.vel.y / 60 });
      // Blend the visual launch into the simulated path without moving hitboxes.
      const launch = e.data.launch as Launch | undefined;
      if (launch) {
        const start = this.project({ x: launch.x0, y: launch.y0 });
        const tip = muzzlePoint(this.project(launch), launch.radius * this.scale(launch.y), launch.barrel);
        const travel = Math.hypot(pos.x - start.x, pos.y - start.y);
        const adjust = (p: Vec2) => {
          const weight = Math.max(0, 1 - Math.hypot(p.x - start.x, p.y - start.y) / 110) ** 2;
          p.x += (tip.x - start.x) * weight;
          p.y += (tip.y - start.y) * weight;
        };
        adjust(pos);
        adjust(next);
        data = { ...data, travel: Math.min(travel, Math.hypot(pos.x - tip.x, pos.y - tip.y)) };
      }
      vel = { x: (next.x - pos.x) * 60, y: (next.y - pos.y) * 60 };
    } else if (e.data.telegraph && typeof e.data.aimAngle === 'number') {
      const path: number[] = [];
      for (let i = 0; i <= 800; i += 25) {
        const x = e.pos.x + Math.sin(e.data.aimAngle) * i;
        const y = e.pos.y + Math.cos(e.data.aimAngle) * i;
        if (y < 0 || x < -25 || x > 425) break;
        const p = this.project({ x, y });
        path.push(p.x, p.y);
      }
      data = { ...data, path };
    }
    return { ...e, pos, radius, vel, data };
  }

  private event(event: GameEvent): GameEvent {
    if (!event.pos) return event;
    const pos = this.project(event.pos);
    let data = event.data;
    if (data?.to) data = { ...data, to: this.project(data.to as Vec2) };
    if ((event.type === 'special' || event.type === 'explosion') && data?.radius) {
      data = { ...data, center: event.pos, range: data.radius };
    }
    if (typeof data?.radius === 'number') {
      data = { ...data, radius: data.radius * (event.type === 'hit' || event.type === 'kill' ? this.scale(event.pos.y) : this.objectScale(event.pos.y)) };
    }
    return { ...event, pos, data };
  }

  frame(state: GameState): GameState {
    const entities = state.entities.filter(e => e.pos.y >= 0).map(e => this.entity(e));
    entities.sort((a, b) => a.pos.y - b.pos.y);
    return { ...state, entities, events: state.events.map(event => this.event(event)) };
  }
}

export const roads = routes.map((_, level) => new Road(level));
