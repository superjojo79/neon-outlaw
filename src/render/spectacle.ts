import type { Enemy, GameState, Vec2 } from '../core/types';

const TAU = Math.PI * 2;
const GOLD = '#ffc890';
const ICE = '#b7eee8';
const BOSS_PHASES = ['Blindage', 'Surcharge', 'Furie'];
const BOSS_COLORS = [GOLD, '#ffa194', '#edb4f1'];
const MACHINES = new Set(['robot', 'drone', 'explosive', 'rider', 'boss']);
const MAX_BURSTS = 24;
const MAX_SHOTS = 10;

interface Cue {
  at: number;
  pos: Vec2;
}

interface BossCue extends Cue {
  id: number;
  radius: number;
  title: string;
  color: string;
  phase?: string;
}

interface Fragment {
  velocity: Vec2;
  spin: number;
  size: number;
  kind: 'plate' | 'cloth' | 'spark' | 'dust';
  color: string;
  life: number;
}

interface Burst extends Cue {
  machine: boolean;
  heavy: boolean;
  fragments: Fragment[];
}

interface Shot extends Cue {
  from: Vec2;
  flight: number;
  ricochet: boolean;
}

function limit(value: number): number {
  return Math.max(0, Math.min(1, value));
}

function ease(value: number): number {
  return 1 - (1 - limit(value)) ** 3;
}

function unit(seed: number): number {
  const hash = Math.imul((seed ^ (seed >>> 16)), 0x45d9f3b);
  return (Math.imul((hash ^ (hash >>> 16)), 0x45d9f3b) >>> 0) / 0x100000000;
}

function segment(ctx: CanvasRenderingContext2D, a: Vec2, b: Vec2): void {
  ctx.beginPath();
  ctx.moveTo(a.x, a.y);
  ctx.lineTo(b.x, b.y);
  ctx.stroke();
}

function ellipse(ctx: CanvasRenderingContext2D, x: number, y: number, w: number, h: number): void {
  ctx.beginPath();
  ctx.ellipse(x, y, w, h, 0, 0, TAU);
}

function bossEntrance(ctx: CanvasRenderingContext2D, cue: BossCue, pos: Vec2, age: number, reduced: boolean): void {
  const duration = cue.phase ? .94 : 1.24;
  if (age < 0 || age > duration) return;
  const reveal = reduced ? 1 : ease(age / .17);
  const fade = limit((duration - age) / .32);
  const titleX = cue.phase ? 200 : cue.pos.x < 200 ? 303 : 97;
  const titleY = cue.phase ? 101 : 87;
  ctx.globalAlpha = fade * reveal;
  ctx.textAlign = 'center';
  ctx.font = 'bold 19px Georgia, serif';
  const title = cue.phase ?? cue.title;
  const half = Math.max(43, ctx.measureText(title).width / 2 + 13);
  ctx.fillStyle = '#211524ce';
  ctx.beginPath();
  ctx.moveTo(titleX - half, titleY - 20);
  ctx.lineTo(titleX + half - 7, titleY - 20);
  ctx.lineTo(titleX + half, titleY - 13);
  ctx.lineTo(titleX + half, titleY + 9);
  ctx.lineTo(titleX - half + 7, titleY + 9);
  ctx.lineTo(titleX - half, titleY + 2);
  ctx.closePath();
  ctx.fill();
  ctx.fillStyle = cue.color;
  ctx.fillText(title, titleX, titleY);
  ctx.strokeStyle = cue.color;
  ctx.lineWidth = 1;
  segment(ctx, { x: titleX - half + 7, y: titleY + 9 }, { x: titleX - half + 7 + reveal * (half * 2 - 7), y: titleY + 9 });
  if (reduced) return;

  // Keep the frame outside the actor and its health bar.
  const gap = cue.radius * 1.3 + (1 - reveal) * 28;
  const y = Math.max(0, pos.y);
  ctx.globalAlpha = fade * reveal * .58;
  ctx.beginPath();
  for (const side of [-1, 1]) {
    const edge = pos.x + side * gap;
    ctx.moveTo(edge, y - 16);
    ctx.lineTo(edge + side * 8, y - 7);
    ctx.lineTo(edge + side * 8, y + 7);
    ctx.lineTo(edge, y + 16);
  }
  ctx.stroke();

  if (!cue.phase || age > .53) return;
  for (let wave = 0; wave < 2; wave++) {
    const progress = (age - wave * .085) / .42;
    if (progress < 0 || progress > 1) continue;
    const radius = cue.radius + 78 * ease(progress);
    ctx.globalAlpha = .46 * (1 - progress) ** 2;
    ctx.lineWidth = 3 - progress * 2;
    ellipse(ctx, cue.pos.x, cue.pos.y + 13, radius, radius * .55);
    ctx.stroke();
  }
}

function fragments(seed: number, machine: boolean, heavy: boolean): Fragment[] {
  const count = heavy ? 23 : machine ? 14 : 10;
  return Array.from({ length: count }, (_, index) => {
    const key = seed * 31 + index * 13;
    const angle = TAU * unit(key);
    const spark = machine && index % 3 === 1;
    const dust = index % 3 === 2;
    const speed = dust ? 17 + 27 * unit(key + 1) : 33 + (spark ? 205 : 130) * unit(key + 1);
    return {
      velocity: { x: Math.cos(angle) * speed, y: Math.sin(angle) * speed * .66 - (dust ? 14 : 35) },
      spin: (unit(key + 2) - .5) * 16,
      size: (2 + 4 * unit(key + 3)) * (heavy ? 1.5 : 1),
      kind: spark ? 'spark' : dust ? 'dust' : machine ? 'plate' : 'cloth',
      color: dust ? machine ? '#7d8c96' : '#d09a74'
        : machine ? index % 2 ? '#f5ae75' : '#9ec3c7' : index % 2 ? '#b37650' : '#e3b897',
      life: (dust ? .62 : spark ? .32 : .52) + .13 * unit(key + 4),
    };
  });
}

function disintegrate(ctx: CanvasRenderingContext2D, burst: Burst, age: number, reduced: boolean): void {
  if (age < 0 || age >= .76) return;
  const { x, y } = burst.pos;
  if (reduced) {
    ctx.globalAlpha = .6 * (1 - limit(age / .4));
    ctx.strokeStyle = burst.machine ? ICE : '#d7a07d';
    ctx.lineWidth = 1.5;
    ellipse(ctx, x, y, burst.heavy ? 32 : 16, burst.heavy ? 26 : 13);
    ctx.stroke();
    return;
  }
  for (const part of burst.fragments) {
    if (age >= part.life) continue;
    const t = age / part.life;
    const dust = part.kind === 'dust';
    const drift = dust ? age * (1 - age * .44) : age;
    const px = x + part.velocity.x * drift;
    const py = y + part.velocity.y * drift + (dust ? 6 : 152) * age * age;
    ctx.fillStyle = part.color;
    if (dust) {
      ctx.globalAlpha = .23 * Math.min(1, age / .09) * (1 - t);
      ellipse(ctx, px, py, part.size * (1 + t * 1.8), part.size * (.72 + t));
      ctx.fill();
    } else if (part.kind === 'spark') {
      ctx.globalAlpha = .9 * (1 - t);
      ctx.strokeStyle = part.color;
      ctx.lineWidth = 1 + (1 - t) * 1.3;
      const trail = Math.min(age, .07) * (1 - t * .6);
      segment(ctx, { x: px - part.velocity.x * trail, y: py - (part.velocity.y + 304 * age) * trail }, { x: px, y: py });
    } else {
      ctx.save();
      ctx.globalAlpha = .88 * (1 - t ** 2);
      ctx.translate(px, py);
      ctx.rotate(part.spin * (.23 + age));
      const size = part.size;
      ctx.beginPath();
      ctx.moveTo(-size, -size * .2);
      ctx.lineTo(size * .55, -size * .51);
      ctx.lineTo(size, size * .26);
      ctx.lineTo(-size * .32, size * .62);
      ctx.closePath();
      ctx.fill();
      if (part.kind === 'plate') {
        ctx.strokeStyle = '#e3f2d9';
        ctx.lineWidth = .65;
        segment(ctx, { x: -size, y: -size * .2 }, { x: size * .55, y: -size * .51 });
      }
      ctx.restore();
    }
  }
}

function drawSweep(ctx: CanvasRenderingContext2D, pos: Vec2, age: number, reduced: boolean): void {
  const t = age / .115;
  if (t < 0 || t >= 1) return;
  ctx.strokeStyle = GOLD;
  ctx.lineWidth = reduced ? 1 : 2;
  ctx.globalAlpha = (1 - t) * .78;
  for (const side of [-1, 1]) {
    const radius = reduced ? 26 : 16 + 32 * ease(t);
    const angle = -Math.PI * (.2 + (reduced ? 0 : .7 * ease(t)));
    const start = side === 1 ? angle : Math.PI - angle - 1.05;
    ctx.beginPath();
    ctx.ellipse(pos.x + side * 4, pos.y - 5, radius, radius * .74, side * .49, start, start + 1.05);
    ctx.stroke();
  }
}

function shotWake(ctx: CanvasRenderingContext2D, shot: Shot, age: number, reduced: boolean): void {
  const impact = age - shot.flight;
  const { from, pos, ricochet } = shot;
  const color = ricochet ? ICE : GOLD;
  if (!reduced && age >= 0 && impact < .17) {
    const span = Math.hypot(pos.x - from.x, pos.y - from.y) || 1;
    const dx = (pos.x - from.x) / span;
    const dy = (pos.y - from.y) / span;
    const head = span * limit(age / shot.flight);
    const tail = span * limit((age - .032) / (shot.flight + .14));
    ctx.globalAlpha = .57 * (1 - limit(impact / .17));
    ctx.strokeStyle = color;
    ctx.lineWidth = .95;
    for (const side of [-1, 1]) {
      const spread = side * (ricochet ? 2 : 5);
      ctx.beginPath();
      ctx.moveTo(from.x + dx * tail - dy * spread, from.y + dy * tail + dx * spread);
      ctx.quadraticCurveTo(from.x + dx * (head + tail) / 2 - dy * spread * 1.6,
        from.y + dy * (head + tail) / 2 + dx * spread * 1.6, from.x + dx * head, from.y + dy * head);
      ctx.stroke();
    }
  }

  const t = (reduced ? age : impact) / .23;
  if (t < 0 || t >= 1) return;
  const radius = reduced ? 16 : 12 + 23 * ease(t);
  ctx.globalAlpha = .85 * (1 - t) ** 2;
  ctx.strokeStyle = color;
  ctx.lineWidth = 1.3;
  ctx.beginPath();
  for (let i = 0; i < 4; i++) {
    const angle = i * TAU / 4 + .25;
    ctx.moveTo(pos.x + Math.cos(angle) * radius, pos.y + Math.sin(angle) * radius);
    ctx.arc(pos.x, pos.y, radius, angle, angle + .43);
  }
  ctx.stroke();
}

export class Spectacle {
  private boss: BossCue | null = null;
  private bossId = 0;
  private phase: BossCue | null = null;
  private draw: Cue | null = null;
  private bursts: Burst[] = [];
  private shots: Shot[] = [];
  private seenEvents: GameState['events'] | null = null;
  private seed = 0;

  reset(): void {
    this.boss = null;
    this.bossId = 0;
    this.phase = null;
    this.draw = null;
    this.bursts = [];
    this.shots = [];
    this.seenEvents = null;
    this.seed = 0;
  }

  ingest(state: GameState): void {
    const { time, events } = state;
    const boss = state.entities.find(entity => entity.kind === 'boss'
      || (entity.kind === 'enemy' && (entity as Enemy).enemyType === 'marshal'));
    if (boss && boss.id !== this.bossId && boss.pos.y >= -boss.radius * .25) {
      this.bossId = boss.id;
      this.boss = {
        at: time, pos: { ...boss.pos }, id: boss.id, radius: boss.radius,
        title: boss.kind === 'boss' ? 'Le Baron Neon' : 'Le Marshal',
        color: boss.kind === 'boss' ? GOLD : ICE,
      };
    }
    if (this.seenEvents === events) return;
    this.seenEvents = events;
    if (!events.length) return;

    const hero = state.entities.find(entity => entity.kind === 'hero');
    const criticals = events.filter(event => event.type === 'critical').length;
    const delay = Math.min(.058, .2 / Math.max(1, criticals - 1));
    let shotOrder = 0;
    let lastShot: Shot | undefined;
    let lastKill: Vec2 | undefined;
    for (const { type, pos, data } of events) {
      if (!pos) continue;
      if (type === 'kill' || type === 'explosion') {
        // An explosive drone can also detonate on its own, without a kill event.
        if (type === 'explosion' && lastKill?.x === pos.x && lastKill.y === pos.y) continue;
        if (type === 'kill') lastKill = pos;
        const enemyType = type === 'explosion' ? 'explosive' : String(data?.enemyType ?? '');
        const machine = MACHINES.has(enemyType);
        const heavy = enemyType === 'boss' || enemyType === 'marshal';
        // The world resolves criticals immediately. Match their same-frame kill by position.
        const at = lastShot && lastShot.pos.x === pos.x && lastShot.pos.y === pos.y
          ? lastShot.at + lastShot.flight : time;
        this.bursts.push({ at, pos, machine, heavy, fragments: fragments(++this.seed, machine, heavy) });
      } else if (type === 'bossPhase' && this.boss) {
        const phase = Number(data?.phase ?? 1) - 1;
        this.phase = { ...this.boss, at: time, pos, phase: BOSS_PHASES[phase], color: BOSS_COLORS[phase] ?? GOLD };
      } else if (type === 'duelStart') {
        this.draw = { at: time, pos };
      } else if (type === 'critical' && hero) {
        const from = { x: hero.pos.x, y: hero.pos.y - hero.radius * 1.15 };
        const flight = .05 + Math.hypot(pos.x - from.x, pos.y - from.y) / 9100;
        lastShot = { at: time + shotOrder * delay, pos, from, flight, ricochet: false };
        this.shots.push(lastShot);
        shotOrder++;
      } else if (type === 'ricochet') {
        const to = data?.to as Vec2 | undefined;
        if (to && Number.isFinite(to.x) && Number.isFinite(to.y)) {
          const at = lastShot ? lastShot.at + lastShot.flight : time;
          lastShot = { at, pos: to, from: pos, flight: .045, ricochet: true };
          this.shots.push(lastShot);
        }
      }
    }
    if (this.bursts.length > MAX_BURSTS) this.bursts.splice(0, this.bursts.length - MAX_BURSTS);
    if (this.shots.length > MAX_SHOTS) this.shots.splice(0, this.shots.length - MAX_SHOTS);
  }

  render(ctx: CanvasRenderingContext2D, state: GameState, reduced: boolean, terminalAge: number): void {
    const time = state.time + terminalAge;
    ctx.save();
    for (const burst of this.bursts) disintegrate(ctx, burst, time - burst.at, reduced);
    if (this.draw) drawSweep(ctx, this.draw.pos, time - this.draw.at, reduced);
    for (const shot of this.shots) shotWake(ctx, shot, time - shot.at, reduced);
    const cue = this.phase ?? this.boss;
    if (cue && time - cue.at <= 1.24) {
      const entity = state.entities.find(({ id }) => id === cue.id);
      if (entity) bossEntrance(ctx, cue, entity.pos, time - cue.at, reduced);
    }
    ctx.restore();
  }
}
