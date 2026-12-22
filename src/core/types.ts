/**
 * Types fondamentaux du moteur de jeu.
 * Aucune dépendance DOM — logique pure, testable.
 */

export interface Vec2 {
  x: number;
  y: number;
}

export type WeaponId = 'revolver' | 'dual' | 'shotgun' | 'carbine';

export type EntityKind =
  | 'hero'
  | 'enemy'
  | 'bullet'
  | 'enemyBullet'
  | 'pickup'
  | 'boss'
  | 'cover';

export interface Entity {
  id: number;
  kind: EntityKind;
  pos: Vec2;
  vel: Vec2;
  radius: number;
  hp: number;
  maxHp: number;
  /** Données spécifiques au type (ex: type d'ennemi, arme) */
  data: Record<string, unknown>;
}

export interface Bullet extends Entity {
  kind: 'bullet' | 'enemyBullet';
  damage: number;
  /** Durée de vie en secondes */
  ttl: number;
}

export interface Enemy extends Entity {
  kind: 'enemy' | 'boss';
  /** Archétype de combat */
  enemyType: string;
  /** Vitesse de déplacement (px/s) */
  speed: number;
  /** Points de score */
  score: number;
  /** XP gagné */
  xp: number;
}

export interface Hero extends Entity {
  kind: 'hero';
  /** Dégâts par tir */
  damage: number;
  /** Cadence de tir (tirs/s) */
  fireRate: number;
  /** Nombre de tirs par volley */
  volley: number;
  /** Vitesse de déplacement (px/s) */
  speed: number;
  /** Armure (réduction de dégâts) */
  armor: number;
  /** Capacité de vie max */
  maxHp: number;
}

export interface Pickup extends Entity {
  kind: 'pickup';
  /** Type de pickup : 'health' | 'xp' | 'credits' */
  pickupType: string;
  /** Valeur du pickup */
  value: number;
  /** Durée de vie en secondes */
  ttl: number;
}

export interface GameState {
  /** Temps écoulé en secondes */
  time: number;
  /** Entités */
  entities: Entity[];
  /** Score total */
  score: number;
  /** Combo actuel */
  combo: number;
  /** Combo max */
  maxCombo: number;
  /** Combo timer (secondes avant reset) */
  comboTimer: number;
  /** Niveau actuel */
  level: number;
  /** Ennemis restants à spawner */
  enemiesToSpawn: number;
  /** Ennemis tués */
  kills: number;
  /** Récompenses obtenues au cours du niveau */
  earnedXp: number;
  credits: number;
  /** Délai restant avant la prochaine impulsion */
  specialCooldown: number;
  wave: number;
  waveCount: number;
  duelRemaining: number;
  duelDuration: number;
  duelCooldownMax: number;
  shield: number;
  maxShield: number;
  weapon: WeaponId;
  duelCooldown: number;
  markedIds: number[];
  /** Ennemi choisi par le joueur, absent en visée automatique */
  targetId?: number;
  /** État de la partie */
  phase: 'playing' | 'levelComplete' | 'gameOver' | 'victory';
  /** Dernier événement (pour les effets visuels) */
  events: GameEvent[];
}

export interface GameEvent {
  type: 'kill' | 'hit' | 'levelComplete' | 'gameOver' | 'victory' | 'levelStart' | 'pickup' | 'heroHit' | 'special' | 'bossPhase' | 'wave' | 'duelStart' | 'mark' | 'critical' | 'duelEnd' | 'ricochet' | 'explosion' | 'coverBreak' | 'impact';
  /** Position de l'événement */
  pos?: Vec2;
  /** Données additionnelles */
  data?: Record<string, unknown>;
}

export interface WorldConfig {
  roadIndex?: number;
  /** Largeur du monde en px */
  width: number;
  /** Hauteur du monde en px */
  height: number;
  /** Spawn rate (ennemis/s) */
  spawnRate: number;
  /** Nombre d'ennemis à spawner */
  totalEnemies: number;
  /** Vitesse des ennemis (px/s) */
  enemySpeed: number;
  /** HP des ennemis */
  enemyHp: number;
  /** Dégâts des ennemis */
  enemyDamage: number;
  /** Boss final */
  boss: boolean;
  /** Nombre d'ennemis par vague et types disponibles */
  waveSize?: number;
  enemyTypes?: ReadonlyArray<'bandit' | 'robot' | 'drone' | 'enforcer' | 'sniper' | 'charger' | 'explosive' | 'rider'>;
  openingEnemyTypes?: WorldConfig['enemyTypes'];
  formation?: 'line' | 'flanks' | 'wedge';
  marshal?: boolean;
  cover?: ReadonlyArray<{ x: number; y: number; coverType: 'crate' | 'barrier' }>;
}
