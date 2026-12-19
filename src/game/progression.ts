/**
 * Progression du héros — XP, niveaux, upgrades.
 */
import type { WeaponId } from '../core/types';
export type { WeaponId } from '../core/types';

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
  weapon: WeaponId;
  weapons: WeaponId[];
  skills: Record<SkillId, number>;
}

export type SkillId = 'gunslinger' | 'cyber' | 'deadeye';
export interface WeaponDefinition { id: WeaponId; name: string; description: string; cost: number; }
export interface SkillDefinition { id: SkillId; name: string; description: string; maxLevel: 3; costs: [number, number, number]; rankDescriptions: [string, string, string]; }
export const WEAPONS: WeaponDefinition[] = [
  { id: 'revolver', name: 'Revolver', description: 'Arme équilibrée de Vesper.', cost: 0 },
  { id: 'dual', name: 'Pistolets jumeaux', description: 'Deux armes à cadence rapide.', cost: 90 },
  { id: 'shotgun', name: 'Fusil à pompe', description: 'Gerbe rapprochée, dégâts lourds.', cost: 160 },
  { id: 'carbine', name: 'Carabine', description: 'Tirs précis à longue portée.', cost: 220 },
];
export const SKILLS: SkillDefinition[] = [
  { id: 'gunslinger', name: 'As du tir', description: 'Dégâts, cadence, puis tir puissant régulier.', maxLevel: 3, costs: [50, 80, 120], rankDescriptions: ['+3 dégâts de base.', '+0,7 tir/s.', 'Chaque quatrième tir inflige ×1,65 dégâts.'] },
  { id: 'cyber', name: 'Réflexes cyber', description: 'Bouclier et impulsion améliorés.', maxLevel: 3, costs: [50, 80, 120], rankDescriptions: ['Bouclier de 15 PV, impulsion renforcée et élargie.', 'Bouclier de 25 PV, recharge de l’impulsion −1 s.', 'Bouclier de 38 PV, recharge −2 s, régénération de 7 PV/s après 3 s sans dégâts.'] },
  { id: 'deadeye', name: 'Œil mort', description: 'Duel plus long, ricochets et cibles multiples.', maxLevel: 3, costs: [50, 80, 120], rankDescriptions: ['Duel 3,45 s, recharge 15 s, critique ×1,08; ricochet et recharge du duel sur élimination.', 'Duel 3,85 s, recharge 13 s, critique ×1,16; une élimination peut prolonger le duel.', 'Duel 4,25 s, recharge 11 s, critique ×1,24; marque une cible voisine supplémentaire.'] },
];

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
    description: '+1 tir par volley avec le revolver (sans effet sur les autres armes)',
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
    weapon: 'revolver', weapons: ['revolver'], skills: { gunslinger: 0, cyber: 0, deadeye: 0 },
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

export function buyWeapon(progress: HeroProgress, id: string): HeroProgress {
  const weapon = WEAPONS.find((w) => w.id === id);
  if (!weapon) throw new Error(`Unknown weapon: ${id}`);
  if (progress.weapons.includes(weapon.id)) throw new Error(`Weapon already owned: ${id}`);
  if (progress.credits < weapon.cost) throw new Error(`Not enough credits: ${id}`);
  return { ...progress, credits: progress.credits - weapon.cost, weapons: [...progress.weapons, weapon.id] };
}
export function getAvailableWeapons(progress: HeroProgress): WeaponDefinition[] {
  return WEAPONS.filter(w => !progress.weapons.includes(w.id) && progress.credits >= w.cost);
}
export function getSkillCost(progress: HeroProgress, id: string): number | null {
  const skill = SKILLS.find(s => s.id === id);
  if (!skill) return null;
  const rank = progress.skills[id as SkillId] ?? 0;
  return rank >= skill.maxLevel ? null : skill.costs[rank];
}
export function getAvailableSkills(progress: HeroProgress): SkillDefinition[] {
  return SKILLS.filter(s => getSkillCost(progress, s.id) !== null && progress.credits >= (getSkillCost(progress, s.id) ?? Infinity));
}
export function trainSkill(progress: HeroProgress, id: string): HeroProgress {
  const skill = SKILLS.find(s => s.id === id);
  if (!skill) throw new Error(`Unknown skill: ${id}`);
  const rank = progress.skills[skill.id];
  if (rank >= skill.maxLevel) throw new Error(`Skill maxed: ${id}`);
  const cost = skill.costs[rank];
  if (progress.credits < cost) throw new Error(`Not enough credits: ${id}`);
  return { ...progress, credits: progress.credits - cost, skills: { ...progress.skills, [skill.id]: rank + 1 } };
}
