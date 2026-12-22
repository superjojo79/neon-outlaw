import { bearing, flight, muzzlePoint, type Discharge, type Flight } from './ballistics';
import { Perspective } from './perspective';
import { MAX_FOREGROUND } from './viewport';
import { approachLane, separateGroup } from './spacing';
import { moveGround } from './tactics';
import type { Bullet, Enemy, Hero, Pickup, GameState, WorldConfig, Vec2, GameEvent, Entity, WeaponId } from './types';
import { Rng } from './rng';
import { circleCollision, clamp } from './collision';

const STEP = 1 / 60;
const EPSILON = 1e-9;
export const SPECIAL_COOLDOWN = 9;
export const SPECIAL_RADIUS = 270;
export const DUEL_DURATION = 3;
export const DUEL_COOLDOWN = 15;
const DUEL_TIME_SCALE = 0.2;
const MARK_REACH = 34;
/** Automatic aim only corrects slightly. A chosen target may be well to the side. */
const AUTO_ARC = .45;
const CHOSEN_ARC = 2;
const FREE_ARC = 1.35;
/** Bearing tolerance of the aiming stick, and the edge kept by the current target. */
const STICK_CONE = .35;
const STICK_HOLD = .06;
const WEAPONS = {
  revolver: { damage: 1, rate: 1, pellets: 1, speed: 700, ttl: 1.5 },
  dual: { damage: 0.78, rate: 1.08, pellets: 2, speed: 700, ttl: 1.4 },
  shotgun: { damage: 0.62, rate: 0.68, pellets: 5, speed: 630, ttl: 0.52 },
  carbine: { damage: 1.48, rate: 0.78, pellets: 1, speed: 965, ttl: 1.25 },
} as const;

const ENEMIES = {
  bandit:   { radius: 16, hp: 1.00, speed: 1.00, score: 100, xp: 50,  credits: 10, interval: 2.8 },
  robot:    { radius: 19, hp: 1.35, speed: 0.75, score: 150, xp: 65,  credits: 14, interval: 3.2 },
  drone:    { radius: 13, hp: 0.65, speed: 1.35, score: 130, xp: 55,  credits: 12, interval: 2.2 },
  enforcer: { radius: 24, hp: 1.70, speed: 0.60, score: 220, xp: 85,  credits: 18, interval: 2.6 },
  sniper:   { radius: 15, hp: 0.92, speed: 0.68, score: 180, xp: 75,  credits: 16, interval: 3.8 },
  charger:  { radius: 19, hp: 1.15, speed: 0.88, score: 190, xp: 72,  credits: 16, interval: 0.0 },
  explosive: { radius: 15, hp: 0.72, speed: 1.22, score: 170, xp: 68, credits: 15, interval: 0 },
  rider:    { radius: 20, hp: 1.25, speed: 0.89, score: 210, xp: 82, credits: 17, interval: 3.2 },
  marshal:  { radius: 30, hp: 3.65, speed: 0.55, score: 520, xp: 220, credits: 62, interval: 2.15 },
  boss:     { radius: 40, hp: 8.00, speed: 0.50, score: 1000, xp: 500, credits: 150, interval: 2.0 },
} as const;

interface Aim {
  /** Aimed point in projectile space, projected when the world has a road. */
  point: Vec2;
  arc: number;
}

export class World {
  private nextId = 1;
  state: GameState;
  private rng: Rng;
  private config: WorldConfig;
  private road?: Perspective;
  private spawnTimer = 0;
  private hero: Hero;
  private bullets: Bullet[] = [];
  private enemies: Enemy[] = [];
  private pickups: Pickup[] = [];
  private enemyBullets: Bullet[] = [];
  private fireTimer = 0;
  private cover: Entity[] = [];
  private gunslinger = 0;
  private cyber = 0;
  private deadeye = 0;
  private shieldRegenAt = 0;
  private shots = 0;
  private duelExtension = 0;
  private duelKills = 0;
  private duelHits = new Set<number>();
  private specialPending = false;
  private freeAim: number | null = null;
  private events: GameEvent[] = [];
  private duelEvents: GameEvent[] = [];

  constructor(config: WorldConfig, seed = 1) {
    this.config = config;
    if (config.roadIndex !== undefined) this.road = new Perspective(config.roadIndex);
    this.rng = new Rng(seed);
    this.hero = {
      id: this.nextId++, kind: 'hero',
      pos: { x: config.width / 2, y: config.height - 80 },
      vel: { x: 0, y: 0 }, radius: 18, hp: 100, maxHp: 100,
      damage: 12, fireRate: 4, volley: 1, speed: 260, armor: 0, data: {},
    };
    this.state = {
      time: 0, entities: [], score: 0, combo: 0, maxCombo: 0, comboTimer: 0,
      level: 1, enemiesToSpawn: config.totalEnemies, kills: 0, earnedXp: 0, credits: 0,
      specialCooldown: 0, wave: 1, waveCount: Math.max(1, Math.ceil(config.totalEnemies / this.waveSize)),
      duelRemaining: 0, duelCooldown: 0, duelDuration: DUEL_DURATION, duelCooldownMax: DUEL_COOLDOWN,
      markedIds: [], shield: 0, maxShield: 0, weapon: 'revolver',
      phase: 'playing', events: [],
    };
    this.cover = (config.cover ?? []).map(({ x, y, coverType }) => {
      const barrier = coverType === 'barrier';
      const hp = barrier ? 85 : 46;
      return {
        id: this.nextId++, kind: 'cover', pos: { x, y }, vel: { x: 0, y: 0 },
        radius: barrier ? 29 : 23, hp, maxHp: hp, data: { coverType },
      };
    });
  }

  private get waveSize(): number {
    return Math.max(1, this.config.waveSize ?? this.config.totalEnemies);
  }

  get heroEntity(): Hero { return this.hero; }
  get enemiesList(): Enemy[] { return this.enemies; }
  get bulletsList(): Bullet[] { return this.bullets; }
  get enemyBulletsList(): Bullet[] { return this.enemyBullets; }
  get pickupsList(): Pickup[] { return this.pickups; }
  get heroHp(): number { return this.hero.hp; }
  get heroMaxHp(): number { return this.hero.maxHp; }
  get heroDamage(): number { return Math.round((this.hero.damage + (this.gunslinger >= 1 ? 3 : 0)) * WEAPONS[this.state.weapon].damage); }
  get heroFireRate(): number { return (this.hero.fireRate + (this.gunslinger >= 2 ? 0.7 : 0)) * WEAPONS[this.state.weapon].rate; }
  get heroVolley(): number { return this.state.weapon === 'revolver' ? this.hero.volley : WEAPONS[this.state.weapon].pellets; }
  get heroArmor(): number { return this.hero.armor; }
  get heroSpeed(): number { return this.hero.speed; }

  moveHero(dx: number, dy: number): void {
    this.moveHeroTo(this.hero.pos.x + dx, this.hero.pos.y + dy);
  }

  moveHeroTo(x: number, y: number): void {
    if (this.state.phase !== 'playing' || this.state.duelRemaining > 0) return;
    this.hero.pos.x = clamp(x, this.hero.radius, this.config.width - this.hero.radius);
    this.hero.pos.y = clamp(y, this.hero.radius, this.config.height - this.hero.radius);
  }

  followTarget(x: number, y: number, dt: number): void {
    if (!Number.isFinite(x) || !Number.isFinite(y) || !Number.isFinite(dt) || dt <= 0) return;
    const dx = clamp(x, this.hero.radius, this.config.width - this.hero.radius) - this.hero.pos.x;
    const dy = clamp(y, this.hero.radius, this.config.height - this.hero.radius) - this.hero.pos.y;
    const distance = Math.hypot(dx, dy);
    if (distance === 0) return;
    const scale = Math.min(1, this.hero.speed * dt / distance);
    this.moveHero(dx * scale, dy * scale);
  }

  applyUpgrade(upgrade: { damage?: number; fireRate?: number; volley?: number; maxHp?: number; armor?: number; speed?: number }): void {
    if (upgrade.damage) this.hero.damage += upgrade.damage;
    if (upgrade.fireRate) this.hero.fireRate += upgrade.fireRate;
    if (upgrade.volley) this.hero.volley += upgrade.volley;
    if (upgrade.maxHp) {
      this.hero.maxHp += upgrade.maxHp;
      this.hero.hp = Math.min(this.hero.hp + upgrade.maxHp, this.hero.maxHp);
    }
    if (upgrade.armor) this.hero.armor += upgrade.armor;
    if (upgrade.speed) this.hero.speed += upgrade.speed;
  }

  equip(weapon: WeaponId, skills: Readonly<Record<string, number>>): void {
    this.state.weapon = weapon;
    this.gunslinger = skillRank(skills.gunslinger);
    this.cyber = skillRank(skills.cyber);
    this.deadeye = skillRank(skills.deadeye);
    const previousShield = this.state.maxShield;
    this.state.maxShield = [0, 15, 25, 38][this.cyber];
    this.state.shield = clamp(this.state.shield + Math.max(0, this.state.maxShield - previousShield), 0, this.state.maxShield);
    this.state.duelDuration = [DUEL_DURATION, 3.45, 3.85, 4.25][this.deadeye];
    this.state.duelCooldownMax = DUEL_COOLDOWN - Math.max(0, this.deadeye - 1) * 2;
  }

  special(): boolean {
    if (this.state.phase !== 'playing' || this.state.specialCooldown > 0) return false;
    this.state.specialCooldown = SPECIAL_COOLDOWN - Math.max(0, this.cyber - 1);
    this.specialPending = true;
    return true;
  }

  startDuel(): boolean {
    if (this.state.phase !== 'playing' || this.state.duelRemaining > 0 || this.state.duelCooldown > 0) return false;
    this.state.duelRemaining = this.state.duelDuration;
    this.state.duelCooldown = this.state.duelCooldownMax;
    this.duelExtension = this.deadeye >= 2 ? 1.2 : 0;
    this.duelKills = 0;
    this.duelHits.clear();
    this.state.markedIds = [];
    this.duelEvents.push({ type: 'duelStart', pos: { ...this.hero.pos } });
    return true;
  }

  markTarget(x: number, y: number): boolean {
    if (this.state.phase !== 'playing' || this.state.duelRemaining <= 0 ||
      !Number.isFinite(x) || !Number.isFinite(y)) return false;
    let target: Enemy | undefined;
    let nearest = Infinity;
    for (const enemy of this.enemies) {
      if (enemy.hp <= 0 || this.duelHits.has(enemy.id) || enemy.pos.y < 0 || enemy.pos.y > this.config.height) continue;
      const distance = Math.hypot(enemy.pos.x - x, enemy.pos.y - y);
      if (distance > enemy.radius + MARK_REACH || distance >= nearest) continue;
      target = enemy;
      nearest = distance;
    }
    if (!target || this.state.markedIds.includes(target.id)) return false;
    const targets = [target];
    if (this.deadeye >= 3) {
      const nearby = this.enemies.find(enemy => enemy !== target && enemy.hp > 0 && enemy.pos.y >= 0
        && enemy.pos.y <= this.config.height && !this.duelHits.has(enemy.id) && !this.state.markedIds.includes(enemy.id)
        && Math.hypot(target.pos.x - enemy.pos.x, target.pos.y - enemy.pos.y) <= 68);
      if (nearby) targets.push(nearby);
    }
    this.state.markedIds = [...this.state.markedIds, ...targets.map(enemy => enemy.id)];
    for (const enemy of targets) {
      this.duelEvents.push({ type: 'mark', pos: { ...enemy.pos }, data: { id: enemy.id } });
    }
    return true;
  }

  private resolveDuel(): void {
    const damage = Math.round(Math.max(120, 8 * this.heroDamage) * (1 + this.deadeye * 0.08));
    const killsBefore = this.state.kills;
    const queued = new Set(this.state.markedIds);
    for (const id of queued) {
      const enemy = this.enemies.find(target => target.id === id && target.hp > 0);
      if (!enemy) continue;
      this.duelHits.add(id);
      this.events.push({ type: 'critical', pos: { ...enemy.pos }, data: { id, damage } });
      this.damageEnemy(enemy, damage);
      if (enemy.hp === 0 && this.deadeye >= 1) this.ricochet(enemy, queued, damage);
    }
    this.state.markedIds = [];

    const kills = this.state.kills - killsBefore;
    if (kills > 0) {
      this.state.score += 50 * (kills - (this.duelKills === 0 ? 1 : 0));
      this.duelKills += kills;
    }
    if (kills > 0 && this.deadeye > 0) this.state.duelCooldown = Math.max(0, this.state.duelCooldown - kills * 0.75);
    if (kills > 0 && this.duelExtension > 0 && this.enemies.some(enemy => enemy.hp > 0 && !this.duelHits.has(enemy.id))) {
      const gained = Math.min(this.duelExtension, kills * 0.4);
      this.state.duelRemaining = gained;
      this.duelExtension = Math.max(0, this.duelExtension - gained);
      return;
    }
    this.events.push({ type: 'duelEnd', pos: { ...this.hero.pos }, data: { scoreBonus: Math.max(0, this.duelKills - 1) * 50 } });
  }

  private ricochet(origin: Enemy, queued: ReadonlySet<number>, damage: number): void {
    let target: Enemy | undefined;
    let nearest = 125;
    for (const enemy of this.enemies) {
      if (enemy.hp <= 0 || enemy.pos.y < 0 || queued.has(enemy.id) || this.duelHits.has(enemy.id)) continue;
      const distance = Math.hypot(enemy.pos.x - origin.pos.x, enemy.pos.y - origin.pos.y);
      if (distance >= nearest) continue;
      nearest = distance;
      target = enemy;
    }
    if (!target) return;
    this.duelHits.add(target.id);
    this.events.push({ type: 'ricochet', pos: { ...origin.pos }, data: { to: { ...target.pos } } });
    this.damageEnemy(target, Math.round(damage * 0.48));
  }

  private applySpecial(): void {
    this.specialPending = false;
    const area = { pos: { ...this.hero.pos }, radius: SPECIAL_RADIUS + this.cyber * 24 };
    this.events.push({ type: 'special', pos: area.pos, data: { radius: area.radius } });
    this.enemyBullets = this.enemyBullets.filter(b => !circleCollision(area, b));
    for (const enemy of this.enemies) {
      if (enemy.hp > 0 && enemy.pos.y >= 0 && circleCollision(area, enemy)) {
        this.damageEnemy(enemy, 3 * this.hero.damage + 22 + this.cyber * 12);
      }
    }
  }

  private spawnEnemy(): void {
    const isBoss = this.config.boss && this.state.enemiesToSpawn === 1;
    const openingPool = this.state.wave === 1 ? this.config.openingEnemyTypes : undefined;
    const pool = openingPool ?? this.config.enemyTypes ?? ['bandit', 'robot'];
    const isMarshal = this.config.marshal && this.state.enemiesToSpawn === 1;
    const type = isBoss ? 'boss' : isMarshal ? 'marshal' : this.rng.pick(pool) ?? 'bandit';
    const stats = ENEMIES[type];
    const hp = Math.ceil(this.config.enemyHp * stats.hp);
    const speed = this.config.enemySpeed * stats.speed * (isBoss ? 1 : this.rng.float(0.9, 1.1));
    const randomX = isBoss || isMarshal
      ? this.config.width / 2
      : this.rng.float(stats.radius + 12, this.config.width - stats.radius - 12);
    const lane = this.formationX(randomX, stats.radius);
    const x = isBoss || isMarshal ? randomX : this.road
      ? approachLane(lane, stats.radius, this.enemies, this.config.width) : lane;
    this.enemies.push({
      id: this.nextId++, kind: isBoss ? 'boss' : 'enemy', enemyType: type,
      pos: { x, y: -stats.radius }, vel: { x: 0, y: speed },
      radius: stats.radius, hp, maxHp: hp, speed, score: stats.score, xp: stats.xp,
      data: { isBoss, phase: 1, age: 0, originX: x, fireIn: isBoss ? 1.6 : this.rng.float(1.0, 3.0), telegraph: 0 },
    });
  }

  private formationX(randomX: number, radius: number): number {
    const index = (this.config.totalEnemies - this.state.enemiesToSpawn) % this.waveSize;
    const width = this.config.width;
    let lane: number | undefined;
    switch (this.config.formation) {
      case 'line':
        lane = [0.2, 0.4, 0.6, 0.8][index % 4];
        break;
      case 'flanks':
        lane = index % 2 === 0 ? 0.24 : 0.76;
        break;
      case 'wedge':
        lane = [0.5, 0.32, 0.68, 0.16, 0.84][index % 5];
        break;
    }
    return lane === undefined ? randomX : clamp(lane * width + (randomX / width - 0.5) * 55, radius, width - radius);
  }

  private updateSpawn(dt: number): void {
    if (this.state.enemiesToSpawn === 0 || this.config.spawnRate <= 0) return;
    this.spawnTimer += dt;
    const interval = 1 / this.config.spawnRate;
    while (this.spawnTimer + EPSILON >= interval && this.state.enemiesToSpawn > 0) {
      this.spawnTimer -= interval;
      const spawned = this.config.totalEnemies - this.state.enemiesToSpawn;
      const wave = 1 + Math.floor(spawned / this.waveSize);
      if (wave !== this.state.wave) {
        this.state.wave = wave;
        this.events.push({ type: 'wave', data: { wave, waveCount: this.state.waveCount } });
      }
      this.spawnEnemy();
      this.state.enemiesToSpawn--;
      if (this.state.enemiesToSpawn > 0 && (spawned + 1) % this.waveSize === 0) this.spawnTimer -= 1.65;
    }
  }

  /** Focus fire on one enemy, or return to automatic aim. */
  selectTarget(id: number | null): boolean {
    const enemy = id === null ? undefined : this.enemies.find(e => e.id === id && this.selectable(e));
    this.state.targetId = enemy?.id;
    return enemy !== undefined;
  }

  /**
   * Aim along a screen direction. The closest enemy in bearing is selected,
   * otherwise Vesper fires that way. Releasing with null keeps the target.
   */
  aimToward(direction: Vec2 | null): void {
    this.freeAim = null;
    if (!direction || !Number.isFinite(direction.x) || !Number.isFinite(direction.y)
      || (direction.x === 0 && direction.y === 0)) return;
    const angle = Math.atan2(direction.x, -direction.y);
    const { pos } = this.hero;
    let best: Enemy | undefined;
    let score = STICK_CONE;
    for (const enemy of this.enemies) {
      if (!this.selectable(enemy) || !this.inArc(this.toScreen(enemy.pos))) continue;
      // Ground bearings keep distant enemies apart where the road narrows.
      const offset = Math.abs(Math.atan2(enemy.pos.x - pos.x, pos.y - enemy.pos.y) - angle)
        - (enemy.id === this.state.targetId ? STICK_HOLD : 0);
      if (offset >= score) continue;
      best = enemy;
      score = offset;
    }
    this.state.targetId = best?.id;
    if (!best) this.freeAim = clamp(angle, -FREE_ARC, FREE_ARC);
  }

  private selectable(enemy: Enemy): boolean {
    return enemy.hp > 0 && enemy.pos.y >= 0 && enemy.pos.y <= this.config.height;
  }

  private toScreen(pos: Vec2): Vec2 { return this.road ? this.road.project(pos) : pos; }

  private muzzle(barrel: string): Vec2 {
    const { pos, radius } = this.hero;
    return this.road ? muzzlePoint(this.road.project(pos), radius * this.road.heroScale(pos.y), barrel)
      : { x: pos.x, y: pos.y - radius };
  }

  private inArc(point: Vec2): boolean {
    const tip = this.muzzle(this.state.weapon);
    return Math.abs(Math.atan2(point.x - tip.x, tip.y - point.y)) <= CHOSEN_ARC;
  }

  private currentAim(): Aim | undefined {
    if (this.freeAim !== null) {
      const tip = this.muzzle(this.state.weapon);
      return { arc: FREE_ARC,
        point: { x: tip.x + Math.sin(this.freeAim) * 400, y: tip.y - Math.cos(this.freeAim) * 400 } };
    }
    const chosen = this.enemies.find(e => e.id === this.state.targetId && this.selectable(e));
    if (chosen) {
      const point = this.toScreen(chosen.pos);
      if (this.inArc(point)) return { point, arc: CHOSEN_ARC };
    }
    // Keep covering the lane while the chosen enemy is out of the firing arc.
    const target = this.aimTarget();
    return target && { point: this.toScreen(target.pos), arc: AUTO_ARC };
  }

  private aimTarget(): Enemy | undefined {
    const { pos, radius } = this.hero;
    let target: Enemy | undefined;
    let closest = Infinity;
    for (const enemy of this.enemies) {
      const dy = pos.y - radius - enemy.pos.y;
      if (enemy.hp <= 0 || enemy.pos.y < 0 || dy < 45 || Math.abs(enemy.pos.x - pos.x) > 40 || dy >= closest) continue;
      closest = dy;
      target = enemy;
    }
    return target;
  }

  private fireHero(): void {
    const { pos, radius } = this.hero;
    const weapon = this.state.weapon;
    const { speed, ttl } = WEAPONS[weapon];
    const volley = this.heroVolley;
    const baseDamage = this.heroDamage;
    const critical = ++this.shots % 4 === 0 && this.gunslinger >= 3;
    const damage = critical ? Math.round(baseDamage * 1.65) : baseDamage;
    const powerShot = critical || damage >= 17;
    const y = pos.y - radius;
    const target = this.currentAim();
    const lateral = !target || target.arc === AUTO_ARC ? 135 : Math.tan(FREE_ARC) * speed;

    const discharge: Discharge = { at: this.state.time, barrels: [] };
    this.hero.data.discharge = discharge;
    for (let i = 0; i < volley; i++) {
      const pellet = i - (volley - 1) / 2;
      const x = pos.x + pellet * (weapon === 'shotgun' ? 3 : 21);
      const aim = target ? clamp((target.point.x - x) / Math.max(1, y - target.point.y) * speed, -lateral, lateral) : (pos.x - x) * speed / 310;
      const launchX = weapon === 'shotgun' ? aim + pellet * 105 : aim;
      const barrel = weapon === 'dual' && pellet < 0 ? 'left' : weapon;
      let ray: Flight | undefined;
      if (this.road) {
        const tip = this.muzzle(barrel);
        const aimAngle = target ? clamp(Math.atan2(target.point.x - tip.x, tip.y - target.point.y), -target.arc, target.arc) : 0;
        const spread = weapon === 'shotgun' ? .16 : weapon === 'revolver' ? .08 : 0;
        if (!discharge.barrels.some(b => b.name === barrel)) {
          discharge.barrels.push({ name: barrel, angle: Math.PI - aimAngle });
        }
        ray = flight(tip, Math.PI - aimAngle - pellet * spread, speed);
      }
      this.bullets.push({
        id: this.nextId++, kind: 'bullet',
        pos: ray ? this.road!.inverse(ray.origin) : { x, y }, vel: { x: launchX, y: -speed },
        radius: weapon === 'shotgun' ? 4 : powerShot ? 7 : 5, hp: 1, maxHp: 1, damage, ttl,
        data: { flight: ray, powerShot, volley, weapon, critical, pierce: weapon === 'carbine' ? 1 : 0 },
      });
    }
  }

  private fireEnemy(enemy: Enemy): void {
    enemy.data.firedAt = this.state.time;
    const phase = Number(enemy.data.phase ?? 1);
    const boss = enemy.kind === 'boss';
    const sniper = enemy.enemyType === 'sniper';
    const speed = boss ? 215 + 22 * phase : sniper ? 405 : 245;
    const heroDx = this.hero.pos.x - enemy.pos.x;
    const heroDy = this.hero.pos.y - enemy.pos.y;
    const aimed = Math.atan2(heroDx, Math.max(35, heroDy));
    let angles: number[];
    switch (enemy.enemyType) {
      case 'boss':
        if (phase === 1) angles = [-0.29, 0, 0.29];
        else if (phase === 2) angles = [-0.4, -0.2, 0, 0.2, 0.4].map(a => a + aimed * 0.45);
        else angles = [-0.55, -0.36, -0.18, 0, 0.18, 0.36, 0.55].map(a => a + aimed * 0.65);
        break;
      case 'drone':
        angles = [aimed * 0.8];
        break;
      case 'rider':
        angles = [-0.16, 0.16].map(angle => angle + aimed * 0.33);
        break;
      case 'marshal':
        angles = [-0.33, 0, 0.33].map(angle => angle + aimed * 0.24);
        break;
      case 'enforcer':
        angles = [-0.22, 0, 0.22];
        break;
      case 'robot':
        angles = [-0.14, 0.14];
        break;
      case 'sniper':
        angles = [Number(enemy.data.aimAngle)];
        break;
      default:
        angles = [0];
    }
    const discharge: Discharge = { at: this.state.time, barrels: [] };
    enemy.data.discharge = discharge;
    const counts = new Map<string, number>();
    for (const offset of angles) {
      const angle = boss && heroDy < 0 ? offset + Math.atan2(heroDx, heroDy) : offset;
      const x = enemy.pos.x + (sniper ? Math.sin(angle) * enemy.radius : 0);
      const y = enemy.pos.y + (sniper ? Math.cos(angle) : 1) * enemy.radius;
      let ray: Flight | undefined;
      if (this.road) {
        const barrel = boss && phase > 1 && offset !== angles[Math.floor(angles.length / 2)]
          ? (offset < angles[Math.floor(angles.length / 2)] ? 'port' : 'starboard') : enemy.enemyType;
        const tip = muzzlePoint(this.road.project(enemy.pos), enemy.radius * this.road.scale(enemy.pos.y), barrel);
        const lock = enemy.data.aimPoint as Vec2 | undefined;
        const direction = sniper && lock ? bearing(tip, lock) : angle;
        const previous = discharge.barrels.find(b => b.name === barrel);
        if (!previous) discharge.barrels.push({ name: barrel, angle: direction });
        else previous.angle += (direction - previous.angle) / ((counts.get(barrel) ?? 0) + 1);
        counts.set(barrel, (counts.get(barrel) ?? 0) + 1);
        ray = flight(tip, direction, speed);
      }
      this.enemyBullets.push({
        id: this.nextId++, kind: 'enemyBullet',
        pos: ray ? this.road!.inverse(ray.origin) : { x, y },
        vel: { x: Math.sin(angle) * speed, y: Math.cos(angle) * speed },
        radius: boss || sniper ? 7 : 6, hp: 1, maxHp: 1,
        damage: sniper ? Math.round(this.config.enemyDamage * 1.35) : this.config.enemyDamage,
        ttl: 4, data: { sniper, flight: ray },
      });
    }
  }

  private updateCharger(enemy: Enemy, dt: number): void {
    const dashLeft = Number(enemy.data.dashLeft ?? 0);
    if (dashLeft > 0) {
      enemy.pos.x = clamp(enemy.pos.x + Number(enemy.data.dashX) * dt, enemy.radius, this.config.width - enemy.radius);
      enemy.pos.y += Math.max(320, enemy.speed * 2.45) * dt;
      enemy.data.dashLeft = Math.max(0, dashLeft - dt);
      enemy.data.charging = dashLeft > dt;
      return;
    }

    if (enemy.data.dashDone || enemy.pos.y < this.config.height * 0.26) {
      enemy.pos.y += enemy.vel.y * dt;
      return;
    }
    const chargeIn = Number(enemy.data.telegraph || 0.65) - dt;
    enemy.data.telegraph = Math.max(0, chargeIn);
    if (chargeIn <= EPSILON) {
      enemy.data.dashX = clamp((this.hero.pos.x - enemy.pos.x) * 2.2, -185, 185);
      enemy.data.dashLeft = 0.95;
      enemy.data.dashDone = true;
      enemy.data.charging = true;
    }
  }

  private updateExplosive(enemy: Enemy, dt: number): void {
    const dx = this.hero.pos.x - enemy.pos.x;
    const dy = this.hero.pos.y - enemy.pos.y;
    if (enemy.pos.y >= 0 && (enemy.data.telegraph || (dy > 0 && Math.hypot(dx, dy) < 112))) {
      const remaining = Number(enemy.data.telegraph || 0.62) - dt;
      enemy.data.telegraph = Math.max(remaining, 0);
      if (remaining <= EPSILON) {
        enemy.hp = 0;
        this.explodeEnemy(enemy);
      }
      return;
    }
    enemy.pos.x = clamp(enemy.pos.x + clamp(dx, -62, 62) * dt, enemy.radius, this.config.width - enemy.radius);
    enemy.pos.y += enemy.vel.y * dt;
  }

  private explodeEnemy(enemy: Enemy): void {
    const radius = 72;
    const pos = { ...enemy.pos };
    this.events.push({ type: 'explosion', pos, data: { radius } });
    if (this.hero.hp > 0 && circleCollision({ pos, radius }, this.hero)) this.damageHero(this.config.enemyDamage * 1.35);
  }

  private updateEnemy(enemy: Enemy, dt: number): void {
    const age = Number(enemy.data.age ?? 0) + dt;
    enemy.data.age = age;
    const phase = Number(enemy.data.phase ?? 1);
    const boss = enemy.kind === 'boss';
    const sniper = enemy.enemyType === 'sniper';
    if (enemy.enemyType === 'charger') {
      this.updateCharger(enemy, dt);
      for (const obstacle of this.cover) {
        if (obstacle.hp <= 0 || !circleCollision(enemy, obstacle)) continue;
        if (obstacle.data.coverType === 'crate') {
          this.damageCover(obstacle, obstacle.hp);
        } else {
          this.damageCover(obstacle, 40);
          this.damageEnemy(enemy, enemy.hp);
        }
        break;
      }
      return;
    }
    if (enemy.enemyType === 'explosive') {
      this.updateExplosive(enemy, dt);
      return;
    }
    if (enemy.enemyType === 'marshal') {
      enemy.pos.y = Math.min(this.config.height * 0.37, enemy.pos.y + enemy.speed * dt);
      enemy.pos.x = clamp(enemy.pos.x + Math.cos(age * 1.55) * 68 * dt, enemy.radius, this.config.width - enemy.radius);
    } else if (boss) {
      const anchor = this.config.height * 0.23;
      enemy.pos.y = Math.min(anchor, enemy.pos.y + enemy.speed * dt);
      if (enemy.pos.y >= anchor) {
        const sway = this.config.width * (0.13 + phase * 0.04);
        enemy.pos.x = clamp(
          enemy.pos.x + Math.cos(age * (1.3 + phase * 0.16)) * sway * dt,
          enemy.radius, this.config.width - enemy.radius,
        );
      }
    } else if (enemy.enemyType === 'drone') {
      enemy.pos.y += enemy.vel.y * dt;
      const originX = Number(enemy.data.originX ?? enemy.pos.x);
      const desired = originX + Math.sin(age * 3.2) * 42;
      enemy.pos.x = clamp(enemy.pos.x + (desired - enemy.pos.x) * Math.min(1, dt * 5),
        enemy.radius, this.config.width - enemy.radius);
    } else {
      moveGround(enemy, this.enemies, this.cover, this.hero, this.config.width, dt);
      if (enemy.data.sheltered) {
        enemy.data.telegraph = 0;
        return;
      }
    }

    if (enemy.pos.y < enemy.radius || (!boss && !sniper && enemy.pos.y > this.hero.pos.y - 35)) return;
    const fireIn = Number(enemy.data.fireIn ?? 1.8) - dt;
    const chargeTime = boss || enemy.enemyType === 'marshal' ? 0.45 : sniper ? 0.9 : 0.20;
    if (sniper && fireIn <= chargeTime && !enemy.data.telegraph) {
      enemy.data.aimPoint = this.road?.project(this.hero.pos);
      enemy.data.aimAngle = Math.atan2(this.hero.pos.x - enemy.pos.x, this.hero.pos.y - enemy.pos.y);
    }
    enemy.data.fireIn = fireIn;
    enemy.data.telegraph = fireIn > 0 && fireIn <= chargeTime ? fireIn : 0;
    if (fireIn <= EPSILON) {
      this.fireEnemy(enemy);
      const stats = ENEMIES[enemy.enemyType as keyof typeof ENEMIES] ?? ENEMIES.bandit;
      enemy.data.fireIn = fireIn + (boss ? 2.35 - 0.29 * phase : stats.interval);
    }
  }

  private damageEnemy(enemy: Enemy, damage: number, projectile = false): void {
    enemy.hp = Math.max(0, enemy.hp - damage);
    const pos = { ...enemy.pos };
    if (enemy.hp > 0) {
      enemy.data.hurtAt = this.state.time;
      this.events.push({ type: 'hit', pos, data: { enemyType: enemy.enemyType, damage, radius: enemy.radius, projectile } });
      if (enemy.kind === 'boss') {
        const ratio = enemy.hp / enemy.maxHp;
        const phase = ratio <= 1 / 3 ? 3 : ratio <= 2 / 3 ? 2 : 1;
        if (phase > Number(enemy.data.phase ?? 1)) {
          enemy.data.phase = phase;
          enemy.data.fireIn = 0.75;
          enemy.data.telegraph = 0;
          this.events.push({ type: 'bossPhase', pos, data: { phase } });
        }
      }
      return;
    }

    const stats = ENEMIES[enemy.enemyType as keyof typeof ENEMIES] ?? ENEMIES.bandit;
    this.state.kills++;
    const comboBonus = this.state.combo < 2 ? 0 : Math.round(enemy.score * Math.min(this.state.combo * 0.05, 0.4));
    this.state.score += enemy.score + comboBonus;
    this.state.earnedXp += enemy.xp;
    this.state.credits += stats.credits;
    this.state.combo++;
    this.state.maxCombo = Math.max(this.state.maxCombo, this.state.combo);
    this.state.comboTimer = 2;
    this.events.push({ type: 'kill', pos, data: {
      enemyType: enemy.enemyType, id: enemy.id, radius: enemy.radius, phase: enemy.data.phase ?? 1,
    } });
    if (enemy.kind === 'boss') return;
    if (enemy.enemyType === 'explosive') this.explodeEnemy(enemy);
    const drop = this.rng.float(0, 1);
    if (drop < 0.24) this.spawnPickup(pos, 'health', 20);
    else if (drop < 0.39) this.spawnPickup(pos, 'xp', 40);
    else if (drop < 0.49) this.spawnPickup(pos, 'credits', 12);
  }

  private spawnPickup(pos: Vec2, pickupType: string, value: number): void {
    this.pickups.push({
      id: this.nextId++, kind: 'pickup', pos: { ...pos }, vel: { x: 0, y: 112 },
      radius: 12, hp: 1, maxHp: 1, pickupType, value, ttl: 6, data: {},
    });
  }

  private damageHero(rawDamage: number): void {
    const impact = Math.max(0, rawDamage - this.hero.armor);
    const absorbed = Math.min(this.state.shield, impact);
    const damage = impact - absorbed;
    this.state.shield -= absorbed;
    if (impact > 0) this.shieldRegenAt = this.state.time + 3;
    this.hero.hp = Math.max(0, this.hero.hp - damage);
    this.state.combo = 0;
    this.state.comboTimer = 0;
    this.events.push({ type: 'heroHit', pos: { ...this.hero.pos }, data: { damage } });
  }

  private updateProjectiles(dt: number, suspendHeroFire: boolean): void {
    for (const bullet of suspendHeroFire ? [] : this.bullets) {
      const start = this.advanceBullet(bullet, dt);
      if (bullet.ttl <= 0) continue;
      let best: Enemy | undefined;
      let bestTime = Infinity;
      for (const enemy of this.enemies) {
        if (enemy.hp <= 0 || enemy.pos.y < 0 || enemy.id === bullet.data.piercedId) continue;
        const time = this.contactTime(start, bullet, enemy);
        if (time < bestTime) {
          best = enemy;
          bestTime = time;
        }
      }
      if (this.hitCover(start, bullet, bestTime)) continue;
      if (best) {
        this.impact(start, bullet, best, bestTime);
        this.damageEnemy(best, bullet.damage, true);
        if (Number(bullet.data.pierce ?? 0) > 0) {
          bullet.data.pierce = 0;
          bullet.data.piercedId = best.id;
        } else {
          bullet.ttl = 0;
        }
      }
    }

    for (const bullet of this.enemyBullets) {
      const start = this.advanceBullet(bullet, dt);
      if (bullet.ttl <= 0) continue;
      const heroTime = this.hero.hp > 0 ? this.contactTime(start, bullet, this.hero) : Infinity;
      if (!this.hitCover(start, bullet, heroTime) && heroTime !== Infinity) {
        this.impact(start, bullet, this.hero, heroTime);
        this.damageHero(bullet.damage);
        bullet.ttl = 0;
      }
    }

    this.bullets = this.bullets.filter(b => this.bulletInBounds(b));
    this.enemyBullets = this.enemyBullets.filter(b => this.bulletInBounds(b));
  }

  private hitCover(start: Vec2, bullet: Bullet, before: number): boolean {
    let target: Entity | undefined;
    let nearest = before;
    for (const cover of this.cover) {
      if (cover.hp <= 0) continue;
      const time = this.contactTime(start, bullet, cover);
      if (time >= nearest) continue;
      nearest = time;
      target = cover;
    }
    if (!target) return false;
    this.impact(start, bullet, target, nearest);
    this.damageCover(target, bullet.damage);
    bullet.ttl = 0;
    return true;
  }

  private damageCover(target: Entity, damage: number): void {
    target.hp = Math.max(0, target.hp - damage);
    if (target.hp === 0) this.events.push({ type: 'coverBreak', pos: { ...target.pos }, data: { coverType: target.data.coverType } });
  }

  // Preserve the entry point even when the projectile or target is removed this tick.
  private impact(start: Vec2, bullet: Bullet, target: Entity, fraction: number): void {
    const ray = bullet.data.flight as Flight | undefined;
    if (!ray || !this.road) return;
    const point = {
      x: start.x + (ray.point.x - start.x) * fraction,
      y: start.y + (ray.point.y - start.y) * fraction,
    };
    if (target.kind !== 'cover') {
      target.data.impactAt = this.state.time;
      target.data.impactSide = Math.max(-1, Math.min(1, (this.road.project(target.pos).x - point.x) / target.radius));
    }
    this.events.push({ type: 'impact', pos: this.road.inverse(point), data: {
      point, direction: { ...ray.velocity }, damage: bullet.damage, radius: target.radius,
      coverBreak: target.kind === 'cover' && bullet.damage >= target.hp,
      coverType: target.data.coverType, enemyType: (target as Enemy).enemyType, hero: target.kind === 'hero',
    } });
  }

  private contactTime(start: Vec2, bullet: Bullet, target: Entity): number {
    const ray = bullet.data.flight as Flight | undefined;
    if (!ray || !this.road) return impactTime(start, bullet, target);
    const scale = target.kind === 'cover' ? this.road.objectScale(target.pos.y) : this.road.scale(target.pos.y);
    // The projected hat and coat are wider than Vesper’s torso.
    const hitRadius = target.radius * scale * (target.kind === 'hero' ? .65 : 1);
    return impactTime(start, {
      pos: ray.point, radius: bullet.radius * Math.max(.77, this.road.objectScale(bullet.pos.y)),
    }, { pos: this.road.project(target.pos), radius: hitRadius });
  }

  private advanceBullet(bullet: Bullet, dt: number): Vec2 {
    const ray = bullet.data.flight as Flight | undefined;
    if (ray && this.road) {
      const start = { ...ray.point };
      ray.point.x += ray.velocity.x * dt;
      ray.point.y += ray.velocity.y * dt;
      const next = this.road.inverse(ray.point);
      if (dt > 0) {
        bullet.vel.x = (next.x - bullet.pos.x) / dt;
        bullet.vel.y = (next.y - bullet.pos.y) / dt;
      }
      bullet.pos = next;
      bullet.ttl -= dt;
      return start;
    }
    const start = { ...bullet.pos };
    bullet.pos.x += bullet.vel.x * dt;
    bullet.pos.y += bullet.vel.y * dt;
    bullet.ttl -= dt;
    return start;
  }

  private bulletInBounds(bullet: Bullet): boolean {
    const ray = bullet.data.flight as Flight | undefined;
    if (ray && this.road) {
      return bullet.ttl > 0 && ray.point.x > -20 && ray.point.x < 420
        && ray.point.y > this.road.project({ x: 200, y: 0 }).y - 30 && ray.point.y < 700 + MAX_FOREGROUND + 20;
    }
    return bullet.ttl > 0 && bullet.pos.x > -20 && bullet.pos.x < this.config.width + 20
      && bullet.pos.y > -20 && bullet.pos.y < this.config.height + 20;
  }

  private updatePickups(dt: number): void {
    for (const pickup of this.pickups) {
      pickup.ttl -= dt;
      if (pickup.ttl <= 0) continue;
      const dx = this.hero.pos.x - pickup.pos.x;
      const dy = this.hero.pos.y - pickup.pos.y;
      const distance = Math.hypot(dx, dy);
      if (this.hero.hp > 0 && distance > 0 && distance < 96) {
        const travel = Math.min(distance, 230 * dt);
        pickup.pos.x += dx / distance * travel;
        pickup.pos.y += dy / distance * travel;
      } else {
        pickup.pos.x += pickup.vel.x * dt;
        pickup.pos.y += pickup.vel.y * dt;
      }
      if (this.hero.hp <= 0 || pickup.pos.y >= this.config.height + 20 || !circleCollision(pickup, this.hero)) continue;
      if (pickup.pickupType === 'health') this.hero.hp = Math.min(this.hero.maxHp, this.hero.hp + pickup.value);
      else if (pickup.pickupType === 'xp') this.state.earnedXp += pickup.value;
      else if (pickup.pickupType === 'credits') this.state.credits += pickup.value;
      pickup.ttl = 0;
      this.events.push({ type: 'pickup', pos: { ...pickup.pos }, data: { pickupType: pickup.pickupType } });
    }
    this.pickups = this.pickups.filter(p => p.ttl > 0 && p.pos.y < this.config.height + 20);
  }

  private step(realDt: number): void {
    const dueling = this.state.duelRemaining > 0;
    const dt = dueling ? realDt * DUEL_TIME_SCALE : realDt;
    this.state.duelCooldown = Math.max(0, this.state.duelCooldown - realDt);
    if (this.state.duelCooldown < EPSILON) this.state.duelCooldown = 0;
    this.state.duelRemaining = Math.max(0, this.state.duelRemaining - realDt);
    if (this.state.duelRemaining < EPSILON) this.state.duelRemaining = 0;
    this.state.time += dt;
    if (this.cyber >= 3 && this.state.time >= this.shieldRegenAt) {
      this.state.shield = Math.min(this.state.maxShield, this.state.shield + dt * 7);
    }
    this.state.specialCooldown = Math.max(0, this.state.specialCooldown - dt);
    if (this.state.specialCooldown < EPSILON) this.state.specialCooldown = 0;
    this.state.comboTimer = Math.max(0, this.state.comboTimer - dt);
    if (this.state.comboTimer <= EPSILON) this.state.combo = 0;
    if (this.specialPending) this.applySpecial();
    for (const enemy of this.enemies) {
      if (enemy.hp > 0) this.updateEnemy(enemy, dt);
    }
    if (this.road) separateGroup(this.enemies, this.cover, this.road, this.config.width, dt);
    this.updateProjectiles(dt, dueling);
    if (dueling && this.state.duelRemaining === 0 && this.hero.hp > 0) this.resolveDuel();
    for (const enemy of this.enemies) {
      if (enemy.hp <= 0 || enemy.pos.y < 0 || this.hero.hp <= 0 || !circleCollision(enemy, this.hero)) continue;
      if (enemy.enemyType === 'explosive') {
        enemy.hp = 0;
        this.explodeEnemy(enemy);
        continue;
      }
      if (enemy.kind === 'boss' || enemy.enemyType === 'marshal') {
        if (Number(enemy.data.contactReady ?? 0) > this.state.time) continue;
        enemy.data.contactReady = this.state.time + 0.7;
      } else {
        enemy.hp = 0;
      }
      this.damageHero(this.config.enemyDamage);
    }
    this.enemies = this.enemies.filter(e => e.hp > 0 && (e.kind === 'boss' || e.pos.y < this.config.height + e.radius));
    if (this.state.markedIds.length) {
      this.state.markedIds = this.state.markedIds.filter(id => this.enemies.some(e => e.id === id));
    }
    if (this.state.targetId !== undefined && !this.enemies.some(e => e.id === this.state.targetId)) this.state.targetId = undefined;
    this.updatePickups(dt);

    if (this.hero.hp <= 0) {
      this.state.phase = 'gameOver';
      this.events.push({ type: 'gameOver' });
    } else if (this.state.enemiesToSpawn === 0 && this.enemies.length === 0) {
      this.state.phase = 'levelComplete';
      this.events.push({ type: 'levelComplete' });
    } else {
      this.updateSpawn(dt);
      if (!dueling && this.heroFireRate > 0) {
        const interval = 1 / this.heroFireRate;
        this.fireTimer += dt;
        while (this.fireTimer + EPSILON >= interval) {
          this.fireTimer -= interval;
          this.fireHero();
        }
      }
    }
    if (this.state.phase !== 'playing') {
      this.state.duelRemaining = 0;
      this.state.markedIds = [];
    }
  }

  /** Les grands pas sont subdivisés pour conserver les collisions et la cadence des tirs. */
  update(dt: number): void {
    if (this.state.phase !== 'playing' || !Number.isFinite(dt) || dt < 0) return;
    this.events = this.duelEvents;
    this.duelEvents = [];
    let remaining = dt;
    do {
      const slice = Math.abs(remaining - STEP) < EPSILON ? STEP : remaining;
      const step = Math.min(slice, STEP, this.state.duelRemaining || Infinity);
      this.step(step);
      remaining -= step;
    } while (remaining > EPSILON && this.state.phase === 'playing');

    this.hero.data.aimPoint = this.road && this.currentAim()?.point;
    this.state.events = this.events;
    this.cover = this.cover.filter(cover => cover.hp > 0);
    this.state.entities = [this.hero, ...this.cover, ...this.enemies, ...this.bullets, ...this.enemyBullets, ...this.pickups];
  }
}

function skillRank(value: number | undefined): number {
  return Number.isFinite(value) ? clamp(Math.floor(value ?? 0), 0, 3) : 0;
}

/** Premier contact sur le trajet du projectile, en fraction du pas courant. */
function impactTime(start: Vec2, bullet: { pos: Vec2; radius: number }, target: { pos: Vec2; radius: number }): number {
  const x = start.x - target.pos.x;
  const y = start.y - target.pos.y;
  const radius = bullet.radius + target.radius;
  const outside = x * x + y * y - radius * radius;
  if (outside <= 0) return 0;
  const dx = bullet.pos.x - start.x;
  const dy = bullet.pos.y - start.y;
  const squaredTravel = dx * dx + dy * dy;
  const projection = x * dx + y * dy;
  if (squaredTravel === 0 || projection >= 0) return Infinity;
  const discriminant = projection * projection - squaredTravel * outside;
  if (discriminant < 0) return Infinity;
  const time = (-projection - Math.sqrt(discriminant)) / squaredTravel;
  return time <= 1 ? time : Infinity;
}
