import { describe, it, expect } from 'vitest';
import {
  UPGRADES,
  createHeroProgress,
  addXp,
  applyUpgrade,
  getUpgradeEffect,
  getAvailableUpgrades,
  type HeroProgress,
} from '../../src/game/progression';

function makeProgress(overrides: Partial<HeroProgress> = {}): HeroProgress {
  return {
    ...createHeroProgress(),
    ...overrides,
  };
}

describe('createHeroProgress', () => {
  it('retourne une progression initiale complète', () => {
    expect(createHeroProgress()).toEqual({
      level: 1,
      xp: 0,
      xpToNext: 100,
      credits: 0,
      upgrades: [],
      totalScore: 0,
      totalKills: 0,
      maxCombo: 0,
      weapon: 'revolver',
      weapons: ['revolver'],
      skills: { gunslinger: 0, cyber: 0, deadeye: 0 },
    });
  });

  it('retourne un nouvel objet et un nouveau tableau d\'upgrades à chaque appel', () => {
    const a = createHeroProgress();
    const b = createHeroProgress();
    expect(a).not.toBe(b);
    expect(a.upgrades).not.toBe(b.upgrades);
  });
});

describe('addXp', () => {
  it('ajoute l\'XP sans level up tant que xp + gain < xpToNext', () => {
    const p = makeProgress();
    const next = addXp(p, 40);
    expect(next.level).toBe(1);
    expect(next.xp).toBe(40);
    expect(next.xpToNext).toBe(100);
  });

  it('passe au niveau suivant quand xp + gain >= xpToNext', () => {
    const p = makeProgress({ xp: 70 });
    const next = addXp(p, 50);
    expect(next.level).toBe(2);
    expect(next.xp).toBe(20);
    expect(next.xpToNext).toBe(150);
  });

  it('passe au niveau suivant pile au seuil avec xp restant à 0', () => {
    const p = makeProgress();
    const next = addXp(p, 100);
    expect(next.level).toBe(2);
    expect(next.xp).toBe(0);
    expect(next.xpToNext).toBe(150);
  });

  it('applique floor(xpToNext * 1.5) pour le seuil suivant', () => {
    // 100 -> 150 -> 225 -> 337 (floor(225 * 1.5) = 337)
    const p = makeProgress({ level: 4, xp: 0, xpToNext: 225 });
    const next = addXp(p, 225);
    expect(next.level).toBe(5);
    expect(next.xp).toBe(0);
    expect(next.xpToNext).toBe(337);
  });

  it('gère plusieurs level ups en un seul gain (boucle while)', () => {
    const p = makeProgress();
    const next = addXp(p, 500);
    // 500 - 100 = 400 (niveau 2, seuil 150)
    // 400 - 150 = 250 (niveau 3, seuil 225)
    // 250 - 225 = 25  (niveau 4, seuil 337)
    expect(next.level).toBe(4);
    expect(next.xp).toBe(25);
    expect(next.xpToNext).toBe(337);
  });

  it('avec un gain de 0 ne change ni le niveau ni l\'XP', () => {
    const p = makeProgress({ level: 2, xp: 30, xpToNext: 150 });
    const next = addXp(p, 0);
    expect(next.level).toBe(2);
    expect(next.xp).toBe(30);
    expect(next.xpToNext).toBe(150);
    expect(next).not.toBe(p);
  });

  it('avec un gain négatif réduit l\'XP sans déclencher de level down', () => {
    const p = makeProgress({ level: 2, xp: 30, xpToNext: 150 });
    const next = addXp(p, -10);
    expect(next.level).toBe(2);
    expect(next.xp).toBe(20);
    expect(next.xpToNext).toBe(150);
  });

  it('ne mute pas la progression d\'origine', () => {
    const p = makeProgress({ xp: 90 });
    const snapshot = structuredClone(p);
    const next = addXp(p, 200);
    expect(p).toEqual(snapshot);
    expect(next).not.toBe(p);
  });

  it('préserve totalScore, totalKills, maxCombo et upgrades', () => {
    const p = makeProgress({
      xp: 10,
      upgrades: ['damage_1'],
      totalScore: 1234,
      totalKills: 42,
      maxCombo: 7,
    });
    const next = addXp(p, 150);
    expect(next.totalScore).toBe(1234);
    expect(next.totalKills).toBe(42);
    expect(next.maxCombo).toBe(7);
    expect(next.upgrades).toEqual(['damage_1']);
    // addXp fait une copie superficielle : le tableau d'upgrades est partagé
    expect(next.upgrades).toBe(p.upgrades);
  });
});

describe('applyUpgrade', () => {
  it('déduit le coût en crédits indépendamment de l\'XP', () => {
    const p = makeProgress({ xp: 250, credits: 100 });
    const next = applyUpgrade(p, 'damage_1');
    expect(next.xp).toBe(250);
    expect(next.credits).toBe(0);
    expect(next.upgrades).toEqual(['damage_1']);
    expect(next.level).toBe(1);
    expect(next.xpToNext).toBe(100);
  });

  it('permet d\'acheter plusieurs upgrades successivement', () => {
    let p = makeProgress({ xp: 400, credits: 250 });
    p = applyUpgrade(p, 'damage_1');
    p = applyUpgrade(p, 'fireRate_1');
    expect(p.xp).toBe(400);
    expect(p.credits).toBe(0);
    expect(p.upgrades).toEqual(['damage_1', 'fireRate_1']);
  });

  it('lève une erreur pour un id inconnu', () => {
    const p = makeProgress({ xp: 1000 });
    expect(() => applyUpgrade(p, 'inconnu')).toThrow(
      new Error('Unknown upgrade: inconnu'),
    );
  });

  it('lève une erreur si l\'upgrade est déjà possédée', () => {
    const p = makeProgress({ xp: 500, upgrades: ['damage_1'] });
    expect(() => applyUpgrade(p, 'damage_1')).toThrow(
      new Error('Upgrade already owned: damage_1'),
    );
  });

  it('lève une erreur si l\'XP est insuffisant', () => {
    const p = makeProgress({ xp: 99 });
    expect(() => applyUpgrade(p, 'damage_1')).toThrow(
      new Error('Not enough credits: damage_1'),
    );
  });

  it('accepte exactement le coût en XP (xp restant à 0)', () => {
    const p = makeProgress({ xp: 0, credits: 100 });
    const next = applyUpgrade(p, 'damage_1');
    expect(next.xp).toBe(0);
    expect(next.upgrades).toEqual(['damage_1']);
  });

  it('ne mute ni la progression ni le tableau d\'upgrades d\'origine', () => {
    const p = makeProgress({ xp: 0, credits: 300 });
    const snapshot = structuredClone(p);
    const next = applyUpgrade(p, 'volley_1');
    expect(p).toEqual(snapshot);
    expect(p.credits).toBe(300);
    expect(p.upgrades).toEqual([]);
    expect(next).not.toBe(p);
    expect(next.upgrades).not.toBe(p.upgrades);
  });

  it('préserve les autres propriétés de progression', () => {
    const p = makeProgress({
      xp: 200,
      credits: 100,
      totalScore: 999,
      totalKills: 12,
      maxCombo: 5,
    });
    const next = applyUpgrade(p, 'speed_1');
    expect(next.totalScore).toBe(999);
    expect(next.totalKills).toBe(12);
    expect(next.maxCombo).toBe(5);
  });
});

describe('getUpgradeEffect', () => {
  it.each([
    ['damage_1', { damage: 5 }],
    ['fireRate_1', { fireRate: 1 }],
    ['volley_1', { volley: 1 }],
    ['maxHp_1', { maxHp: 25 }],
    ['armor_1', { armor: 3 }],
    ['speed_1', { speed: 50 }],
  ])('retourne l\'effet correct pour %s', (id, effect) => {
    expect(getUpgradeEffect(id)).toEqual(effect);
  });

  it('lève une erreur pour un id inconnu', () => {
    expect(() => getUpgradeEffect('inconnu')).toThrow(
      new Error('Unknown upgrade: inconnu'),
    );
  });
});

describe('getAvailableUpgrades', () => {
  it('retourne une liste vide avec 0 XP', () => {
    expect(getAvailableUpgrades(createHeroProgress())).toEqual([]);
  });

  it('retourne les upgrades non possédées et abordables avec 100 XP', () => {
    const available = getAvailableUpgrades(makeProgress({ credits: 100 }));
    expect(available.map((u) => u.id)).toEqual([
      'damage_1',
      'maxHp_1',
      'speed_1',
    ]);
  });

  it('retourne toutes les upgrades avec 300 XP et aucun achat', () => {
    const available = getAvailableUpgrades(makeProgress({ credits: 300 }));
    expect(available.map((u) => u.id)).toEqual(UPGRADES.map((u) => u.id));
  });

  it('exclut les upgrades déjà possédées même si l\'XP suffit', () => {
    const p = makeProgress({ credits: 150, upgrades: ['damage_1', 'speed_1'] });
    const available = getAvailableUpgrades(p);
    expect(available.map((u) => u.id)).toEqual([
      'fireRate_1',
      'maxHp_1',
      'armor_1',
    ]);
  });

  it('retourne une liste vide quand tout est possédé', () => {
    const p = makeProgress({
      credits: 1000,
      upgrades: UPGRADES.map((u) => u.id),
    });
    expect(getAvailableUpgrades(p)).toEqual([]);
  });

  it('retourne une liste vide quand l\'XP est insuffisant pour tout', () => {
    const p = makeProgress({ credits: 99 });
    expect(getAvailableUpgrades(p)).toEqual([]);
  });

  it('filtre précisément selon le coût (150 XP)', () => {
    const available = getAvailableUpgrades(makeProgress({ credits: 150 }));
    expect(available.map((u) => u.id)).toEqual([
      'damage_1',
      'fireRate_1',
      'maxHp_1',
      'armor_1',
      'speed_1',
    ]);
    expect(available.every((u) => u.cost <= 150)).toBe(true);
  });

  it('ne mute pas la progression', () => {
    const p = makeProgress({ credits: 200 });
    const snapshot = structuredClone(p);
    getAvailableUpgrades(p);
    expect(p).toEqual(snapshot);
  });
});

describe('UPGRADES', () => {
  it('contient exactement 6 upgrades', () => {
    expect(UPGRADES).toHaveLength(6);
  });

  it('a des ids uniques', () => {
    const ids = UPGRADES.map((u) => u.id);
    expect(new Set(ids).size).toBe(UPGRADES.length);
  });

  it('a des coûts strictement positifs', () => {
    for (const u of UPGRADES) {
      expect(u.cost).toBeGreaterThan(0);
    }
  });

  it('a des effets non vides avec des valeurs définies', () => {
    for (const u of UPGRADES) {
      const entries = Object.entries(u.effect);
      expect(entries.length).toBeGreaterThan(0);
      for (const [, value] of entries) {
        expect(value).toBeDefined();
      }
    }
  });

  it('a un nom et une description non vides pour chaque upgrade', () => {
    for (const u of UPGRADES) {
      expect(u.name.length).toBeGreaterThan(0);
      expect(u.description.length).toBeGreaterThan(0);
    }
  });

  it('contient les 6 ids attendus', () => {
    expect(UPGRADES.map((u) => u.id)).toEqual([
      'damage_1',
      'fireRate_1',
      'volley_1',
      'maxHp_1',
      'armor_1',
      'speed_1',
    ]);
  });
});
