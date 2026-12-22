import type { GameState, Vec2 } from '../core/types';

const CAPACITY = 28;
const TAU = Math.PI * 2;

type Material = 'flesh' | 'metal' | 'wood' | 'stone';

interface Particle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  born: number;
  life: number;
  material: Material;
  spark: boolean;
}

interface Flash {
  x: number;
  y: number;
  born: number;
  radius: number;
  material: Material;
}

function finite(value: unknown, fallback: number): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
}

function hash(value: number): number {
  let x = Math.imul(value ^ (value >>> 16), 0x45d9f3b);
  x = Math.imul(x ^ (x >>> 16), 0x45d9f3b);
  return ((x ^ (x >>> 16)) >>> 0) / 0x100000000;
}

function materialOf(type: string, coverType: string, hero: boolean): Material {
  if (hero) return 'metal';
  if (coverType === 'crate' || /wood|bandit|sniper|charger|enforcer/i.test(type)) return coverType ? 'wood' : 'flesh';
  if (coverType === 'barrier' || /robot|drone|marshal|boss|explosive|rider/i.test(type)) return 'metal';
  return coverType ? 'stone' : 'flesh';
}

function palette(material: Material): { flash: string; dust: string; spark: string } {
  switch (material) {
    case 'metal': return { flash: '#d8f6f5', dust: '#81979b', spark: '#ffc879' };
    case 'wood': return { flash: '#ffd4a2', dust: '#bd8a5d', spark: '#f5bc76' };
    case 'stone': return { flash: '#e1d5bd', dust: '#aaa091', spark: '#f3d9a8' };
    default: return { flash: '#f6c39d', dust: '#bc8068', spark: '#ffd395' };
  }
}

/** Small bounded, event-driven impact effects. Direction points along the incoming shot. */
export class Impacts {
  private readonly particles: Particle[] = [];
  private readonly flashes: Flash[] = [];
  private seenEvents: GameState['events'] | null = null;
  private seed = 0;

  reset(): void {
    this.particles.length = 0;
    this.flashes.length = 0;
    this.seenEvents = null;
    this.seed = 0;
  }

  ingest(state: GameState): void {
    if (state.events === this.seenEvents) return;
    this.seenEvents = state.events;
    for (const event of state.events) {
      if (!event.pos || event.type !== 'impact') continue;
      const data = event.data ?? {};
      const coverType = String(data.coverType ?? '');
      const material = materialOf(String(data.enemyType ?? ''), coverType, data.hero === true);
      const isCoverBreak = data.coverBreak === true;
      const radius = Math.max(3, Math.min(42, finite(data.radius, isCoverBreak ? 16 : 10)));
      const direction = data.direction as Partial<Vec2> | undefined;
      const dx = finite(direction?.x, 0);
      const dy = finite(direction?.y, -1);
      const length = Math.hypot(dx, dy) || 1;
      const ux = dx / length;
      const uy = dy / length;
      const count = isCoverBreak ? 12 : material === 'metal' ? 7 : 5;
      const now = state.time;
      this.flashes.push({ x: event.pos.x, y: event.pos.y, born: now, radius, material });
      if (this.flashes.length > CAPACITY) this.flashes.shift();
      for (let i = 0; i < count; i++) {
        const key = ++this.seed;
        // Bias debris away from the shot, while keeping enough lateral spread to read as an impact.
        const angle = Math.atan2(-uy, -ux) + (hash(key * 29) - .5) * (isCoverBreak ? 2.5 : 1.65);
        const spark = material === 'metal' && (i % 3 !== 0);
        const speed = spark ? 45 + hash(key * 17) * 115 : 17 + hash(key * 19) * (isCoverBreak ? 58 : 29);
        this.particles.push({
          x: event.pos.x, y: event.pos.y,
          vx: Math.cos(angle) * speed, vy: Math.sin(angle) * speed - (spark ? 6 : 12),
          size: spark ? 1 + hash(key * 23) * 1.4 : 1.5 + hash(key * 31) * (isCoverBreak ? 3 : 1.8),
          born: now, life: spark ? .24 + hash(key * 37) * .12 : .31 + hash(key * 41) * .2,
          material, spark,
        });
      }
      while (this.particles.length > CAPACITY * 12) this.particles.shift();
    }
  }

  render(ctx: CanvasRenderingContext2D, state: GameState, reduced: boolean, terminalAge = 0): void {
    this.ingest(state);
    const now = state.time + terminalAge;
    for (let i = this.flashes.length - 1; i >= 0; i--) {
      const flash = this.flashes[i];
      const age = now - flash.born;
      if (age < 0 || age > .12) { if (age > .12) this.flashes.splice(i, 1); continue; }
      const colors = palette(flash.material);
      ctx.globalAlpha = (1 - age / .12) * (reduced ? .38 : .68);
      ctx.fillStyle = colors.flash;
      ctx.beginPath();
      ctx.ellipse(flash.x, flash.y, 1.5 + flash.radius * .09, 1.2 + flash.radius * .07, 0, 0, TAU);
      ctx.fill();
    }
    if (reduced) {
      this.particles.length = 0;
      return;
    }
    for (let i = this.particles.length - 1; i >= 0; i--) {
      const p = this.particles[i];
      const age = now - p.born;
      if (age < 0 || age >= p.life) { if (age >= p.life) this.particles.splice(i, 1); continue; }
      const t = age / p.life;
      const x = p.x + p.vx * age;
      const y = p.y + p.vy * age + 45 * age * age;
      const colors = palette(p.material);
      ctx.globalAlpha = (1 - t) * (p.spark ? .92 : .48);
      ctx.fillStyle = p.spark ? colors.spark : colors.dust;
      if (p.spark) {
        ctx.strokeStyle = colors.spark;
        ctx.lineWidth = 1;
        ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - p.vx * .035, y - p.vy * .035); ctx.stroke();
      } else {
        ctx.beginPath(); ctx.ellipse(x, y, p.size * (1 + t * .6), p.size * .7, 0, 0, TAU); ctx.fill();
      }
    }
  }
}
