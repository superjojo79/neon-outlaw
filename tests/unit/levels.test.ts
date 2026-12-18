import { describe, it, expect } from 'vitest';
import { LEVELS, getLevel, getLevelCount, type LevelConfig } from '../../src/game/levels';

/**
 * Comportement réel de src/game/levels.ts (vérifié avant écriture) :
 * - 6 niveaux, 400×700, actes 1..3 (2 niveaux par acte).
 * - spawnRate / enemySpeed / enemyHp / enemyDamage strictement croissants.
 * - totalEnemies croît de 20 à 60, puis chute à 30 sur le niveau boss final.
 * - Seul le dernier niveau a boss === true ; les 6 titres sont uniques
 *   (niveau 5 « Le Dernier Relais », boss « Le Baron Neon »).
 * - getLevel lève une Error hors bornes (pas de clamp, pas d'undefined).
 */

const CONFIG_KEYS: Array<keyof LevelConfig> = [
  'title',
  'act',
  'description',
  'width',
  'height',
  'spawnRate',
  'totalEnemies',
  'enemySpeed',
  'enemyHp',
  'enemyDamage',
  'boss',
];

describe('getLevelCount', () => {
  it('retourne 6 niveaux', () => {
    expect(getLevelCount()).toBe(6);
  });

  it('est cohérent avec la longueur de LEVELS', () => {
    expect(getLevelCount()).toBe(LEVELS.length);
  });
});

describe('LEVELS — structure', () => {
  it('expose exactement getLevelCount() entrées', () => {
    expect(LEVELS).toHaveLength(getLevelCount());
  });

  it('chaque config possède toutes les propriétés attendues', () => {
    for (const level of LEVELS) {
      for (const key of CONFIG_KEYS) {
        expect(level, `propriété manquante: ${key}`).toHaveProperty(key);
      }
    }
  });

  it.each(LEVELS.map((level, index) => [index, level] as const))(
    'niveau %i : config valide',
    (_index, level) => {
      expect(typeof level.title).toBe('string');
      expect(level.title.trim().length).toBeGreaterThan(0);

      expect(Number.isInteger(level.act)).toBe(true);
      expect(level.act).toBeGreaterThanOrEqual(1);
      expect(level.act).toBeLessThanOrEqual(3);

      expect(typeof level.description).toBe('string');
      expect(level.description.trim().length).toBeGreaterThan(0);

      expect(level.width).toBe(400);
      expect(level.height).toBe(700);
      expect(level.width).toBeGreaterThan(0);
      expect(level.height).toBeGreaterThan(0);

      expect(level.spawnRate).toBeGreaterThan(0);
      expect(level.totalEnemies).toBeGreaterThan(0);
      expect(Number.isInteger(level.totalEnemies)).toBe(true);
      expect(level.enemySpeed).toBeGreaterThan(0);
      expect(level.enemyHp).toBeGreaterThan(0);
      expect(level.enemyDamage).toBeGreaterThan(0);

      expect(typeof level.boss).toBe('boolean');
    },
  );

  it('toutes les valeurs numériques sont finies', () => {
    const numericKeys = CONFIG_KEYS.filter((key) => key !== 'title' && key !== 'description' && key !== 'boss');
    for (const level of LEVELS) {
      for (const key of numericKeys) {
        expect(Number.isFinite(level[key] as number), `${level.title}.${key}`).toBe(true);
      }
    }
  });
});

describe('LEVELS — difficulté croissante', () => {
  const strictlyIncreasing: Array<keyof LevelConfig> = [
    'spawnRate',
    'enemySpeed',
    'enemyHp',
    'enemyDamage',
  ];

  it.each(strictlyIncreasing)('%s est strictement croissant', (key) => {
    for (let i = 1; i < LEVELS.length; i++) {
      const previous = LEVELS[i - 1][key] as number;
      const current = LEVELS[i][key] as number;
      expect(current, `${key} niveau ${i} vs ${i - 1}`).toBeGreaterThan(previous);
    }
  });

  it('totalEnemies est croissant hors niveau boss', () => {
    const nonBoss = LEVELS.filter((level) => !level.boss);
    for (let i = 1; i < nonBoss.length; i++) {
      expect(nonBoss[i].totalEnemies).toBeGreaterThan(nonBoss[i - 1].totalEnemies);
    }
  });

  it('le niveau boss réduit totalEnemies mais compense par les autres métriques', () => {
    const boss = LEVELS[LEVELS.length - 1];
    const previous = LEVELS[LEVELS.length - 2];

    expect(boss.boss).toBe(true);
    expect(boss.totalEnemies).toBeLessThan(previous.totalEnemies);

    expect(boss.spawnRate).toBeGreaterThan(previous.spawnRate);
    expect(boss.enemySpeed).toBeGreaterThan(previous.enemySpeed);
    expect(boss.enemyHp).toBeGreaterThan(previous.enemyHp);
    expect(boss.enemyDamage).toBeGreaterThan(previous.enemyDamage);
  });

  it('les valeurs de départ et de fin encadrent la progression', () => {
    expect(LEVELS[0].spawnRate).toBe(1.5);
    expect(LEVELS[0].enemyHp).toBe(30);
    expect(LEVELS[LEVELS.length - 1].spawnRate).toBe(4);
    expect(LEVELS[LEVELS.length - 1].enemyHp).toBe(80);
  });
});

describe('LEVELS — boss', () => {
  it('seul le dernier niveau a boss === true', () => {
    expect(LEVELS.filter((level) => level.boss)).toHaveLength(1);
    expect(LEVELS[LEVELS.length - 1].boss).toBe(true);

    for (let i = 0; i < LEVELS.length - 1; i++) {
      expect(LEVELS[i].boss, `niveau ${i}`).toBe(false);
    }
  });
});

describe('LEVELS — titres et actes', () => {
  it('les actes sont non décroissants et répartis sur 1..3', () => {
    for (let i = 1; i < LEVELS.length; i++) {
      expect(LEVELS[i].act).toBeGreaterThanOrEqual(LEVELS[i - 1].act);
    }
    expect(LEVELS[0].act).toBe(1);
    expect(LEVELS[LEVELS.length - 1].act).toBe(3);
    expect(new Set(LEVELS.map((level) => level.act))).toEqual(new Set([1, 2, 3]));
  });

  it('chaque acte contient deux niveaux', () => {
    const counts = new Map<number, number>();
    for (const level of LEVELS) {
      counts.set(level.act, (counts.get(level.act) ?? 0) + 1);
    }
    expect(counts.get(1)).toBe(2);
    expect(counts.get(2)).toBe(2);
    expect(counts.get(3)).toBe(2);
  });

  it('les 6 titres sont uniques', () => {
    const titles = LEVELS.map((level) => level.title);
    expect(new Set(titles).size).toBe(LEVELS.length);
  });

  it('le niveau boss a un titre distinct du niveau précédent', () => {
    const boss = LEVELS[LEVELS.length - 1];
    const previous = LEVELS[LEVELS.length - 2];
    expect(boss.title).toBe('Le Baron Neon');
    expect(previous.title).toBe('Le Dernier Relais');
    expect(boss.title).not.toBe(previous.title);
  });

  it('les descriptions sont toutes distinctes', () => {
    const descriptions = LEVELS.map((level) => level.description);
    expect(new Set(descriptions).size).toBe(descriptions.length);
  });
});

describe('getLevel', () => {
  it.each(LEVELS.map((level, index) => [index, level] as const))(
    'retourne la config du niveau %i',
    (index, level) => {
      expect(getLevel(index)).toBe(level);
    },
  );

  it('lève une erreur pour un index négatif', () => {
    expect(() => getLevel(-1)).toThrow(/out of range/i);
    expect(() => getLevel(-1)).toThrow(/-1/);
  });

  it('lève une erreur pour un index égal au nombre de niveaux', () => {
    expect(() => getLevel(getLevelCount())).toThrow(/out of range/i);
  });

  it('lève une erreur bien au-delà des bornes', () => {
    expect(() => getLevel(999)).toThrow(Error);
  });

  it('ne clampe pas : les bornes lèvent au lieu de retourner un niveau', () => {
    expect(() => getLevel(-1)).toThrow();
    expect(() => getLevel(getLevelCount())).toThrow();
    // Aucune valeur retournée pour un index invalide.
    let result: LevelConfig | undefined;
    try {
      result = getLevel(getLevelCount());
    } catch {
      result = undefined;
    }
    expect(result).toBeUndefined();
  });
});
