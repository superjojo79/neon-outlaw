/**
 * Progression du héros — XP, niveaux, upgrades.
 */

export interface HeroProgress {
  /** Niveau du héros */
  level: number;
  /** XP actuel */
  xp: number;
  /** XP requis pour le niveau suivant */
  xpToNext: number;
  /** Spendable campaign credits, independent from leveling XP. */
  credits: number;
  /** Upgrades débloqués */
  upgrades: string[];
  /** Score total */
  totalScore: number;
  /** Kills total */
  totalKills: number;
  /** Combo max */
  maxCombo: number;
}

export interface Upgrade {
  id: string;
  name: string;
  description: string;
  /** Effet sur le héros */
  effect: {
    damage?: number;
    fireRate?: number;
    volley?: number;
    maxHp?: number;
    armor?: number;
    speed?: number;
  };
  /** Coût en crédits */
  cost: number;
}

export const UPGRADES: Upgrade[] = [
  {
    id: 'damage_1',
    name: 'Pistolet Neon',
    description: '+5 dégâts',
    effect: { damage: 5 },
    cost: 100,
  },
  {
    id: 'fireRate_1',
    name: 'Cadence Neon',
    description: '+1 tir/s',
    effect: { fireRate: 1 },
    cost: 150,
  },
  {
    id: 'volley_1',
    name: 'Double Neon',
    description: '+1 tir par volley',
    effect: { volley: 1 },
    cost: 300,
  },
  {
    id: 'maxHp_1',
    name: 'Cœur bionique',
    description: '+25 HP max',
    effect: { maxHp: 25 },
    cost: 100,
  },
  {
    id: 'armor_1',
    name: 'Armure Neon',
    description: '+3 armure',
    effect: { armor: 3 },
    cost: 150,
  },
  {
    id: 'speed_1',
    name: 'Bottes Neon',
    description: '+50 vitesse',
    effect: { speed: 50 },
    cost: 100,
  },
];

export function createHeroProgress(): HeroProgress {
  return {
    level: 1,
    xp: 0,
    xpToNext: 100,
    credits: 0,
    upgrades: [],
    totalScore: 0,
    totalKills: 0,
    maxCombo: 0,
  };
}

export function addXp(progress: HeroProgress, xp: number): HeroProgress {
  let newXp = progress.xp + xp;
  let newLevel = progress.level;
  let newXpToNext = progress.xpToNext;
  while (newXp >= newXpToNext) {
    newXp -= newXpToNext;
    newLevel++;
    newXpToNext = Math.floor(newXpToNext * 1.5);
  }
  return {
    ...progress,
    level: newLevel,
    xp: newXp,
    xpToNext: newXpToNext,
  };
}

export function applyUpgrade(progress: HeroProgress, upgradeId: string): HeroProgress {
  const upgrade = UPGRADES.find((u) => u.id === upgradeId);
  if (!upgrade) {
    throw new Error(`Unknown upgrade: ${upgradeId}`);
  }
  if (progress.upgrades.includes(upgradeId)) {
    throw new Error(`Upgrade already owned: ${upgradeId}`);
  }
  if ((progress.credits ?? 0) < upgrade.cost) {
    throw new Error(`Not enough credits: ${upgradeId}`);
  }
  return {
    ...progress,
    credits: (progress.credits ?? 0) - upgrade.cost,
    upgrades: [...progress.upgrades, upgradeId],
  };
}

export function getUpgradeEffect(upgradeId: string): Upgrade['effect'] {
  const upgrade = UPGRADES.find((u) => u.id === upgradeId);
  if (!upgrade) {
    throw new Error(`Unknown upgrade: ${upgradeId}`);
  }
  return upgrade.effect;
}

export function getAvailableUpgrades(progress: HeroProgress): Upgrade[] {
  return UPGRADES.filter(
    (u) => !progress.upgrades.includes(u.id) && (progress.credits ?? 0) >= u.cost,
  );
}
