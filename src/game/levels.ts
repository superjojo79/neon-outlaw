/**
 * Configuration des niveaux — difficulté croissante.
 */

import type { WorldConfig } from '../core/types';

export interface LevelConfig extends WorldConfig {
  /** Titre du niveau */
  title: string;
  /** Acte de la story */
  act: number;
  /** Description */
  description: string;
}

export const LEVELS: LevelConfig[] = [
  {
    roadIndex: 0,
    title: 'Le Dernier Saloon',
    act: 1,
    description: 'Red Mesa est assiégée. Le Syndicat Dust s\'en empare.',
    width: 400,
    height: 700,
    spawnRate: 1.5,
    totalEnemies: 20,
    waveSize: 5,
    openingEnemyTypes: ['bandit', 'bandit', 'bandit', 'robot'],
    enemyTypes: ['bandit', 'bandit', 'robot', 'charger'],
    enemySpeed: 80,
    enemyHp: 30,
    enemyDamage: 10,
    boss: false,
  },
  {
    roadIndex: 1,
    title: 'La Ligne des néons',
    act: 1,
    description: 'Le Syndicat progresse vers la ville.',
    width: 400,
    height: 700,
    spawnRate: 2,
    totalEnemies: 30,
    waveSize: 8,
    formation: 'line',
    cover: [{ x: 118, y: 440, coverType: 'crate' }, { x: 298, y: 520, coverType: 'crate' }],
    enemyTypes: ['bandit', 'bandit', 'robot', 'drone', 'sniper', 'charger', 'rider'],
    enemySpeed: 100,
    enemyHp: 40,
    enemyDamage: 12,
    boss: false,
  },
  {
    roadIndex: 2,
    title: 'Le Canyon de verre',
    act: 2,
    description: 'Les robots du Syndicat chassent.',
    width: 400,
    height: 700,
    spawnRate: 2.5,
    totalEnemies: 40,
    waveSize: 10,
    formation: 'flanks',
    cover: [{ x: 91, y: 460, coverType: 'barrier' }, { x: 309, y: 460, coverType: 'barrier' }],
    enemyTypes: ['bandit', 'robot', 'drone', 'explosive', 'sniper', 'charger', 'rider'],
    enemySpeed: 120,
    enemyHp: 50,
    enemyDamage: 15,
    boss: false,
  },
  {
    roadIndex: 3,
    title: 'La Citadelle',
    act: 2,
    description: 'Le Syndicat s\'installe dans la citadelle.',
    width: 400,
    height: 700,
    spawnRate: 3,
    totalEnemies: 50,
    waveSize: 10,
    formation: 'wedge',
    marshal: true,
    cover: [{ x: 158, y: 405, coverType: 'barrier' }, { x: 284, y: 525, coverType: 'crate' }],
    enemyTypes: ['bandit', 'robot', 'explosive', 'enforcer', 'sniper', 'charger', 'rider'],
    enemySpeed: 140,
    enemyHp: 60,
    enemyDamage: 18,
    boss: false,
  },
  {
    roadIndex: 4,
    title: 'Le Dernier Relais',
    act: 3,
    description: 'Le Baron Neon se dresse.',
    width: 400,
    height: 700,
    spawnRate: 3.5,
    totalEnemies: 60,
    waveSize: 12,
    formation: 'flanks',
    cover: [{ x: 100, y: 490, coverType: 'crate' }, { x: 300, y: 490, coverType: 'crate' }],
    enemyTypes: ['bandit', 'robot', 'explosive', 'enforcer', 'sniper', 'charger', 'rider'],
    enemySpeed: 160,
    enemyHp: 70,
    enemyDamage: 20,
    boss: false,
  },
  {
    roadIndex: 5,
    title: 'Le Baron Neon',
    act: 3,
    description: 'Le boss final. Le Baron Neon.',
    width: 400,
    height: 700,
    spawnRate: 4,
    totalEnemies: 30,
    waveSize: 10,
    enemyTypes: ['bandit', 'robot', 'explosive', 'enforcer', 'sniper', 'charger', 'rider'],
    enemySpeed: 180,
    enemyHp: 80,
    enemyDamage: 25,
    boss: true,
  },
];

export function getLevel(index: number): LevelConfig {
  if (index < 0 || index >= LEVELS.length) {
    throw new Error(`Level index out of range: ${index}`);
  }
  return LEVELS[index];
}

export function getLevelCount(): number {
  return LEVELS.length;
}
