import type { Vec2 } from './types';

// Coordinates on the 400 × 700 paintings. The last two values describe the
// visible half-width at the horizon and halfway down the playable ground.
export const routes = [
  [204, 266, 24, 178], // Saloon
  [205, 273, 15, 133], // Rails
  [202, 265, 36, 173], // Canyon
  [211, 286, 21, 166], // Gate
  [198, 268, 28, 163], // Relay
  [199, 251, 43, 176], // Rooftop
];

// Vesper is drawn larger than her collision circle. Muzzles follow the drawing,
// contacts keep the original size so the difficulty does not change.
export const HERO_SCALE = 1.3;

export class Perspective {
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

  objectScale(y: number): number {
    return Math.min(1.05, .39 + .65 * Math.max(0, y / 700));
  }

  scale(y: number): number {
    const depth = Math.max(0, Math.min(1, y / 700));
    return .61 + .83 * depth;
  }

  heroScale(y: number): number {
    return this.scale(y) * HERO_SCALE;
  }
}
