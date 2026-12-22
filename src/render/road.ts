import { Perspective, routes } from '../core/perspective';
import type { Entity, GameEvent, GameState, Vec2 } from '../core/types';

import { muzzlePoint, type Flight } from '../core/ballistics';

export class Road extends Perspective {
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
    const scale = e.kind === 'hero' ? this.heroScale(e.pos.y) : actor ? this.scale(e.pos.y) : this.objectScale(e.pos.y);
    const radius = e.radius * (projectile || e.kind === 'pickup' ? Math.max(.77, scale) : scale);
    let vel = e.vel;
    let data = e.data;
    if (projectile) {
      const ray = e.data.flight as Flight | undefined;
      if (ray) {
        Object.assign(pos, ray.point);
        vel = ray.velocity;
        data = { ...data, travel: Math.hypot(pos.x - ray.origin.x, pos.y - ray.origin.y) };
      }
    } else if (e.data.telegraph && typeof e.data.aimAngle === 'number') {
      const tip = muzzlePoint(pos, radius, 'sniper');
      const target = e.data.aimPoint as Vec2 | undefined;
      const angle = target ? Math.atan2(target.x - tip.x, target.y - tip.y) : e.data.aimAngle;
      data = { ...data, path: [tip.x, tip.y, tip.x + 800 * Math.sin(angle), tip.y + 800 * Math.cos(angle)] };
    }
    return { ...e, pos, radius, vel, data };
  }

  private event(event: GameEvent): GameEvent {
    if (!event.pos) return event;
    const pos = event.type === 'impact' && event.data?.point ? event.data.point as Vec2 : this.project(event.pos);
    let data = event.data;
    if (data?.to) data = { ...data, to: this.project(data.to as Vec2) };
    if ((event.type === 'special' || event.type === 'explosion') && data?.radius) {
      data = { ...data, center: event.pos, range: data.radius };
    }
    if (typeof data?.radius === 'number') {
      data = { ...data, radius: data.radius * (event.type === 'hit' || event.type === 'kill' || (event.type === 'impact' && !data.coverType) ? this.scale(event.pos.y) : this.objectScale(event.pos.y)) };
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
