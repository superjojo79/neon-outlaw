import { roads } from '../../src/render/road';
import { describe, it, expect } from 'vitest';
import { DUEL_COOLDOWN, DUEL_DURATION, SPECIAL_COOLDOWN, World } from '../../src/core/world';
import type { WorldConfig, Enemy, Bullet, Pickup } from '../../src/core/types';

/** Config de base : monde 400×700, 3 ennemis, spawn 1/s. */
function makeConfig(overrides: Partial<WorldConfig> = {}): WorldConfig {
  return {
    width: 400,
    height: 700,
    spawnRate: 1,
    totalEnemies: 3,
    enemySpeed: 50,
    enemyHp: 10,
    enemyDamage: 10,
    boss: false,
    ...overrides,
  };
}

/**
 * Config « silencieuse » : intervalle de spawn d'environ 10 000 s et ennemis restants > 0.
 * Aucun ennemi n'est donc créé par update() et la phase ne peut pas passer en levelComplete.
 */
function idleConfig(overrides: Partial<WorldConfig> = {}): WorldConfig {
  return makeConfig({ spawnRate: 0.0001, totalEnemies: 5, ...overrides });
}

function makeEnemy(overrides: Partial<Enemy> = {}): Enemy {
  return {
    id: 1000,
    kind: 'enemy',
    pos: { x: 100, y: 100 },
    vel: { x: 0, y: 0 },
    radius: 16,
    hp: 10,
    maxHp: 10,
    enemyType: 'bandit',
    speed: 0,
    score: 100,
    xp: 50,
    data: {},
    ...overrides,
  };
}

function makeHeroBullet(overrides: Partial<Bullet> = {}): Bullet {
  return {
    id: 2000,
    kind: 'bullet',
    pos: { x: 0, y: 0 },
    vel: { x: 0, y: 0 },
    radius: 5,
    hp: 1,
    maxHp: 1,
    damage: 12,
    ttl: 1.5,
    data: {},
    ...overrides,
  };
}

function makeEnemyBullet(overrides: Partial<Bullet> = {}): Bullet {
  return {
    id: 3000,
    kind: 'enemyBullet',
    pos: { x: 0, y: 0 },
    vel: { x: 0, y: 0 },
    radius: 6,
    hp: 1,
    maxHp: 1,
    damage: 10,
    ttl: 3,
    data: {},
    ...overrides,
  };
}

function makePickup(overrides: Partial<Pickup> = {}): Pickup {
  return {
    id: 4000,
    kind: 'pickup',
    pos: { x: 0, y: 0 },
    vel: { x: 0, y: 0 },
    radius: 12,
    hp: 1,
    maxHp: 1,
    pickupType: 'health',
    value: 20,
    ttl: 5,
    data: {},
    ...overrides,
  };
}



describe('World — état initial', () => {
  it('initialise un état de partie vierge en phase playing', () => {
    const world = new World(makeConfig(), 1);

    expect(world.state.time).toBe(0);
    expect(world.state.score).toBe(0);
    expect(world.state.combo).toBe(0);
    expect(world.state.maxCombo).toBe(0);
    expect(world.state.comboTimer).toBe(0);
    expect(world.state.kills).toBe(0);
    expect(world.state.level).toBe(1);
    expect(world.state.phase).toBe('playing');
    expect(world.state.enemiesToSpawn).toBe(3);
    expect(world.state.entities).toEqual([]);
    expect(world.state.events).toEqual([]);
  });

  it('enemiesToSpawn reflète totalEnemies de la config', () => {
    expect(new World(makeConfig({ totalEnemies: 7 }), 1).state.enemiesToSpawn).toBe(7);
    expect(new World(makeConfig({ totalEnemies: 0 }), 1).state.enemiesToSpawn).toBe(0);
  });

  it('place le héros au centre bas avec les statistiques par défaut', () => {
    const world = new World(makeConfig(), 1);
    const hero = world.heroEntity;

    expect(hero.kind).toBe('hero');
    expect(hero.pos).toEqual({ x: 200, y: 620 }); // width / 2, height - 80
    expect(hero.vel).toEqual({ x: 0, y: 0 });
    expect(hero.radius).toBe(18);
    expect(hero.hp).toBe(100);
    expect(hero.maxHp).toBe(100);
    expect(world.heroHp).toBe(100);
    expect(world.heroMaxHp).toBe(100);
    expect(world.heroDamage).toBe(12);
    expect(world.heroFireRate).toBe(4);
    expect(world.heroVolley).toBe(1);
    expect(world.heroArmor).toBe(0);
    expect(world.heroSpeed).toBe(260);

    expect(world.enemiesList).toEqual([]);
    expect(world.bulletsList).toEqual([]);
    expect(world.enemyBulletsList).toEqual([]);
    expect(world.pickupsList).toEqual([]);
  });

  it('adapte la position initiale du héros à la taille du monde', () => {
    const world = new World(makeConfig({ width: 500, height: 900 }), 1);
    expect(world.heroEntity.pos).toEqual({ x: 250, y: 820 });
  });

  it('chaque monde possède ses propres identifiants', () => {
    const first = new World(makeConfig(), 1);
    expect(first.heroEntity.id).toBe(1);


    const second = new World(makeConfig(), 1);
    expect(second.heroEntity.id).toBe(1);
  });
});

describe('World — déplacement du héros', () => {
  it('moveHero déplace le héros de (dx, dy)', () => {
    const world = new World(makeConfig(), 1);

    world.moveHero(10, -20);
    expect(world.heroEntity.pos).toEqual({ x: 210, y: 600 });

    world.moveHero(-5.5, 12.25);
    expect(world.heroEntity.pos).toEqual({ x: 204.5, y: 612.25 });
  });

  it('moveHero clampe la position dans [radius, width - radius] × [radius, height - radius]', () => {
    const world = new World(makeConfig(), 1);
    const r = world.heroEntity.radius;

    world.moveHero(-10000, -10000);
    expect(world.heroEntity.pos).toEqual({ x: r, y: r });

    world.moveHero(10000, 10000);
    expect(world.heroEntity.pos).toEqual({ x: 400 - r, y: 700 - r });

    // Un petit déplacement depuis une borne reste dans le monde.
    world.moveHero(-1, -1);
    expect(world.heroEntity.pos).toEqual({ x: 400 - r - 1, y: 700 - r - 1 });

    // Les valeurs déjà aux bornes restent aux bornes.
    world.moveHeroTo(r, r);
    world.moveHero(-1, -1);
    expect(world.heroEntity.pos).toEqual({ x: r, y: r });

    world.moveHeroTo(400 - r, 700 - r);
    world.moveHero(1, 1);
    expect(world.heroEntity.pos).toEqual({ x: 400 - r, y: 700 - r });
  });

  it('moveHeroTo place le héros à la position demandée', () => {
    const world = new World(makeConfig(), 1);

    world.moveHeroTo(123, 456);
    expect(world.heroEntity.pos).toEqual({ x: 123, y: 456 });
  });

  it('moveHeroTo clampe aussi la position', () => {
    const world = new World(makeConfig(), 1);
    const r = world.heroEntity.radius;

    world.moveHeroTo(-50, 9999);
    expect(world.heroEntity.pos).toEqual({ x: r, y: 700 - r });

    world.moveHeroTo(9999, -50);
    expect(world.heroEntity.pos).toEqual({ x: 400 - r, y: r });
  });

  it('moveHero et moveHeroTo ne font rien si la phase n’est pas playing', () => {
    const world = new World(makeConfig(), 1);

    world.state.phase = 'gameOver';
    world.moveHero(50, -50);
    world.moveHeroTo(10, 10);
    expect(world.heroEntity.pos).toEqual({ x: 200, y: 620 });

    world.state.phase = 'levelComplete';
    world.moveHero(10, 10);
    world.moveHeroTo(300, 300);
    expect(world.heroEntity.pos).toEqual({ x: 200, y: 620 });
  });
});

describe('World — spawn des ennemis', () => {
  it('ne spawn rien avant 1 / spawnRate puis spawn un ennemi', () => {
    // spawnRate = 2 => intervalle de 0.5 s.
    const world = new World(makeConfig({ spawnRate: 2, totalEnemies: 2, enemySpeed: 0, enemyTypes: ['bandit'] }), 1);
    world.heroEntity.fireRate = 0;

    world.update(0.25);
    expect(world.enemiesList).toHaveLength(0);
    expect(world.state.enemiesToSpawn).toBe(2);

    world.update(0.25); // 0.5 s écoulées
    expect(world.enemiesList).toHaveLength(1);
    expect(world.state.enemiesToSpawn).toBe(1);

    const enemy = world.enemiesList[0];
    expect(enemy.kind).toBe('enemy');
    expect(['bandit', 'robot']).toContain(enemy.enemyType);
    expect(enemy.hp).toBe(10);
    expect(enemy.maxHp).toBe(10);
    expect(enemy.score).toBe(100);
    expect(enemy.xp).toBe(50);
    expect(enemy.radius).toBe(16);
    expect(enemy.pos.x).toBeGreaterThanOrEqual(16);
    expect(enemy.pos.x).toBeLessThanOrEqual(400 - 16);
  });

  it('préserve le temps excédentaire entre deux apparitions', () => {
    const world = new World(makeConfig({ spawnRate: 1, totalEnemies: 3, enemySpeed: 0 }), 1);
    world.heroEntity.fireRate = 0;

    world.update(1.5);
    expect(world.enemiesList).toHaveLength(1);
    expect(world.state.enemiesToSpawn).toBe(2);

    world.update(0.5);
    expect(world.enemiesList).toHaveLength(2);
    expect(world.state.enemiesToSpawn).toBe(1);
  });

  it('le nombre total d’ennemis spawnés correspond à totalEnemies', () => {
    const world = new World(makeConfig({ spawnRate: 1, totalEnemies: 3, enemySpeed: 0 }), 1);
    world.heroEntity.fireRate = 0;

    for (let i = 0; i < 5; i++) {
      world.update(1);
    }

    expect(world.enemiesList).toHaveLength(3);
    expect(world.state.enemiesToSpawn).toBe(0);

    // Aucun spawn supplémentaire une fois totalEnemies atteint.
    world.update(1);
    expect(world.enemiesList).toHaveLength(3);
    expect(world.state.enemiesToSpawn).toBe(0);
  });

  it('filtre les ennemis sortis du monde par le bas', () => {
    const world = new World(makeConfig({ spawnRate: 1, totalEnemies: 2, enemySpeed: 2000, enemyTypes: ['bandit'] }), 1);
    world.heroEntity.fireRate = 0;

    world.update(1.75);

    expect(world.state.enemiesToSpawn).toBe(1);
    expect(world.enemiesList).toHaveLength(0);
    expect(world.state.phase).toBe('playing');
  });

  it('garde un ennemi tant que pos.y < height + radius et le filtre à height + radius', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;

    const inside = makeEnemy({ pos: { x: 80, y: 700 + 16 - 1 }, hp: 10 });
    const outside = makeEnemy({ pos: { x: 300, y: 700 + 16 }, hp: 10 });
    world.enemiesList.push(inside, outside);

    world.update(0.001);

    expect(world.enemiesList).toHaveLength(1);
    expect(world.enemiesList[0]).toBe(inside);
  });
});

describe('World — régressions de simulation', () => {
  it('un seul kill et une seule récompense pour deux balles simultanées', () => {
    const world = new World(idleConfig(), 1);
    world.enemiesList.push(makeEnemy());
    world.bulletsList.push(
      makeHeroBullet({ pos: { x: 100, y: 100 } }),
      makeHeroBullet({ pos: { x: 100, y: 100 } }),
    );
    world.update(0);
    expect(world.state.kills).toBe(1);
    expect(world.state.earnedXp).toBe(50);
    expect(world.state.credits).toBe(10);
    expect(world.state.events.filter(e => e.type === 'kill')).toHaveLength(1);
    expect(world.bulletsList).toHaveLength(1);
  });

  it('détecte le premier ennemi traversé même sans chevauchement en fin de pas', () => {
    const world = new World(idleConfig(), 1);
    const first = makeEnemy({ pos: { x: 100, y: 160 } });
    const second = makeEnemy({ pos: { x: 100, y: 80 } });
    world.enemiesList.push(second, first);
    world.bulletsList.push(makeHeroBullet({ pos: { x: 100, y: 220 }, vel: { x: 0, y: -12000 } }));
    world.update(1 / 60);
    expect(first.hp).toBe(0);
    expect(second.hp).toBe(10);
  });

  it('ne ramasse pas un objet expiré même au contact du héros', () => {
    const world = new World(idleConfig(), 1);
    world.pickupsList.push(makePickup({ pos: { ...world.heroEntity.pos }, pickupType: 'credits', value: 10, ttl: 0.003 }));
    world.update(1 / 60);
    expect(world.pickupsList).toHaveLength(0);
    expect(world.state.credits).toBe(0);
  });

  it('déplace le héros vers la cible à la vitesse améliorée', () => {
    const world = new World(idleConfig(), 1);
    world.applyUpgrade({ speed: 40 });
    world.followTarget(260, 540, 0.1);
    expect(world.heroEntity.pos).toEqual({ x: 218, y: 596 });
    world.followTarget(260, 540, 1);
    expect(world.heroEntity.pos).toEqual({ x: 260, y: 540 });
    world.followTarget(-200, -200, 30);
    expect(world.heroEntity.pos).toEqual({ x: 18, y: 18 });
  });

  it('déclenche une impulsion, détruit les balles proches et impose un délai de récupération', () => {
    const world = new World(idleConfig(), 1);
    world.enemiesList.push(makeEnemy({ pos: { x: 200, y: 520 } }));
    world.enemyBulletsList.push(
      makeEnemyBullet({ pos: { x: 200, y: 530 } }),
      makeEnemyBullet({ pos: { x: 200, y: 100 } }),
    );
    expect(world.special()).toBe(true);
    expect(world.special()).toBe(false);
    world.update(0);
    expect(world.state.specialCooldown).toBe(SPECIAL_COOLDOWN);
    expect(world.state.kills).toBe(1);
    expect(world.enemyBulletsList).toHaveLength(1);
    expect(world.state.events.map(e => e.type)).toContain('special');
    world.update(SPECIAL_COOLDOWN);
    expect(world.special()).toBe(true);
  });

  it('annonce les nouvelles vagues après une pause entre les groupes', () => {
    const world = new World(makeConfig({ waveSize: 1, enemySpeed: 0 }), 1);
    world.update(2);
    expect(world.state.wave).toBe(1);
    expect(world.state.waveCount).toBe(3);
    expect(world.state.enemiesToSpawn).toBe(2);
    world.update(1.65);
    expect(world.state.wave).toBe(2);
    expect(world.state.events).toContainEqual({ type: 'wave', data: { wave: 2, waveCount: 3 } });
  });

  it('maintient le boss dans l’arène et exige sa mort pour terminer', () => {
    const world = new World(makeConfig({ boss: true, totalEnemies: 1, enemySpeed: 130 }), 1);
    world.heroEntity.fireRate = 0;
    world.applyUpgrade({ armor: 100 });
    world.update(30);
    const boss = world.enemiesList[0];
    expect(boss.pos.y).toBeCloseTo(700 * 0.23);
    expect(world.state.phase).toBe('playing');
    world.moveHeroTo(boss.pos.x, boss.pos.y);
    world.update(0);
    expect(boss.hp).toBe(80);
    for (const phase of [2, 3]) {
      world.bulletsList.push(makeHeroBullet({ pos: { ...boss.pos }, damage: 28 }));
      world.update(0);
      expect(boss.data.phase).toBe(phase);
      expect(world.state.events).toContainEqual({ type: 'bossPhase', pos: boss.pos, data: { phase } });
    }
    world.bulletsList.push(makeHeroBullet({ pos: { ...boss.pos }, damage: 28 }));
    world.update(0);
    expect(world.state.phase).toBe('levelComplete');
    expect(world.state.earnedXp).toBe(500);
  });
});

describe('World — tir du héros', () => {
  it('ne tire pas avant 1 / fireRate puis tire une balle après ~1 / fireRate secondes', () => {
    // fireRate 4 => intervalle de 0.25 s.
    const world = new World(idleConfig(), 1);

    world.update(0.2);
    expect(world.bulletsList).toHaveLength(0);

    world.update(0.05); // fireTimer = 0.25 s
    expect(world.bulletsList).toHaveLength(1);

    const bullet = world.bulletsList[0];
    expect(bullet.kind).toBe('bullet');
    expect(bullet.radius).toBe(5);
    expect(bullet.damage).toBe(12);
    expect(bullet.vel).toEqual({ x: 0, y: -700 });
    expect(bullet.pos.x).toBe(200);
    expect(bullet.pos.y).toBe(620 - 18);
    expect(bullet.ttl).toBe(1.5);
  });

  it('respecte la cadence de tir (fireRate tirs/s)', () => {
    const world = new World(idleConfig(), 1);
    world.applyUpgrade({ fireRate: 6 }); // 4 + 6 = 10 tirs/s => intervalle 0.1 s
    expect(world.heroFireRate).toBe(10);

    for (let i = 1; i <= 4; i++) {
      world.update(0.1);
      expect(world.bulletsList).toHaveLength(i);
    }

    expect(world.bulletsList.every((b) => b.kind === 'bullet')).toBe(true);
  });

  it('volley > 1 crée plusieurs balles par tir, réparties symétriquement', () => {
    const world = new World(idleConfig(), 1);
    world.applyUpgrade({ volley: 2 }); // 1 + 2 = 3 projectiles par tir
    expect(world.heroVolley).toBe(3);

    world.update(0.25);

    const bullets = world.bulletsList;
    expect(bullets).toHaveLength(3);
    expect(bullets.every((b) => b.damage === 12)).toBe(true);

    const xs = bullets.map((b) => b.pos.x).sort((a, b) => a - b);
    expect(xs[1]).toBe(200);
    expect(xs[0]).toBeLessThan(200);
    expect(xs[2]).toBeGreaterThan(200);
    expect(xs[1] - xs[0]).toBeCloseTo(xs[2] - xs[1], 6);
  });

  it('un double tir amélioré touche deux fois une cible centrée à longue portée', () => {
    const world = new World(idleConfig(), 1);
    world.applyUpgrade({ volley: 1, damage: 5 });
    const target = makeEnemy({ pos: { x: 200, y: 120 }, hp: 50, maxHp: 50, radius: 13 });
    world.enemiesList.push(target);

    world.update(0.25);
    expect(world.bulletsList).toHaveLength(2);
    expect(world.bulletsList.every(b => b.radius === 7 && b.data.powerShot === true && b.data.volley === 2)).toBe(true);
    world.heroEntity.fireRate = 0;
    world.update(0.72);
    expect(target.hp).toBe(16);
    expect(world.state.events.filter(e => e.type === 'hit')).toHaveLength(2);
  });

  it('retire les balles du héros expirées ou sorties du monde', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;

    world.bulletsList.push(
      makeHeroBullet({ pos: { x: 200, y: 300 }, ttl: 0.0005, vel: { x: 0, y: 0 } }), // expire
      makeHeroBullet({ pos: { x: 200, y: 0 }, ttl: 5, vel: { x: 0, y: -100000 } }), // sort par le haut
      makeHeroBullet({ pos: { x: 200, y: 300 }, ttl: 5, vel: { x: 0, y: 0 } }), // reste
    );

    world.update(0.001);

    expect(world.bulletsList).toHaveLength(1);
    expect(world.bulletsList[0].ttl).toBeCloseTo(5 - 0.001, 6);
  });
});

describe('World — tirs ennemis', () => {
  it('un bandit tire après avoir signalé son attaque', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(
      makeEnemy({ pos: { x: 50, y: 100 }, radius: 16, hp: 10, maxHp: 10, enemyType: 'bandit' }),
    );

    let steps = 0;
    let sawTelegraph = false;
    while (world.enemyBulletsList.length === 0 && steps < 2000) {
      world.update(0.01);
      sawTelegraph ||= Number(world.enemiesList[0].data.telegraph) > 0;
      steps++;
    }

    expect(steps).toBeLessThan(2000);
    expect(world.enemyBulletsList).toHaveLength(1);

    const bullet = world.enemyBulletsList[0];
    expect(bullet.kind).toBe('enemyBullet');
    expect(bullet.radius).toBe(6);
    expect(bullet.damage).toBe(10); // config.enemyDamage
    expect(sawTelegraph).toBe(true);
    expect(bullet.vel).toEqual({ x: 0, y: 245 });
    expect(bullet.pos.x).toBe(50);
    expect(bullet.pos.y).toBeCloseTo(100 + 16 + 245 * 0.01, 6);
    expect(world.enemiesList).toHaveLength(1);
  });

  it('un boss peut aussi tirer', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(
      makeEnemy({
        kind: 'boss',
        enemyType: 'boss',
        radius: 40,
        hp: 80,
        maxHp: 80,
        score: 1000,
        xp: 500,
        pos: { x: 200, y: 200 },
      }),
    );

    let steps = 0;
    while (world.enemyBulletsList.length === 0 && steps < 2000) {
      world.update(0.01);
      steps++;
    }

    expect(steps).toBeLessThan(2000);
    expect(world.enemyBulletsList.length).toBeGreaterThan(0);
    expect(world.enemyBulletsList[0].kind).toBe('enemyBullet');
    expect(world.enemyBulletsList[0].damage).toBe(10);
  });
});

describe('World — collision balle du héros → ennemi', () => {
  it('tuer un ennemi incrémente kills, score et combo et émet un event kill', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(
      makeEnemy({ pos: { x: 200, y: 560 }, hp: 5, maxHp: 5, enemyType: 'bandit', score: 100 }),
    );
    world.bulletsList.push(makeHeroBullet({ pos: { x: 200, y: 560 }, damage: 12 }));

    world.update(0);

    expect(world.state.kills).toBe(1);
    expect(world.state.score).toBe(100);
    expect(world.state.earnedXp).toBe(50);
    expect(world.state.credits).toBe(10);
    expect(world.state.combo).toBe(1);
    expect(world.state.maxCombo).toBe(1);
    expect(world.state.comboTimer).toBe(2);
    expect(world.enemiesList).toHaveLength(0);
    expect(world.bulletsList).toHaveLength(0);
    expect(world.state.events).toHaveLength(1);
    expect(world.state.events[0]).toEqual({
      type: 'kill',
      pos: { x: 200, y: 560 },
      data: { enemyType: 'bandit', id: 1000, radius: 16, phase: 1 },
    });
  });

  it('un tir non létal réduit les hp de l’ennemi sans le tuer', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    const enemy = makeEnemy({ pos: { x: 200, y: 560 }, hp: 20, maxHp: 20 });
    world.enemiesList.push(enemy);
    world.bulletsList.push(makeHeroBullet({ pos: { x: 200, y: 560 }, damage: 12 }));

    world.update(0);

    expect(enemy.hp).toBe(8);
    expect(world.enemiesList).toHaveLength(1);
    expect(world.bulletsList).toHaveLength(0);
    expect(world.state.kills).toBe(0);
    expect(world.state.score).toBe(0);
    expect(world.state.combo).toBe(0);
    expect(world.state.events.map((event) => event.type)).toEqual(['hit']);
  });

  it('deux kills dans la même frame incrémentent combo et maxCombo', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(
      makeEnemy({ pos: { x: 150, y: 560 }, hp: 5, maxHp: 5 }),
      makeEnemy({ pos: { x: 250, y: 560 }, hp: 5, maxHp: 5 }),
    );
    world.bulletsList.push(
      makeHeroBullet({ pos: { x: 150, y: 560 }, damage: 12 }),
      makeHeroBullet({ pos: { x: 250, y: 560 }, damage: 12 }),
    );

    world.update(0);

    expect(world.state.kills).toBe(2);
    expect(world.state.score).toBe(200);
    expect(world.state.combo).toBe(2);
    expect(world.state.maxCombo).toBe(2);
    expect(world.state.comboTimer).toBe(2);
    expect(world.enemiesList).toHaveLength(0);
    expect(world.bulletsList).toHaveLength(0);
    expect(world.state.events.filter((e) => e.type === 'kill')).toHaveLength(2);
  });
});

describe('World — collision balle ennemie → héros', () => {
  it('inflige damage - armor, réinitialise le combo et émet heroHit', () => {
    const world = new World(idleConfig({ enemyDamage: 10 }), 1);
    world.heroEntity.fireRate = 0;
    world.state.combo = 3;
    world.state.maxCombo = 3;
    world.enemyBulletsList.push(
      makeEnemyBullet({ pos: { x: 200, y: 620 }, damage: 10, ttl: 3 }),
    );

    world.update(0.001);

    expect(world.heroHp).toBe(90);
    expect(world.state.combo).toBe(0);
    expect(world.state.maxCombo).toBe(3);
    expect(world.enemyBulletsList).toHaveLength(0);
    expect(world.state.events).toHaveLength(1);
    expect(world.state.events[0]).toEqual({
      type: 'heroHit',
      pos: { x: 200, y: 620 },
      data: { damage: 10 },
    });
  });

  it('l’armure réduit les dégâts des balles ennemies', () => {
    const world = new World(idleConfig({ enemyDamage: 10 }), 1);
    world.heroEntity.fireRate = 0;
    world.applyUpgrade({ armor: 4 });
    world.enemyBulletsList.push(makeEnemyBullet({ pos: { x: 200, y: 620 }, damage: 10 }));

    world.update(0.001);

    expect(world.heroHp).toBe(94);
    expect(world.state.events).toContainEqual({
      type: 'heroHit',
      pos: { x: 200, y: 620 },
      data: { damage: 6 },
    });
  });

  it('une armure supérieure ou égale aux dégâts annule les dégâts', () => {
    const world = new World(idleConfig({ enemyDamage: 10 }), 1);
    world.heroEntity.fireRate = 0;
    world.applyUpgrade({ armor: 15 });
    world.enemyBulletsList.push(makeEnemyBullet({ pos: { x: 200, y: 620 }, damage: 10 }));

    world.update(0.001);

    expect(world.heroHp).toBe(100);
    expect(world.enemyBulletsList).toHaveLength(0);
    expect(world.state.events).toContainEqual({
      type: 'heroHit',
      pos: { x: 200, y: 620 },
      data: { damage: 0 },
    });
  });

  it('utilise les dégâts portés par la balle (bullet.damage), pas enemyDamage', () => {
    const world = new World(idleConfig({ enemyDamage: 10 }), 1);
    world.heroEntity.fireRate = 0;
    world.enemyBulletsList.push(makeEnemyBullet({ pos: { x: 200, y: 620 }, damage: 25 }));

    world.update(0.001);

    expect(world.heroHp).toBe(75);
    expect(world.state.events).toContainEqual({
      type: 'heroHit',
      pos: { x: 200, y: 620 },
      data: { damage: 25 },
    });
  });
});

describe('World — collision ennemi → héros', () => {
  it('inflige les dégâts, retire l’ennemi, réinitialise le combo et émet heroHit', () => {
    const world = new World(idleConfig({ enemyDamage: 10 }), 1);
    world.heroEntity.fireRate = 0;
    world.state.combo = 2;
    world.state.maxCombo = 2;

    // Placé à 30 px du héros : collision (18 + 16 = 34). La balle éventuellement tirée
    // par l'ennemi apparaît à +16 px en y et reste hors de portée du héros (distance ~34 > 24).
    const enemy = makeEnemy({ pos: { x: 230, y: 620 }, hp: 50, maxHp: 50 });
    world.enemiesList.push(enemy);

    world.update(0.001);

    expect(world.heroHp).toBe(90);
    expect(world.state.combo).toBe(0);
    expect(world.state.maxCombo).toBe(2);
    expect(world.enemiesList).toHaveLength(0);
    expect(enemy.hp).toBe(0);
    expect(world.state.events).toContainEqual({
      type: 'heroHit',
      pos: { x: 200, y: 620 },
      data: { damage: 10 },
    });
  });

  it('applique l’armure aux dégâts de collision ennemi', () => {
    const world = new World(idleConfig({ enemyDamage: 10 }), 1);
    world.heroEntity.fireRate = 0;
    world.applyUpgrade({ armor: 4 });
    world.enemiesList.push(makeEnemy({ pos: { x: 230, y: 620 }, hp: 50, maxHp: 50 }));

    world.update(0.001);

    expect(world.heroHp).toBe(94);
    expect(world.state.events).toContainEqual({
      type: 'heroHit',
      pos: { x: 200, y: 620 },
      data: { damage: 6 },
    });
  });

  it('annule les dégâts de collision si l’armure dépasse enemyDamage', () => {
    const world = new World(idleConfig({ enemyDamage: 10 }), 1);
    world.heroEntity.fireRate = 0;
    world.applyUpgrade({ armor: 20 });
    world.enemiesList.push(makeEnemy({ pos: { x: 230, y: 620 }, hp: 50, maxHp: 50 }));

    world.update(0.001);

    expect(world.heroHp).toBe(100);
    expect(world.enemiesList).toHaveLength(0);
    expect(world.state.events).toContainEqual({
      type: 'heroHit',
      pos: { x: 200, y: 620 },
      data: { damage: 0 },
    });
  });

  it('passe en gameOver quand les hp du héros tombent à 0', () => {
    const world = new World(idleConfig({ enemyDamage: 100 }), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(makeEnemy({ pos: { x: 230, y: 620 }, hp: 50, maxHp: 50 }));

    world.update(0.001);

    expect(world.heroHp).toBe(0);
    expect(world.state.phase).toBe('gameOver');
    const types = world.state.events.map((e) => e.type);
    expect(types).toContain('heroHit');
    expect(types).toContain('gameOver');
    expect(world.state.events.find((e) => e.type === 'gameOver')).toEqual({ type: 'gameOver' });

    // Une fois gameOver, update ne fait plus avancer la simulation.
    const time = world.state.time;
    const events = world.state.events;
    world.update(1);
    expect(world.state.time).toBe(time);
    expect(world.state.events).toBe(events);
  });
});

describe('World — pickups', () => {
  it('un pickup health soigne le héros et est retiré avec un event pickup', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.heroEntity.hp = 50;
    world.pickupsList.push(
      makePickup({ pos: { x: 200, y: 620 }, pickupType: 'health', value: 20 }),
    );

    world.update(0.001);

    expect(world.heroHp).toBe(70);
    expect(world.pickupsList).toHaveLength(0);
    expect(world.state.events).toContainEqual({
      type: 'pickup',
      pos: { x: 200, y: 620 },
      data: { pickupType: 'health' },
    });
  });

  it('le soin d’un pickup health est plafonné à maxHp', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.heroEntity.hp = 95;
    world.pickupsList.push(
      makePickup({ pos: { x: 200, y: 620 }, pickupType: 'health', value: 20 }),
    );

    world.update(0.001);

    expect(world.heroHp).toBe(100);
    expect(world.heroMaxHp).toBe(100);
    expect(world.pickupsList).toHaveLength(0);
  });

  it('un pickup xp ajoute son expérience et est retiré avec un event pickup', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.pickupsList.push(makePickup({ pos: { x: 200, y: 620 }, pickupType: 'xp', value: 50 }));

    world.update(0.001);

    expect(world.state.earnedXp).toBe(50);
    expect(world.state.score).toBe(0);
    expect(world.heroHp).toBe(100);
    expect(world.pickupsList).toHaveLength(0);
    expect(world.state.events).toContainEqual({
      type: 'pickup',
      pos: { x: 200, y: 620 },
      data: { pickupType: 'xp' },
    });
  });

  it('un pickup non touché reste dans le monde et se déplace selon vel.y', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.pickupsList.push(
      makePickup({ pos: { x: 100, y: 200 }, vel: { x: 0, y: 80 }, pickupType: 'health', value: 20 }),
    );

    world.update(0.5);

    expect(world.pickupsList).toHaveLength(1);
    expect(world.pickupsList[0].pos.x).toBe(100);
    expect(world.pickupsList[0].pos.y).toBeCloseTo(240, 6);
    expect(world.heroHp).toBe(100);
    expect(world.state.events).toEqual([]);
  });

  it('filtre les pickups dont pos.y > height + 20', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.pickupsList.push(
      makePickup({ pos: { x: 100, y: 721 }, vel: { x: 0, y: 0 } }),
      makePickup({ pos: { x: 300, y: 720 }, vel: { x: 0, y: 0 } }), // borne : height + 20
      makePickup({ pos: { x: 200, y: 719 }, vel: { x: 0, y: 0 } }),
    );

    world.update(0.001);

    expect(world.pickupsList).toHaveLength(1);
    expect(world.pickupsList[0].pos.y).toBe(719);
    expect(world.state.events).toEqual([]);
  });
});

describe('World — combo timer', () => {
  function killOne(world: World): void {
    world.enemiesList.push(makeEnemy({ pos: { x: 200, y: 560 }, hp: 5, maxHp: 5 }));
    world.bulletsList.push(makeHeroBullet({ pos: { x: 200, y: 560 }, damage: 12 }));
  }

  it('un kill remet comboTimer à 2 s', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    killOne(world);

    world.update(0);

    expect(world.state.combo).toBe(1);
    expect(world.state.comboTimer).toBe(2);
  });

  it('le combo reste actif avant 2 s sans kill puis retombe à 0 après 2 s', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    killOne(world);
    world.update(0);

    expect(world.state.combo).toBe(1);
    expect(world.state.comboTimer).toBe(2);

    world.update(1.5);
    expect(world.state.combo).toBe(1);
    expect(world.state.comboTimer).toBeCloseTo(0.5, 6);

    world.update(0.6); // 2.1 s sans kill au total
    expect(world.state.combo).toBe(0);
    expect(world.state.comboTimer).toBeLessThanOrEqual(0);
    expect(world.state.maxCombo).toBe(1);
  });

  it('maxCombo conserve le meilleur combo et un nouveau kill repart à 1', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(
      makeEnemy({ pos: { x: 150, y: 560 }, hp: 5, maxHp: 5 }),
      makeEnemy({ pos: { x: 250, y: 560 }, hp: 5, maxHp: 5 }),
    );
    world.bulletsList.push(
      makeHeroBullet({ pos: { x: 150, y: 560 }, damage: 12 }),
      makeHeroBullet({ pos: { x: 250, y: 560 }, damage: 12 }),
    );

    world.update(0);
    expect(world.state.combo).toBe(2);
    expect(world.state.maxCombo).toBe(2);

    world.update(2.1);
    expect(world.state.combo).toBe(0);
    expect(world.state.maxCombo).toBe(2);

    killOne(world);
    world.update(0);
    expect(world.state.combo).toBe(1);
    expect(world.state.maxCombo).toBe(2);
    expect(world.state.comboTimer).toBe(2);
  });
});

describe('World — transitions de phase', () => {
  it('passe en levelComplete quand totalEnemies = 0 et qu’aucun ennemi n’est présent', () => {
    const world = new World(makeConfig({ totalEnemies: 0, spawnRate: 1 }), 1);

    expect(world.state.phase).toBe('playing');

    world.update(0.001);

    expect(world.state.phase).toBe('levelComplete');
    expect(world.state.events).toContainEqual({ type: 'levelComplete' });

    // La simulation est figée une fois levelComplete.
    const time = world.state.time;
    world.update(1);
    expect(world.state.time).toBe(time);
  });

  it('ne passe pas en levelComplete s’il reste des ennemis à spawner', () => {
    const world = new World(makeConfig({ totalEnemies: 1, spawnRate: 0.0001 }), 1);
    world.heroEntity.fireRate = 0;

    world.update(0.001);

    expect(world.state.enemiesToSpawn).toBe(1);
    expect(world.state.phase).toBe('playing');
    expect(world.state.events).toEqual([]);
  });

  it('ne passe pas en levelComplete si un ennemi est encore en vie', () => {
    const world = new World(makeConfig({ totalEnemies: 0, spawnRate: 1 }), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(makeEnemy({ pos: { x: 100, y: 100 }, hp: 10 }));

    world.update(0.001);

    expect(world.enemiesList).toHaveLength(1);
    expect(world.state.phase).toBe('playing');
    expect(world.state.events).toEqual([]);
  });

  it('passe en levelComplete après le kill du dernier ennemi', () => {
    const world = new World(makeConfig({ totalEnemies: 0, spawnRate: 1 }), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(makeEnemy({ pos: { x: 200, y: 560 }, hp: 5, maxHp: 5 }));
    world.bulletsList.push(makeHeroBullet({ pos: { x: 200, y: 560 }, damage: 12 }));

    world.update(0);

    expect(world.state.kills).toBe(1);
    expect(world.state.phase).toBe('levelComplete');
    const types = world.state.events.map((e) => e.type);
    expect(types).toContain('kill');
    expect(types).toContain('levelComplete');
  });

  it('donne la priorité à gameOver sur levelComplete si le héros meurt', () => {
    const world = new World(makeConfig({ totalEnemies: 0, spawnRate: 1, enemyDamage: 100 }), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(makeEnemy({ pos: { x: 230, y: 620 }, hp: 50, maxHp: 50 }));

    world.update(0.001);

    expect(world.heroHp).toBe(0);
    expect(world.state.phase).toBe('gameOver');
    const types = world.state.events.map((e) => e.type);
    expect(types).toContain('gameOver');
    expect(types).not.toContain('levelComplete');
  });
});

describe('World — applyUpgrade', () => {
  it('modifie damage, fireRate, volley, armor et speed', () => {
    const world = new World(makeConfig(), 1);

    world.applyUpgrade({ damage: 5, fireRate: 1.5, volley: 2, armor: 3, speed: 40 });

    expect(world.heroDamage).toBe(17);
    expect(world.heroFireRate).toBe(5.5);
    expect(world.heroVolley).toBe(3);
    expect(world.heroArmor).toBe(3);
    expect(world.heroSpeed).toBe(300);
    expect(world.heroMaxHp).toBe(100);
    expect(world.heroHp).toBe(100);
  });

  it('maxHp augmente la vie max et soigne le héros', () => {
    const world = new World(makeConfig(), 1);
    world.heroEntity.hp = 40;

    world.applyUpgrade({ maxHp: 20 });

    expect(world.heroMaxHp).toBe(120);
    expect(world.heroHp).toBe(60);
  });

  it('maxHp au-dessus des hp actuelles soigne jusqu’au nouveau maximum', () => {
    const world = new World(makeConfig(), 1);

    world.applyUpgrade({ maxHp: 25 });

    expect(world.heroMaxHp).toBe(125);
    expect(world.heroHp).toBe(125);
  });

  it('des upgrades absents ou à 0 ne modifient rien', () => {
    const world = new World(makeConfig(), 1);

    world.applyUpgrade({});
    world.applyUpgrade({ damage: 0, fireRate: 0, volley: 0, maxHp: 0, armor: 0, speed: 0 });

    expect(world.heroDamage).toBe(12);
    expect(world.heroFireRate).toBe(4);
    expect(world.heroVolley).toBe(1);
    expect(world.heroMaxHp).toBe(100);
    expect(world.heroHp).toBe(100);
    expect(world.heroArmor).toBe(0);
    expect(world.heroSpeed).toBe(260);
  });

  it('les upgrades s’accumulent', () => {
    const world = new World(makeConfig(), 1);

    world.applyUpgrade({ damage: 3 });
    world.applyUpgrade({ damage: 3, armor: 1 });

    expect(world.heroDamage).toBe(18);
    expect(world.heroArmor).toBe(1);
  });
});

describe('World — events et entities', () => {
  it('state.events est réinitialisé à chaque update et ne s’accumule pas', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(makeEnemy({ pos: { x: 200, y: 560 }, hp: 5, maxHp: 5 }));
    world.bulletsList.push(makeHeroBullet({ pos: { x: 200, y: 560 }, damage: 12 }));

    world.update(0);
    expect(world.state.events.map((e) => e.type)).toEqual(['kill']);

    world.update(0.001);
    expect(world.state.events).toEqual([]);

    world.update(0.001);
    expect(world.state.events).toEqual([]);
  });

  it('state.events contient les événements de la frame courante', () => {
    const world = new World(idleConfig({ enemyDamage: 10 }), 1);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(makeEnemy({ pos: { x: 200, y: 560 }, hp: 5, maxHp: 5 }));
    world.bulletsList.push(makeHeroBullet({ pos: { x: 200, y: 560 }, damage: 12 }));
    world.enemyBulletsList.push(makeEnemyBullet({ pos: { x: 200, y: 620 }, damage: 10 }));

    world.update(0);

    const types = world.state.events.map((e) => e.type).sort();
    expect(types).toEqual(['heroHit', 'kill']);
    expect(world.heroHp).toBe(90);
    expect(world.state.kills).toBe(1);
  });

  it('state.entities contient le héros puis les ennemis, balles, balles ennemies et pickups', () => {
    // Seed 1 : premier tirage RNG = 0.627 > 0.02, l'ennemi ne tire donc pas pendant ce test.
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;

    const enemy = makeEnemy({ pos: { x: 50, y: 100 }, hp: 10, vel: { x: 0, y: 0 } });
    const bullet = makeHeroBullet({ pos: { x: 350, y: 300 }, vel: { x: 0, y: 0 }, ttl: 1.5 });
    const enemyBullet = makeEnemyBullet({ pos: { x: 60, y: 400 }, vel: { x: 0, y: 0 }, damage: 10 });
    const pickup = makePickup({ pos: { x: 300, y: 500 }, vel: { x: 0, y: 0 }, pickupType: 'xp', value: 50 });

    world.enemiesList.push(enemy);
    world.bulletsList.push(bullet);
    world.enemyBulletsList.push(enemyBullet);
    world.pickupsList.push(pickup);

    world.update(0.001);

    const entities = world.state.entities;
    expect(entities).toHaveLength(5);
    expect(entities).toEqual([world.heroEntity, enemy, bullet, enemyBullet, pickup]);
    expect(entities[0]).toBe(world.heroEntity);
    expect(entities.filter((e) => e.kind === 'hero')).toHaveLength(1);
    expect(entities.filter((e) => e.kind === 'enemy')).toHaveLength(1);
    expect(entities.filter((e) => e.kind === 'bullet')).toHaveLength(1);
    expect(entities.filter((e) => e.kind === 'enemyBullet')).toHaveLength(1);
    expect(entities.filter((e) => e.kind === 'pickup')).toHaveLength(1);
  });

  it('state.entities ne contient plus les entités retirées', () => {
    // Seed 2 : pas de tir ennemi (0.734) ni de pickup (0.325 puis 0.285).
    const world = new World(idleConfig(), 2);
    world.heroEntity.fireRate = 0;
    world.enemiesList.push(makeEnemy({ pos: { x: 200, y: 560 }, hp: 5, maxHp: 5 }));
    world.bulletsList.push(makeHeroBullet({ pos: { x: 200, y: 560 }, damage: 12 }));

    world.update(0);

    expect(world.state.entities).toEqual([world.heroEntity]);
  });
});

describe('World — boss', () => {
  it('avec boss = true et totalEnemies = 1, l’ennemi spawné est un boss renforcé', () => {
    const world = new World(
      makeConfig({ boss: true, totalEnemies: 1, spawnRate: 1, enemySpeed: 50, enemyHp: 10 }),
      1,
    );
    world.heroEntity.fireRate = 0;

    world.update(1);

    expect(world.state.enemiesToSpawn).toBe(0);
    expect(world.enemiesList).toHaveLength(1);

    const boss = world.enemiesList[0];
    expect(boss.kind).toBe('boss');
    expect(boss.enemyType).toBe('boss');
    expect(boss.radius).toBe(40);
    expect(boss.hp).toBe(10 * 8);
    expect(boss.maxHp).toBe(10 * 8);
    expect(boss.score).toBe(1000);
    expect(boss.xp).toBe(500);
    expect(boss.speed).toBe(25); // enemySpeed * 0.5
    expect(boss.vel.y).toBe(25);
    expect(boss.data).toMatchObject({ isBoss: true, phase: 1 });
    expect(boss.pos.x).toBeGreaterThanOrEqual(40);
    expect(boss.pos.x).toBeLessThanOrEqual(400 - 40);
  });

  it('avec totalEnemies = 2, le boss est le dernier ennemi spawné', () => {
    const world = new World(
      makeConfig({ boss: true, totalEnemies: 2, spawnRate: 1, enemySpeed: 0 }),
      1,
    );
    world.heroEntity.fireRate = 0;

    world.update(1);
    world.update(1);

    expect(world.enemiesList).toHaveLength(2);
    expect(world.enemiesList[0].kind).toBe('enemy');
    expect(world.enemiesList[0].enemyType).not.toBe('boss');
    expect(world.enemiesList[1].kind).toBe('boss');
    expect(world.enemiesList[1].enemyType).toBe('boss');
  });
});

describe('World — duel et nouveaux archétypes', () => {
  it('ralentit le monde, suspend le tir et recharge selon le temps réel', () => {
    const world = new World(idleConfig(), 1);
    expect(world.startDuel()).toBe(true);
    expect(world.startDuel()).toBe(false);
    world.followTarget(80, 550, 1);
    expect(world.heroEntity.pos).toEqual({ x: 200, y: 620 });
    world.update(1);
    expect(world.state.time).toBeCloseTo(0.2);
    expect(world.state.duelRemaining).toBeCloseTo(2);
    expect(world.state.duelCooldown).toBeCloseTo(14);
    expect(world.bulletsList).toHaveLength(0);
    const paused = { ...world.state };
    world.update(0);
    expect(world.state.duelRemaining).toBe(paused.duelRemaining);
    expect(world.state.duelCooldown).toBe(paused.duelCooldown);

    world.update(DUEL_DURATION - 1);
    expect(world.state.duelRemaining).toBe(0);
    expect(world.state.time).toBeCloseTo(0.6);
    expect(world.bulletsList).toHaveLength(0);
    expect(world.state.events.some(e => e.type === 'duelEnd')).toBe(true);
    world.update(0.25);
    expect(world.bulletsList).toHaveLength(1);
    world.update(DUEL_COOLDOWN - DUEL_DURATION - 0.25);
    expect(world.state.duelCooldown).toBe(0);
    expect(world.startDuel()).toBe(true);
  });

  it('marque des cibles visibles distinctes et tire une fois sur chacune à la fin', () => {
    const world = new World(idleConfig(), 1);
    const first = makeEnemy({ id: 1001, pos: { x: 100, y: 280 }, hp: 100, maxHp: 100 });
    const second = makeEnemy({ id: 1002, pos: { x: 300, y: 280 }, hp: 280, maxHp: 280 });
    const outside = makeEnemy({ id: 1003, pos: { x: 100, y: -15 } });
    world.enemiesList.push(first, second, outside);
    world.applyUpgrade({ damage: 5 });
    expect(world.markTarget(100, 280)).toBe(false);
    expect(world.startDuel()).toBe(true);
    expect(world.markTarget(132, 280)).toBe(true);
    expect(world.markTarget(100, 280)).toBe(false);
    expect(world.markTarget(300, 280)).toBe(true);
    expect(world.markTarget(100, 0)).toBe(false);
    expect(world.state.markedIds).toEqual([1001, 1002]);

    world.update(DUEL_DURATION);
    expect(world.state.earnedXp).toBe(first.xp);
    expect(world.state.kills).toBe(1);
    expect(second.hp).toBe(280 - 8 * 17);
    expect(outside.hp).toBe(10);
    expect(world.state.markedIds).toEqual([]);
    expect(world.state.events.filter(e => e.type === 'critical').map(e => e.data?.id)).toEqual([1001, 1002]);
  });

  it.each(['bandit', 'robot', 'drone', 'enforcer', 'rider', 'marshal', 'sniper', 'boss1', 'boss2', 'boss3'])(
    'les projectiles du %s conservent leur cap après le tir', pattern => {
      const enemyType = pattern.startsWith('boss') ? 'boss' : pattern;
      const phase = enemyType === 'boss' ? Number(pattern.slice(-1)) : 1;
      const world = new World(idleConfig({ roadIndex: 2 }), 4);
      world.heroEntity.fireRate = 0;
      const shooter = makeEnemy({ enemyType, kind: enemyType === 'boss' ? 'boss' : 'enemy',
        pos: { x: 110, y: 180 }, data: { fireIn: .05, phase } });
      world.enemiesList.push(shooter);
      world.update(.05);
      const view = () => roads[2].frame(world.state).entities.filter(e => e.kind === 'enemyBullet');
      const shots = view();
      expect(shots.length).toBeGreaterThan(0);
      for (let frame = 1; frame <= 18; frame++) {
        shooter.pos.x += frame <= 9 ? 3 : -3;
        world.moveHeroTo(200 + frame * 5, 620);
        world.update(1 / 60);
        const current = view();
        for (const shot of shots) {
          const pos = current.find(b => b.id === shot.id)!.pos;
          expect(pos.x).toBeCloseTo(shot.pos.x + shot.vel.x * frame / 60, 6);
          expect(pos.y).toBeCloseTo(shot.pos.y + shot.vel.y * frame / 60, 6);
        }
      }
    },
  );

  it('le tireur d’élite verrouille sa direction avant de tirer', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    const sniper = makeEnemy({ enemyType: 'sniper', pos: { x: 80, y: 200 }, data: { fireIn: 0.95 } });
    world.enemiesList.push(sniper);
    world.update(0.1);
    expect(Number(sniper.data.telegraph)).toBeGreaterThan(0.8);
    expect(world.enemyBulletsList).toHaveLength(0);
    const angle = Number(sniper.data.aimAngle);
    expect(angle).toBeCloseTo(Math.atan2(120, 420));
    world.moveHeroTo(320, 620);
    world.update(0.85);
    expect(world.enemyBulletsList).toHaveLength(1);
    expect(world.enemyBulletsList[0].vel.x).toBeCloseTo(Math.sin(angle) * 405);
    expect(world.enemyBulletsList[0].damage).toBe(14);
  });

  it('le chargeur avertit puis accélère brièvement sans tirer', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    const charger = makeEnemy({ enemyType: 'charger', pos: { x: 100, y: 200 }, vel: { x: 0, y: 90 }, speed: 90 });
    world.enemiesList.push(charger);
    world.update(0.5);
    expect(charger.pos.y).toBe(200);
    expect(Number(charger.data.telegraph)).toBeGreaterThan(0);
    world.update(0.35);
    expect(charger.data.charging).toBe(true);
    expect(charger.pos.y).toBeCloseTo(264);
    expect(charger.pos.x).toBeGreaterThan(100);
    world.update(0.85);
    expect(charger.data.charging).toBe(false);
    expect(world.enemyBulletsList).toHaveLength(0);
  });
});


describe('World — armement, compétences et couverts', () => {
  it.each([
    ['revolver', 1, 12, 700],
    ['dual', 2, 9, 700],
    ['shotgun', 5, 7, 630],
    ['carbine', 1, 18, 965],
  ] as const)('différencie les tirs de %s', (weapon, count, damage, speed) => {
    const world = new World(idleConfig(), 1);
    world.equip(weapon, {});
    world.update(1 / world.heroFireRate);
    expect(world.bulletsList).toHaveLength(count);
    expect(world.bulletsList.every(bullet => bullet.damage === damage && bullet.vel.y === -speed && bullet.data.weapon === weapon)).toBe(true);
    if (weapon === 'shotgun') {
      expect(world.bulletsList.length).toBeGreaterThan(1);
      expect(world.bulletsList[0].ttl).toBeLessThan(0.6);
      expect(world.bulletsList[0].vel.x).toBeLessThan(world.bulletsList[4].vel.x);
    }
  });

  it('une balle de carabine traverse sa première cible une seule fois', () => {
    const world = new World(idleConfig(), 1);
    world.equip('carbine', {});
    const near = makeEnemy({ id: 1001, pos: { x: 200, y: 430 }, hp: 100, maxHp: 100 });
    const far = makeEnemy({ id: 1002, pos: { x: 200, y: 300 }, hp: 100, maxHp: 100 });
    world.enemiesList.push(near, far);
    world.update(1 / world.heroFireRate);
    world.heroEntity.fireRate = 0;
    world.update(0.4);
    expect(near.hp).toBe(82);
    expect(far.hp).toBe(82);
    expect(world.bulletsList).toHaveLength(0);
  });

  it('le rang trois de Pistolero renforce le quatrième tir', () => {
    const world = new World(idleConfig(), 1);
    world.equip('revolver', { gunslinger: 3 });
    expect(world.heroDamage).toBe(15);
    expect(world.heroFireRate).toBe(4.7);
    world.update(4 / world.heroFireRate);
    expect(world.bulletsList.map(bullet => bullet.damage)).toEqual([15, 15, 15, 25]);
  });

  it('le bouclier absorbe puis se reconstitue, et le pulse est renforcé', () => {
    const world = new World(idleConfig(), 1);
    world.equip('revolver', { cyber: 3 });
    world.enemyBulletsList.push(makeEnemyBullet({ damage: 30, pos: { ...world.heroEntity.pos } }));
    world.update(0);
    expect(world.heroHp).toBe(100);
    expect(world.state.shield).toBe(8);
    world.update(4);
    expect(world.state.shield).toBeCloseTo(15, 0);
    expect(world.special()).toBe(true);
    expect(world.state.specialCooldown).toBe(SPECIAL_COOLDOWN - 2);
    world.update(0);
    expect(world.state.events.find(e => e.type === 'special')?.data?.radius).toBe(342);
  });

  it('le duel avancé marque en groupe, ricoche, restitue du temps et bonifie le score', () => {
    const world = new World(idleConfig(), 1);
    world.equip('revolver', { deadeye: 3 });
    world.enemiesList.push(
      makeEnemy({ id: 101, pos: { x: 80, y: 280 } }),
      makeEnemy({ id: 102, pos: { x: 135, y: 280 } }),
      makeEnemy({ id: 103, pos: { x: 225, y: 280 } }),
      makeEnemy({ id: 104, pos: { x: 380, y: 280 } }),
    );
    expect(world.startDuel()).toBe(true);
    expect(world.state.duelCooldown).toBe(11);
    expect(world.markTarget(80, 280)).toBe(true);
    expect(world.state.markedIds).toEqual([101, 102]);
    world.update(world.state.duelDuration);
    expect(world.state.kills).toBe(3);
    expect(world.state.score).toBe(410);
    expect(world.state.duelRemaining).toBeCloseTo(1.2);
    expect(world.state.duelCooldown).toBeCloseTo(4.5);
    expect(world.state.events.filter(e => e.type === 'ricochet')).toHaveLength(1);
    world.update(1.2);
    expect(world.state.events.find(e => e.type === 'duelEnd')?.data?.scoreBonus).toBe(100);
  });

  it('un couvert prend une balle ennemie à la place du héros puis se brise sous les tirs', () => {
    const world = new World(idleConfig({ cover: [{ x: 200, y: 542, coverType: 'crate' }] }), 1);
    world.enemyBulletsList.push(makeEnemyBullet({ pos: { x: 200, y: 500 }, vel: { x: 0, y: 11000 } }));
    world.update(1 / 60);
    expect(world.heroHp).toBe(100);
    const cover = world.state.entities.find(entity => entity.kind === 'cover');
    expect(cover?.hp).toBe(36);
    world.bulletsList.push(makeHeroBullet({ damage: 36, pos: { x: 200, y: 580 }, vel: { x: 0, y: -11000 } }));
    world.update(1 / 60);
    expect(world.state.entities.some(entity => entity.kind === 'cover')).toBe(false);
    expect(world.state.events.some(event => event.type === 'coverBreak')).toBe(true);
  });

  it('un drone explosif avertit avant la détonation de proximité', () => {
    const world = new World(idleConfig(), 1);
    world.heroEntity.fireRate = 0;
    const drone = makeEnemy({ enemyType: 'explosive', pos: { x: 200, y: 550 } });
    world.enemiesList.push(drone);
    world.update(0.25);
    expect(Number(drone.data.telegraph)).toBeGreaterThan(0);
    expect(world.heroHp).toBe(100);
    world.update(0.4);
    expect(world.enemiesList).toHaveLength(0);
    expect(world.heroHp).toBe(86.5);
    expect(world.state.events.some(event => event.type === 'explosion')).toBe(true);
  });
});

it('keeps hidden enemies harmless until they reach the road', () => {
  const world = new World(idleConfig(), 1);
  const hero = world.heroEntity;
  hero.fireRate = 0;
  hero.pos.y = hero.radius;
  const drone = makeEnemy({ enemyType: 'explosive', pos: { x: hero.pos.x + 55, y: -4 } });
  const bandit = makeEnemy({ id: 1001, pos: { x: hero.pos.x, y: -4 } });
  world.enemiesList.push(drone, bandit);
  world.update(.15);
  expect(world.heroHp).toBe(100);
  expect(drone.data.telegraph).toBeFalsy();
  expect(bandit.hp).toBeGreaterThan(0);
  drone.pos.y = 1;
  world.update(.05);
  expect(Number(drone.data.telegraph)).toBeGreaterThan(0);
});

describe('charger against cover', () => {
  for (const coverType of ['crate', 'barrier'] as const) {
    it('resolves a collision with a ' + coverType, () => {
      const world = new World(idleConfig({ cover: [{ x: 200, y: 450, coverType }] }));
      world.heroEntity.fireRate = 0;
      world.enemiesList.push(makeEnemy({ enemyType: 'charger', pos: { x: 200, y: 425 },
        data: { dashLeft: .5, dashX: 0 } }));
      world.state.markedIds = [world.enemiesList[0]!.id];
      world.update(1 / 60);
      const barrier = coverType === 'barrier';
      expect(world.state.markedIds.length).toBe(barrier ? 0 : 1);
      expect(world.enemiesList.length).toBe(barrier ? 0 : 1);
      expect(world.state.entities.some(e => e.kind === 'cover')).toBe(barrier);
      expect(world.state.events.some(e => e.type === 'coverBreak')).toBe(!barrier);
    });
  }
});
