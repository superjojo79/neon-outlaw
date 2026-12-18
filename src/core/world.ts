/**
 * Monde de jeu — logique pure, déterministe, testable.
 * Aucune dépendance DOM.
 */

import type {
  Entity,
  Bullet,
  Enemy,
  Hero,
  Pickup,
  GameState,
  WorldConfig,
  Vec2,
  GameEvent,
} from './types';
import { Rng } from './rng';
import { circleCollision, clamp } from './collision';

let nextId = 1;

export function resetIds(): void {
  nextId = 1;
}

export class World {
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
  private events: GameEvent[] = [];

  constructor(config: WorldConfig, seed: number = 1) {
    this.config = config;
    this.rng = new Rng(seed);
    this.hero = this.createHero(config);
    this.state = {
      time: 0,
      entities: [],
      score: 0,
      combo: 0,
      maxCombo: 0,
      comboTimer: 0,
      level: 1,
      enemiesToSpawn: config.totalEnemies,
      kills: 0,
      phase: 'playing',
      events: [],
    };
  }

  private createHero(config: WorldConfig): Hero {
    return {
      id: nextId++,
      kind: 'hero',
      pos: { x: config.width / 2, y: config.height - 80 },
      vel: { x: 0, y: 0 },
      radius: 18,
      hp: 100,
      maxHp: 100,
      damage: 12,
      fireRate: 4, // tirs/s
      volley: 1,
      speed: 260,
      armor: 0,
      data: {},
    };
  }

  get heroEntity(): Hero {
    return this.hero;
  }

  get enemiesList(): Enemy[] {
    return this.enemies;
  }

  get bulletsList(): Bullet[] {
    return this.bullets;
  }

  get enemyBulletsList(): Bullet[] {
    return this.enemyBullets;
  }

  get pickupsList(): Pickup[] {
    return this.pickups;
  }

  /** Déplace le héros (x, y) — clampé dans le monde */
  moveHero(dx: number, dy: number): void {
    if (this.state.phase !== 'playing') return;
    this.hero.pos.x = clamp(this.hero.pos.x + dx, this.hero.radius, this.config.width - this.hero.radius);
    this.hero.pos.y = clamp(this.hero.pos.y + dy, this.hero.radius, this.config.height - this.hero.radius);
  }

  /** Déplace le héros vers une position (x, y) */
  moveHeroTo(x: number, y: number): void {
    if (this.state.phase !== 'playing') return;
    this.hero.pos.x = clamp(x, this.hero.radius, this.config.width - this.hero.radius);
    this.hero.pos.y = clamp(y, this.hero.radius, this.config.height - this.hero.radius);
  }

  /** Applique un upgrade au héros */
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

  /** Spawn un ennemi */
  private spawnEnemy(): void {
    const isBoss = this.config.boss && this.state.enemiesToSpawn === 1;
    const enemyType = isBoss ? 'boss' : this.rng.pick(['bandit', 'robot']);
    const hp = isBoss ? this.config.enemyHp * 8 : this.config.enemyHp;
    const speed = isBoss ? this.config.enemySpeed * 0.5 : this.config.enemySpeed * this.rng.float(0.8, 1.2);
    const radius = isBoss ? 40 : 16;
    const x = this.rng.float(radius, this.config.width - radius);
    const enemy: Enemy = {
      id: nextId++,
      kind: isBoss ? 'boss' : 'enemy',
      pos: { x, y: -radius },
      vel: { x: 0, y: speed },
      radius,
      hp,
      maxHp: hp,
      enemyType,
      speed,
      score: isBoss ? 1000 : 100,
      xp: isBoss ? 500 : 50,
      data: { isBoss },
    };
    this.enemies.push(enemy);
  }

  /** Spawn un bullet du héros */
  private fireHero(): void {
    const volley = this.hero.volley;
    const spread = volley > 1 ? 0.15 : 0;
    for (let i = 0; i < volley; i++) {
      const offset = (i - (volley - 1) / 2) * spread * this.config.width;
      const bullet: Bullet = {
        id: nextId++,
        kind: 'bullet',
        pos: { x: this.hero.pos.x + offset, y: this.hero.pos.y - this.hero.radius },
        vel: { x: offset * 0.5, y: -700 },
        radius: 5,
        hp: 1,
        maxHp: 1,
        damage: this.hero.damage,
        ttl: 1.5,
        data: {},
      };
      this.bullets.push(bullet);
    }
  }

  /** Spawn un bullet ennemi */
  private fireEnemy(enemy: Enemy): void {
    const bullet: Bullet = {
      id: nextId++,
      kind: 'enemyBullet',
      pos: { x: enemy.pos.x, y: enemy.pos.y + enemy.radius },
      vel: { x: 0, y: 300 },
      radius: 6,
      hp: 1,
      maxHp: 1,
      damage: this.config.enemyDamage,
      ttl: 3,
      data: {},
    };
    this.enemyBullets.push(bullet);
  }

  /** Spawn un pickup */
  private spawnPickup(pos: Vec2, pickupType: string, value: number): void {
    const pickup: Pickup = {
      id: nextId++,
      kind: 'pickup',
      pos: { ...pos },
      vel: { x: 0, y: 80 },
      radius: 12,
      hp: 1,
      maxHp: 1,
      pickupType,
      value,
      /** Durée de vie en secondes */
      ttl: 5,
      data: {},
    };
    this.pickups.push(pickup);
  }

  /** Update de la simulation */
  update(dt: number): void {
    if (this.state.phase !== 'playing') return;
    this.state.time += dt;
    this.events = [];

    // Spawn
    if (this.state.enemiesToSpawn > 0) {
      this.spawnTimer += dt;
      const interval = 1 / this.config.spawnRate;
      if (this.spawnTimer >= interval) {
        this.spawnTimer = 0;
        this.spawnEnemy();
        this.state.enemiesToSpawn--;
      }
    }

    // Tir du héros
    this.fireTimer += dt;
    const fireInterval = 1 / this.hero.fireRate;
    if (this.fireTimer >= fireInterval) {
      this.fireTimer = 0;
      this.fireHero();
    }

    // Mise à jour des bullets du héros
    for (const b of this.bullets) {
      b.pos.x += b.vel.x * dt;
      b.pos.y += b.vel.y * dt;
      b.ttl -= dt;
    }
    this.bullets = this.bullets.filter(
      (b) => b.ttl > 0 && b.pos.y > -20 && b.pos.y < this.config.height + 20 && b.pos.x > -20 && b.pos.x < this.config.width + 20,
    );

    // Mise à jour des ennemis
    for (const e of this.enemies) {
      e.pos.y += e.vel.y * dt;
      // Boss: mouvement horizontal
      if (e.enemyType === 'boss') {
        e.pos.x += Math.sin(this.state.time * 2) * 60 * dt;
        e.pos.x = clamp(e.pos.x, e.radius, this.config.width - e.radius);
      }
      // Tir ennemi
      if (e.enemyType !== 'boss' && this.rng.chance(0.02)) {
        this.fireEnemy(e);
      }
      if (e.enemyType === 'boss' && this.rng.chance(0.05)) {
        this.fireEnemy(e);
      }
    }
    // Ennemis sortis du monde
    this.enemies = this.enemies.filter((e) => e.pos.y < this.config.height + e.radius);

    // Mise à jour des bullets ennemis
    for (const b of this.enemyBullets) {
      b.pos.x += b.vel.x * dt;
      b.pos.y += b.vel.y * dt;
      b.ttl -= dt;
    }
    this.enemyBullets = this.enemyBullets.filter(
      (b) => b.ttl > 0 && b.pos.y < this.config.height + 20 && b.pos.y > -20,
    );

    // Mise à jour des pickups
    for (const p of this.pickups) {
      p.pos.y += p.vel.y * dt;
    }
    this.pickups = this.pickups.filter((p) => p.pos.y < this.config.height + 20);

    // Collisions bullets -> ennemis
    for (const b of this.bullets) {
      for (const e of this.enemies) {
        if (circleCollision(b, e)) {
          e.hp -= b.damage;
          b.ttl = 0;
          if (e.hp <= 0) {
            this.state.kills++;
            this.state.score += e.score;
            this.state.combo++;
            this.state.maxCombo = Math.max(this.state.maxCombo, this.state.combo);
            this.state.comboTimer = 2;
            this.events.push({ type: 'kill', pos: { ...e.pos }, data: { enemyType: e.enemyType } });
            // Spawn pickup
            if (this.rng.chance(0.15)) {
              this.spawnPickup(e.pos, 'health', 20);
            } else if (this.rng.chance(0.1)) {
              this.spawnPickup(e.pos, 'xp', 50);
            }
          }
          break;
        }
      }
    }
    this.bullets = this.bullets.filter((b) => b.ttl > 0);
    this.enemies = this.enemies.filter((e) => e.hp > 0);

    // Collisions bullets ennemis -> héros
    for (const b of this.enemyBullets) {
      if (circleCollision(b, this.hero)) {
        const damage = Math.max(0, b.damage - this.hero.armor);
        this.hero.hp -= damage;
        b.ttl = 0;
        this.state.combo = 0;
        this.events.push({ type: 'heroHit', pos: { ...this.hero.pos }, data: { damage } });
      }
    }
    this.enemyBullets = this.enemyBullets.filter((b) => b.ttl > 0);

    // Collisions ennemis -> héros
    for (const e of this.enemies) {
      if (circleCollision(e, this.hero)) {
        const damage = Math.max(0, this.config.enemyDamage - this.hero.armor);
        this.hero.hp -= damage;
        e.hp = 0;
        this.state.combo = 0;
        this.events.push({ type: 'heroHit', pos: { ...this.hero.pos }, data: { damage } });
      }
    }
    this.enemies = this.enemies.filter((e) => e.hp > 0);

    // Collisions pickups -> héros
    for (const p of this.pickups) {
      if (circleCollision(p, this.hero)) {
        if (p.pickupType === 'health') {
          this.hero.hp = Math.min(this.hero.maxHp, this.hero.hp + p.value);
        } else if (p.pickupType === 'xp') {
          this.state.score += p.value;
        }
        p.ttl = 0;
        this.events.push({ type: 'pickup', pos: { ...p.pos }, data: { pickupType: p.pickupType } });
      }
    }
    this.pickups = this.pickups.filter((p) => p.ttl > 0);

    // Combo timer
    if (this.state.comboTimer > 0) {
      this.state.comboTimer -= dt;
      if (this.state.comboTimer <= 0) {
        this.state.combo = 0;
      }
    }

    // Phase
    if (this.hero.hp <= 0) {
      this.state.phase = 'gameOver';
      this.events.push({ type: 'gameOver' });
    } else if (this.state.enemiesToSpawn === 0 && this.enemies.length === 0) {
      this.state.phase = 'levelComplete';
      this.events.push({ type: 'levelComplete' });
    }

    // Mise à jour des events
    this.state.events = [...this.events];
    this.state.entities = [
      this.hero,
      ...this.enemies,
      ...this.bullets,
      ...this.enemyBullets,
      ...this.pickups,
    ];
  }

  /** Getter pour le héros */
  get heroHp(): number {
    return this.hero.hp;
  }

  get heroMaxHp(): number {
    return this.hero.maxHp;
  }

  get heroDamage(): number {
    return this.hero.damage;
  }

  get heroFireRate(): number {
    return this.hero.fireRate;
  }

  get heroVolley(): number {
    return this.hero.volley;
  }

  get heroArmor(): number {
    return this.hero.armor;
  }

  get heroSpeed(): number {
    return this.hero.speed;
  }
}
