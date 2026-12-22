import { barrelTip } from '../core/ballistics';
import type { Enemy, GameState, Vec2, WeaponId } from '../core/types';

const TAU = Math.PI * 2;
const GOLD = '#ffc890';
const ICE = '#b7eee8';
const BOSS_PHASES = ['Blindage', 'Surcharge', 'Furie'];
const BOSS_COLORS = [GOLD, '#ffa194', '#edb4f1'];
const MACHINES = new Set(['robot', 'drone', 'explosive', 'rider', 'marshal', 'boss']);
const MAX_BURSTS = 24;
const MAX_SHOTS = 10;
const MAX_HITS = 18;
const MAX_MUZZLES = 7;
const WRECK_OFFSETS = [0, -22, 24];

const MUZZLES = {
  revolver: { smoke: 7, life: .32, brass: 3.2, speed: 59 },
  dual: { smoke: 6, life: .28, brass: 2.8, speed: 68 },
  shotgun: { smoke: 15, life: .54, brass: 5.2, speed: 85 },
  carbine: { smoke: 9, life: .38, brass: 4.1, speed: 111 },
} satisfies Record<WeaponId, { smoke: number; life: number; brass: number; speed: number }>;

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

interface Muzzle extends Cue {
  weapon: WeaponId;
  seed: number;
  scale: number;
}

interface Impact extends Cue {
  machine: boolean;
  radius: number;
  power: number;
  seed: number;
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

function drawMuzzle(ctx: CanvasRenderingContext2D, cue: Muzzle, age: number): void {
  const { pos, weapon, seed, scale } = cue;
  const { smoke, brass, life, speed } = MUZZLES[weapon];
  if (age < 0 || age > .7) return;
  for (let barrel = 0; barrel < (weapon === 'dual' ? 2 : 1); barrel++) {
    const side = weapon === 'dual' && barrel === 0 ? -1 : 1;
    const tip = barrelTip(side < 0 ? 'left' : weapon);
    const x = pos.x + tip.x * scale;
    const muzzleY = pos.y + tip.y * scale;
    const t = age / life;
    if (t < 1) {
      ctx.fillStyle = weapon === 'shotgun' ? '#e5c7a6' : '#cbbfc0';
      for (let puff = 0; puff < (weapon === 'shotgun' ? 3 : 2); puff++) {
        const drift = unit(seed + barrel * 7 + puff * 17) - .5;
        const plume = t * smoke * (1 + puff * .4);
        ctx.globalAlpha = .23 * (1 - t) ** 2 * Math.min(1, age / .045);
        ellipse(ctx, x + drift * plume * 2, muzzleY - plume * 1.65,
          2 + smoke * t * .85, 2 + smoke * t * .59);
        ctx.fill();
      }
    }

    const pump = weapon === 'shotgun' ? .18 : 0;
    const flight = age - pump;
    if (flight < 0 || flight > .48) continue;
    const air = Math.min(flight, .33);
    const bounce = flight - air;
    const landingX = x + side * (4 * scale + speed * air);
    const fallingY = muzzleY + (15 - 60 * air + 427 * air ** 2) * scale;
    const shellX = landingX + side * speed * bounce * .24;
    const shellY = fallingY + (-28 * bounce + 165 * bounce ** 2) * scale;
    const spin = side * (flight * 23 + seed % 5);
    if (bounce > 0) {
      ctx.globalAlpha = .21 * (1 - bounce / .15);
      ctx.fillStyle = '#d9ac84';
      ellipse(ctx, landingX, fallingY, 1 + bounce * 21, .8 + bounce * 8);
      ctx.fill();
    }
    ctx.save();
    ctx.globalAlpha = .9 * (1 - limit((flight - .3) / .18));
    ctx.translate(shellX, shellY);
    ctx.rotate(spin);
    ctx.fillStyle = weapon === 'shotgun' ? '#ae5748' : '#dfaa5b';
    ctx.fillRect(-brass / 2, -1.2, brass, 2.4);
    ctx.fillStyle = '#ffdf9a';
    ctx.fillRect(-brass / 2, -1.2, 1.2, 2.4);
    ctx.restore();
  }
}

function drawImpact(ctx: CanvasRenderingContext2D, cue: Impact, age: number, reduced: boolean): void {
  if (age < 0 || age > .29) return;
  const { pos, machine, radius, power, seed } = cue;
  const centerY = pos.y + radius * .55;
  const color = machine ? '#ffe4ad' : '#f2b886';
  const flash = limit(1 - age / .085);
  if (flash > 0) {
    ctx.globalAlpha = flash * (reduced ? .36 : .82);
    ctx.fillStyle = color;
    ellipse(ctx, pos.x, centerY, 2.3 + power * 2, 1.8 + power);
    ctx.fill();
  }
  if (reduced) return;
  ctx.strokeStyle = color;
  ctx.fillStyle = machine ? '#aeaaa1' : '#d09c76';
  ctx.lineWidth = 1.25;
  for (let i = 0; i < (machine ? 5 : 4); i++) {
    const drift = unit(seed + i * 19) * 2 - 1;
    const speed = 42 + 51 * unit(seed + i * 19 + 7);
    const x = pos.x + drift * age * speed;
    const y = centerY + speed * age * (1 - Math.abs(drift)) + 42 * age ** 2;
    if (machine && i < 3) {
      ctx.globalAlpha = .8 * limit(1 - age / .18);
      segment(ctx, { x: x - drift * 5, y: y - 4 }, { x, y });
    } else {
      ctx.globalAlpha = .34 * (1 - age / .29) * Math.min(1, age / .03);
      const size = 1.6 + power + age * 10;
      ellipse(ctx, x, y, size, size * .72);
      ctx.fill();
    }
  }
}

function drawBossWreck(ctx: CanvasRenderingContext2D, burst: Burst, age: number): void {
  const { x, y } = burst.pos;
  ctx.strokeStyle = '#e9b783';
  const shock = age / .57;
  if (shock < 1) {
    ctx.globalAlpha = .55 * (1 - shock) ** 2;
    ctx.lineWidth = 1.3 + 3 * (1 - shock);
    const radius = 23 + 88 * ease(shock);
    ellipse(ctx, x, y + 18, radius, radius * .37);
    ctx.stroke();
  }
  for (let i = 0; i < 3; i++) {
    const localAge = age - i * .12;
    if (localAge < 0 || localAge >= .85) continue;
    const progress = localAge / .85;
    const px = x + WRECK_OFFSETS[i] + (i - 1) * progress * 12;
    const py = y - i * 7 - progress * (31 + i * 5);
    const size = 13 + 19 * ease(progress);
    ctx.fillStyle = '#56434d';
    ctx.globalAlpha = .44 * (1 - progress) ** 2 * limit(localAge / .17);
    ellipse(ctx, px, py, size, size * .72);
    ctx.fill();
    if (localAge >= .17) continue;
    const flame = 1 - localAge / .17;
    ctx.fillStyle = i === 0 ? '#f3a268' : '#f4c597';
    ctx.globalAlpha = .69 * flame ** 2;
    ellipse(ctx, px, py, 5 + flame * (i === 0 ? 17 : 10), 4 + flame * 10);
    ctx.fill();
  }
}

function disintegrate(ctx: CanvasRenderingContext2D, burst: Burst, age: number, reduced: boolean): void {
  if (age < 0 || age >= (burst.heavy && !reduced ? 1.09 : .76)) return;
  const { x, y } = burst.pos;
  if (reduced) {
    ctx.globalAlpha = .6 * (1 - limit(age / .4));
    ctx.strokeStyle = burst.machine ? ICE : '#d7a07d';
    ctx.lineWidth = 1.5;
    ellipse(ctx, x, y, burst.heavy ? 32 : 16, burst.heavy ? 26 : 13);
    ctx.stroke();
    return;
  }
  if (burst.heavy) drawBossWreck(ctx, burst, age);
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
  private muzzles: Muzzle[] = [];
  private impacts: Impact[] = [];
  private lastBulletId = 0;
  private seenEvents: GameState['events'] | null = null;
  private seed = 0;

  reset(): void {
    this.boss = null;
    this.bossId = 0;
    this.phase = null;
    this.draw = null;
    this.bursts = [];
    this.shots = [];
    this.muzzles = [];
    this.impacts = [];
    this.lastBulletId = 0;
    this.seenEvents = null;
    this.seed = 0;
  }

  ingest(state: GameState): void {
    const { time, events } = state;
    const hero = state.entities.find(entity => entity.kind === 'hero');
    let newestBullet = this.lastBulletId;
    for (const entity of state.entities) {
      if (entity.kind === 'bullet') newestBullet = Math.max(newestBullet, entity.id);
    }
    if (hero && newestBullet > this.lastBulletId) {
      this.lastBulletId = newestBullet;
      const scale = hero.radius / 12;
      this.muzzles.push({
        at: time, pos: { ...hero.pos },
        weapon: state.weapon, seed: newestBullet, scale,
      });
      if (this.muzzles.length > MAX_MUZZLES) this.muzzles.shift();
    }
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

    const criticals = events.filter(event => event.type === 'critical').length;
    const delay = Math.min(.058, .2 / Math.max(1, criticals - 1));
    let shotOrder = 0;
    let lastShot: Shot | undefined;
    let lastKill: Vec2 | undefined;
    for (const { type, pos, data } of events) {
      if (!pos) continue;
      // Critical damage resolves in the simulation before the shot reaches its target on screen.
      const arrival = lastShot && lastShot.pos.x === pos.x && lastShot.pos.y === pos.y
        ? lastShot.at + lastShot.flight : time;
      if (type === 'kill' || type === 'explosion') {
        // An explosive drone can also detonate on its own, without a kill event.
        if (type === 'explosion' && lastKill?.x === pos.x && lastKill.y === pos.y) continue;
        if (type === 'kill') lastKill = pos;
        const enemyType = type === 'explosion' ? 'explosive' : String(data?.enemyType ?? '');
        const machine = MACHINES.has(enemyType);
        const heavy = enemyType === 'boss' || enemyType === 'marshal';
        this.bursts.push({ at: arrival, pos, machine, heavy, fragments: fragments(++this.seed, machine, heavy) });
      } else if (type === 'hit' && !data?.projectile) {
        const power = .45 + limit(Number(data?.damage ?? 8) / 22);
        const previous = this.impacts.find(hit => hit.at === arrival && hit.pos.x === pos.x && hit.pos.y === pos.y);
        if (previous) {
          previous.power = Math.min(2, previous.power + power * .24);
        } else {
          this.impacts.push({
            at: arrival, pos, machine: MACHINES.has(String(data?.enemyType ?? '')),
            radius: Math.max(4, Math.min(40, Number(data?.radius ?? 10))),
            power, seed: ++this.seed,
          });
          if (this.impacts.length > MAX_HITS) this.impacts.shift();
        }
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
    if (!reduced) {
      for (const muzzle of this.muzzles) drawMuzzle(ctx, muzzle, time - muzzle.at);
    }
    for (const burst of this.bursts) disintegrate(ctx, burst, time - burst.at, reduced);
    for (const hit of this.impacts) drawImpact(ctx, hit, time - hit.at, reduced);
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
