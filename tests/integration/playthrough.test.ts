import { roads } from '../../src/render/road';
import { expect, it } from 'vitest';
import type { Enemy } from '../../src/core/types';
import type { World } from '../../src/core/world';
import { Game } from '../../src/game/game';

const STEP = 1 / 60;
const PILOT_Y = 645;

function chooseLane(world: World, level: number): number {
  const road = roads[level];
  const shots = road.frame(world.state).entities.filter(e => e.kind === 'enemyBullet');
  const hero = world.heroEntity;
  let target: Enemy | undefined;
  let targetCost = Infinity;
  for (const enemy of world.enemiesList) {
    if (enemy.pos.y <= 0 || enemy.pos.y >= PILOT_Y - 60) continue;
    const cost = Math.abs(enemy.pos.x - hero.pos.x) - enemy.pos.y / 5;
    if (cost < targetCost) {
      target = enemy;
      targetCost = cost;
    }
  }

  const aim = target?.pos.x ?? 200;
  let lane = hero.pos.x;
  let best = Infinity;
  for (let x = 20; x <= 380; x += 8) {
    let cost = Math.abs(x - aim) * 0.65 + Math.abs(x - hero.pos.x) * 0.25;
    const lanePoint = road.project({ x, y: PILOT_Y });
    for (const bullet of shots) {
      const time = (lanePoint.y - bullet.pos.y) / bullet.vel.y;
      if (time < -0.07 || time > 0.62) continue;
      const distance = Math.abs(lanePoint.x - bullet.pos.x - bullet.vel.x * time);
      cost += Math.max(0, 32 - distance) * 14;
    }
    for (const enemy of world.enemiesList) {
      if (Math.abs(enemy.pos.y - PILOT_Y) >= 70) continue;
      cost += Math.max(0, 45 - Math.abs(enemy.pos.x - x)) * 14;
    }
    if (cost < best) {
      lane = x;
      best = cost;
    }
  }
  return lane;
}

it('termine les six niveaux avec déplacement, esquive, duel, impulsion et achats', () => {
  const game = new Game();
  game.start();
  let bossDefeated = false;
  let marshalDefeated = false;
  let specialUses = 0;
  let firstLevelChargerWave = 0;
  let sniperSeen = false;
  let criticalHits = 0;
  let usedDuel = false;
  for (let level = 0; level < game.levelCount; level++) {
    game.startLevel();
    const world = game.currentWorld;
    expect(world).not.toBeNull();
    if (!world) throw new Error('Niveau non initialisé');

    for (let tick = 0; tick < 6000 && game.currentPhase === 'playing'; tick++) {
      const charger = world.enemiesList.find(enemy => enemy.enemyType === 'charger' && enemy.pos.y > 0);
      if (level === 0 && charger && !firstLevelChargerWave) firstLevelChargerWave = world.state.wave;
      sniperSeen ||= world.enemiesList.some(enemy => enemy.enemyType === 'sniper');
      if (level === 0 && charger && !usedDuel && world.startDuel()) {
        expect(world.markTarget(charger.pos.x, charger.pos.y)).toBe(true);
        usedDuel = true;
        game.pause();
        const remaining = world.state.duelRemaining;
        const cooldown = world.state.duelCooldown;
        game.update(5);
        expect(world.state.duelRemaining).toBe(remaining);
        expect(world.state.duelCooldown).toBe(cooldown);
        game.resume();
      }

      game.followTarget(chooseLane(world, level), PILOT_Y, STEP);
      const hero = world.heroEntity.pos;
      const nearbyEnemies = world.enemiesList.filter(e => Math.hypot(e.pos.x - hero.x, e.pos.y - hero.y) < 253);
      const nearbyBullet = world.enemyBulletsList.some(b => Math.hypot(b.pos.x - hero.x, b.pos.y - hero.y) < 70);
      if ((nearbyEnemies.length >= 2 || nearbyBullet) && game.special()) specialUses++;

      game.update(STEP);
      criticalHits += world.state.events.filter(event => event.type === 'critical').length;
      bossDefeated ||= world.state.events.some(event => event.type === 'kill' && event.data?.enemyType === 'boss');
      marshalDefeated ||= world.state.events.some(event => event.type === 'kill' && event.data?.enemyType === 'marshal');
    }

    expect(game.currentPhase, `niveau ${level + 1}`).toBe('levelComplete');
    expect(world.heroHp).toBeGreaterThan(0);
    expect(world.state.kills).toBeGreaterThan(0);
    for (const upgrade of game.snapshot().availableUpgrades) {
      if (game.currentHero.credits >= upgrade.cost) game.applyUpgrade(upgrade.id);
    }
    game.nextLevel();
  }
  expect(game.currentHero.upgrades).toContain('volley_1');
  expect(specialUses).toBeGreaterThan(0);
  expect(firstLevelChargerWave).toBeGreaterThan(1);
  expect(sniperSeen).toBe(true);
  expect(criticalHits).toBe(1);
  expect(bossDefeated).toBe(true);
  expect(marshalDefeated).toBe(true);
  expect(game.currentPhase).toBe('victory');
});
