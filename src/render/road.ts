import type { Entity, GameEvent, GameState, Vec2 } from '../core/types';

// Coordinates on the 400 × 700 paintings. The last two values describe the
// visible half-width at the horizon and halfway down the playable ground.
const routes = [
  [204, 266, 24, 178], // Saloon
  [205, 273, 15, 133], // Rails
  [202, 265, 36, 173], // Canyon
  [211, 286, 21, 166], // Gate
  [198, 268, 28, 163], // Relay
  [199, 251, 43, 176], // Rooftop
];

export class Road {
  private readonly cx: number;
  private readonly horizon: number;
  private readonly half: number;
  private readonly bend: number;

  constructor(level: number) {
    const [cx, horizon, half, mid] = routes[level] ?? routes[0];
    this.cx = cx;
    this.horizon = horizon;
    this.half = half;
    // Rational interpolation through three measured widths. Unlike a quadratic
    // this stays monotonic even for the rapidly widening canyon.
    this.bend = (2 * mid - 200 - half) / (200 - mid);
  }

  private width(t: number): number {
    return this.half + (200 - this.half) * t * (1 + this.bend) / (1 + this.bend * t);
  }

  // Aim at chest height above the painted ground. Use the same offset for
  // bullet paths, event positions and touch input so all three stay aligned.
  private get farCenter(): number { return this.horizon - 14; }
  private get nearCenter(): number { return 670; }

  project({ x, y }: Vec2): Vec2 {
    const d = Math.max(0, y / 700);
    const t = d * (.69 + .31 * d);
    return {
      x: this.cx + (200 - this.cx) * t + (x - 200) * this.width(t) / 200,
      y: this.farCenter + (this.nearCenter - this.farCenter) * t,
    };
  }

  inverse({ x, y }: Vec2): Vec2 {
    const t = Math.max(0, (y - this.farCenter) / (this.nearCenter - this.farCenter));
    return {
      x: 200 + (x - this.cx - (200 - this.cx) * t) * 200 / this.width(t),
      y: 700 * (Math.sqrt(.69 ** 2 + 1.24 * t) - .69) / .62,
    };
  }

  constrain(point: Vec2, radius: number): Vec2 {
    const { x, y } = this.inverse(point);
    return this.project({
      x: Math.max(radius, Math.min(400 - radius, x)),
      y: Math.max(radius, Math.min(700 - radius, y)),
    });
  }

  scale(y: number): number {
    const depth = Math.max(0, Math.min(1, y / 700));
    return .61 + .83 * depth;
  }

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
      data = { ...data, radius: data.radius * (event.type === 'hit' ? this.scale(event.pos.y) : this.objectScale(event.pos.y)) };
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
