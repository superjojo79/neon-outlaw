import type { Bullet, Enemy, Hero, Pickup, GameState, WorldConfig, Vec2, GameEvent } from './types';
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

const ENEMIES = {
  bandit:   { radius: 16, hp: 1.00, speed: 1.00, score: 100, xp: 50,  credits: 10, interval: 2.8 },
  robot:    { radius: 19, hp: 1.35, speed: 0.75, score: 150, xp: 65,  credits: 14, interval: 3.2 },
  drone:    { radius: 13, hp: 0.65, speed: 1.35, score: 130, xp: 55,  credits: 12, interval: 2.2 },
  enforcer: { radius: 24, hp: 1.70, speed: 0.60, score: 220, xp: 85,  credits: 18, interval: 2.6 },
  sniper:   { radius: 15, hp: 0.92, speed: 0.68, score: 180, xp: 75,  credits: 16, interval: 3.8 },
  charger:  { radius: 19, hp: 1.15, speed: 0.88, score: 190, xp: 72,  credits: 16, interval: 0.0 },
  boss:     { radius: 40, hp: 8.00, speed: 0.50, score: 1000, xp: 500, credits: 150, interval: 2.0 },
} as const;

export class World {
  private nextId = 1;
  state: GameState;
  private rng: Rng;
  private config: WorldConfig;
  private spawnTimer = 0;
  private hero: Hero;
  private bullets: Bullet[] = [];
  private enemies: Enemy[] = [];
  private pickups: Pickup[] = [];
  private enemyBullets: Bullet[] = [];
  private fireTimer = 0;
  private specialPending = false;
  private events: GameEvent[] = [];
  private duelEvents: GameEvent[] = [];

  constructor(config: WorldConfig, seed = 1) {
    this.config = config;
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
      duelRemaining: 0, duelCooldown: 0, markedIds: [],
      phase: 'playing', events: [],
    };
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
  get heroDamage(): number { return this.hero.damage; }
  get heroFireRate(): number { return this.hero.fireRate; }
  get heroVolley(): number { return this.hero.volley; }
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

  special(): boolean {
    if (this.state.phase !== 'playing' || this.state.specialCooldown > 0) return false;
    this.state.specialCooldown = SPECIAL_COOLDOWN;
    this.specialPending = true;
    return true;
  }

  startDuel(): boolean {
    if (this.state.phase !== 'playing' || this.state.duelRemaining > 0 || this.state.duelCooldown > 0) return false;
    this.state.duelRemaining = DUEL_DURATION;
    this.state.duelCooldown = DUEL_COOLDOWN;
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
      if (enemy.hp <= 0 || enemy.pos.y < 0 || enemy.pos.y > this.config.height) continue;
      const distance = Math.hypot(enemy.pos.x - x, enemy.pos.y - y);
      if (distance > enemy.radius + MARK_REACH || distance >= nearest) continue;
      target = enemy;
      nearest = distance;
    }
    if (!target || this.state.markedIds.includes(target.id)) return false;
    this.state.markedIds = [...this.state.markedIds, target.id];
    this.duelEvents.push({ type: 'mark', pos: { ...target.pos }, data: { id: target.id } });
    return true;
  }

  private resolveDuel(): void {
    const damage = Math.max(120, 8 * this.hero.damage);
    for (const id of this.state.markedIds) {
      const enemy = this.enemies.find(target => target.id === id && target.hp > 0);
      if (!enemy) continue;
      this.events.push({ type: 'critical', pos: { ...enemy.pos }, data: { id, damage } });
      this.damageEnemy(enemy, damage);
    }
    this.state.markedIds = [];
    this.events.push({ type: 'duelEnd', pos: { ...this.hero.pos } });
  }

  private applySpecial(): void {
    this.specialPending = false;
    const area = { pos: { ...this.hero.pos }, radius: SPECIAL_RADIUS };
    this.events.push({ type: 'special', pos: area.pos, data: { radius: area.radius } });
    this.enemyBullets = this.enemyBullets.filter(b => !circleCollision(area, b));
    for (const enemy of this.enemies) {
      if (enemy.hp > 0 && circleCollision(area, enemy)) {
        this.damageEnemy(enemy, 3 * this.hero.damage + 22);
      }
    }
  }

  private spawnEnemy(): void {
    const isBoss = this.config.boss && this.state.enemiesToSpawn === 1;
    const openingPool = this.state.wave === 1 ? this.config.openingEnemyTypes : undefined;
    const pool = openingPool ?? this.config.enemyTypes ?? ['bandit', 'robot'];
    const type = isBoss ? 'boss' : this.rng.pick(pool) ?? 'bandit';
    const stats = ENEMIES[type];
    const hp = Math.ceil(this.config.enemyHp * stats.hp);
    const speed = this.config.enemySpeed * stats.speed * (isBoss ? 1 : this.rng.float(0.9, 1.1));
    const x = isBoss
      ? this.config.width / 2
      : this.rng.float(stats.radius + 12, this.config.width - stats.radius - 12);
    this.enemies.push({
      id: this.nextId++, kind: isBoss ? 'boss' : 'enemy', enemyType: type,
      pos: { x, y: -stats.radius }, vel: { x: 0, y: speed },
      radius: stats.radius, hp, maxHp: hp, speed, score: stats.score, xp: stats.xp,
      data: { isBoss, phase: 1, age: 0, originX: x, fireIn: isBoss ? 1.6 : this.rng.float(1.0, 3.0), telegraph: 0 },
    });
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

  private fireHero(): void {
    const { volley, damage, pos, radius } = this.hero;
    const powerShot = damage >= 17;
    const y = pos.y - radius;
    let target: Enemy | undefined;
    let closest = Infinity;
    for (const enemy of this.enemies) {
      const dy = y - enemy.pos.y;
      const dx = enemy.pos.x - pos.x;
      if (enemy.hp <= 0 || dy < 45 || Math.abs(dx) > 40 || dy >= closest) continue;
      closest = dy;
      target = enemy;
    }

    for (let i = 0; i < volley; i++) {
      const offset = (i - (volley - 1) / 2) * 21;
      const x = pos.x + offset;
      const launchX = target
        ? clamp((target.pos.x - x) / closest * 700, -135, 135)
        : (pos.x - x) * 700 / 310;
      this.bullets.push({
        id: this.nextId++, kind: 'bullet',
        pos: { x, y }, vel: { x: launchX, y: -700 },
        radius: powerShot ? 7 : 5, hp: 1, maxHp: 1, damage, ttl: 1.5,
        data: { powerShot, volley },
      });
    }
  }

  private fireEnemy(enemy: Enemy): void {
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
    for (const offset of angles) {
      const angle = boss && heroDy < 0 ? offset + Math.atan2(heroDx, heroDy) : offset;
      this.enemyBullets.push({
        id: this.nextId++, kind: 'enemyBullet',
        pos: sniper
          ? { x: enemy.pos.x + Math.sin(angle) * enemy.radius, y: enemy.pos.y + Math.cos(angle) * enemy.radius }
          : { x: enemy.pos.x, y: enemy.pos.y + enemy.radius },
        vel: { x: Math.sin(angle) * speed, y: Math.cos(angle) * speed },
        radius: boss || sniper ? 7 : 6, hp: 1, maxHp: 1,
        damage: sniper ? Math.round(this.config.enemyDamage * 1.35) : this.config.enemyDamage,
        ttl: 4, data: { sniper },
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

  private updateEnemy(enemy: Enemy, dt: number): void {
    const age = Number(enemy.data.age ?? 0) + dt;
    enemy.data.age = age;
    const phase = Number(enemy.data.phase ?? 1);
    const boss = enemy.kind === 'boss';
    const sniper = enemy.enemyType === 'sniper';
    if (enemy.enemyType === 'charger') {
      this.updateCharger(enemy, dt);
      return;
    }
    if (boss) {
      const anchor = this.config.height * 0.23;
      enemy.pos.y = Math.min(anchor, enemy.pos.y + enemy.speed * dt);
      if (enemy.pos.y >= anchor) {
        const sway = this.config.width * (0.13 + phase * 0.04);
        enemy.pos.x = clamp(
          enemy.pos.x + Math.cos(age * (1.3 + phase * 0.16)) * sway * dt,
          enemy.radius, this.config.width - enemy.radius,
        );
      }
    } else {
      if (!sniper || !enemy.data.telegraph) enemy.pos.y += enemy.vel.y * dt;
      if (enemy.enemyType === 'drone') {
        const originX = Number(enemy.data.originX ?? enemy.pos.x);
        enemy.pos.x = clamp(originX + Math.sin(age * 3.2) * 42, enemy.radius, this.config.width - enemy.radius);
      } else if (enemy.enemyType === 'enforcer') {
        enemy.pos.x = clamp(enemy.pos.x + Math.sign(this.hero.pos.x - enemy.pos.x) * 14 * dt,
          enemy.radius, this.config.width - enemy.radius);
      }
    }

    if (enemy.pos.y < enemy.radius || (!boss && !sniper && enemy.pos.y > this.hero.pos.y - 35)) return;
    const fireIn = Number(enemy.data.fireIn ?? 1.8) - dt;
    const chargeTime = boss ? 0.45 : sniper ? 0.9 : 0.20;
    if (sniper && fireIn <= chargeTime && !enemy.data.telegraph) {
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

  private damageEnemy(enemy: Enemy, damage: number): void {
    enemy.hp = Math.max(0, enemy.hp - damage);
    const pos = { ...enemy.pos };
    if (enemy.hp > 0) {
      this.events.push({ type: 'hit', pos, data: { enemyType: enemy.enemyType } });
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
    this.state.score += enemy.score;
    this.state.earnedXp += enemy.xp;
    this.state.credits += stats.credits;
    this.state.combo++;
    this.state.maxCombo = Math.max(this.state.maxCombo, this.state.combo);
    this.state.comboTimer = 2;
    this.events.push({ type: 'kill', pos, data: { enemyType: enemy.enemyType } });
    if (enemy.kind === 'boss') return;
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
    const damage = Math.max(0, rawDamage - this.hero.armor);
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
        if (enemy.hp <= 0) continue;
        const time = impactTime(start, bullet, enemy);
        if (time < bestTime) {
          best = enemy;
          bestTime = time;
        }
      }
      if (best) {
        this.damageEnemy(best, bullet.damage);
        bullet.ttl = 0;
      }
    }

    for (const bullet of this.enemyBullets) {
      const start = this.advanceBullet(bullet, dt);
      if (bullet.ttl > 0 && this.hero.hp > 0 && impactTime(start, bullet, this.hero) !== Infinity) {
        this.damageHero(bullet.damage);
        bullet.ttl = 0;
      }
    }

    this.bullets = this.bullets.filter(b => this.bulletInBounds(b));
    this.enemyBullets = this.enemyBullets.filter(b => this.bulletInBounds(b));
  }

  private advanceBullet(bullet: Bullet, dt: number): Vec2 {
    const start = { ...bullet.pos };
    bullet.pos.x += bullet.vel.x * dt;
    bullet.pos.y += bullet.vel.y * dt;
    bullet.ttl -= dt;
    return start;
  }

  private bulletInBounds(bullet: Bullet): boolean {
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
    this.state.specialCooldown = Math.max(0, this.state.specialCooldown - dt);
    if (this.state.specialCooldown < EPSILON) this.state.specialCooldown = 0;
    this.state.comboTimer = Math.max(0, this.state.comboTimer - dt);
    if (this.state.comboTimer <= EPSILON) this.state.combo = 0;
    if (this.specialPending) this.applySpecial();
    for (const enemy of this.enemies) {
      if (enemy.hp > 0) this.updateEnemy(enemy, dt);
    }
    this.updateProjectiles(dt, dueling);
    if (dueling && this.state.duelRemaining === 0 && this.hero.hp > 0) this.resolveDuel();
    for (const enemy of this.enemies) {
      if (enemy.hp <= 0 || this.hero.hp <= 0 || !circleCollision(enemy, this.hero)) continue;
      if (enemy.kind === 'boss') {
        if (Number(enemy.data.contactReady ?? 0) > this.state.time) continue;
        enemy.data.contactReady = this.state.time + 0.7;
      } else {
        enemy.hp = 0;
      }
      this.damageHero(this.config.enemyDamage);
    }
    this.enemies = this.enemies.filter(e => e.hp > 0 && (e.kind === 'boss' || e.pos.y < this.config.height + e.radius));
    this.updatePickups(dt);

    if (this.hero.hp <= 0) {
      this.state.phase = 'gameOver';
      this.events.push({ type: 'gameOver' });
    } else if (this.state.enemiesToSpawn === 0 && this.enemies.length === 0) {
      this.state.phase = 'levelComplete';
      this.events.push({ type: 'levelComplete' });
    } else {
      this.updateSpawn(dt);
      if (!dueling && this.hero.fireRate > 0) {
        const interval = 1 / this.hero.fireRate;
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
      const step = Math.min(remaining, STEP, this.state.duelRemaining || Infinity);
      this.step(step);
      remaining -= step;
    } while (remaining > EPSILON && this.state.phase === 'playing');

    this.state.events = this.events;
    this.state.entities = [this.hero, ...this.enemies, ...this.bullets, ...this.enemyBullets, ...this.pickups];
  }
}

/** Premier contact sur le trajet du projectile, en fraction du pas courant. */
function impactTime(start: Vec2, bullet: Bullet, target: { pos: Vec2; radius: number }): number {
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
