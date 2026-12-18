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
    title: 'Le Dernier Saloon',
    act: 1,
    description: 'Red Mesa est assiégée. Le Syndicat Dust s\'en empare.',
    width: 400,
    height: 700,
    spawnRate: 1.5,
    totalEnemies: 20,
    enemySpeed: 80,
    enemyHp: 30,
    enemyDamage: 10,
    boss: false,
  },
  {
    title: 'La Ligne des Neons',
    act: 1,
    description: 'Le Syndicat progresse vers la ville.',
    width: 400,
    height: 700,
    spawnRate: 2,
    totalEnemies: 30,
    enemySpeed: 100,
    enemyHp: 40,
    enemyDamage: 12,
    boss: false,
  },
  {
    title: 'Le Neon Canyon',
    act: 2,
    description: 'Les robots du Syndicat chassent.',
    width: 400,
    height: 700,
    spawnRate: 2.5,
    totalEnemies: 40,
    enemySpeed: 120,
    enemyHp: 50,
    enemyDamage: 15,
    boss: false,
  },
  {
    title: 'La Citadelle',
    act: 2,
    description: 'Le Syndicat s\'installe dans la citadelle.',
    width: 400,
    height: 700,
    spawnRate: 3,
    totalEnemies: 50,
    enemySpeed: 140,
    enemyHp: 60,
    enemyDamage: 18,
    boss: false,
  },
  {
    title: 'Le Neon Baron',
    act: 3,
    description: 'Le Baron Neon se dresse.',
    width: 400,
    height: 700,
    spawnRate: 3.5,
    totalEnemies: 60,
    enemySpeed: 160,
    enemyHp: 70,
    enemyDamage: 20,
    boss: false,
  },
  {
    title: 'Le Baron Neon',
    act: 3,
    description: 'Le boss final. Le Baron Neon.',
    width: 400,
    height: 700,
    spawnRate: 4,
    totalEnemies: 30,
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
