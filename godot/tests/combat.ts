// Référence figée : à lancer dans une copie du commit a26bd60, dernier état du jeu TypeScript (voir godot/README.md).
// Produit combat.json : les six niveaux complets, toutes les armes, le Duel,
// l'impulsion, le bouclier et la visée, avec le moteur TypeScript d'origine.
import { writeFileSync } from 'node:fs';
import { World } from '../../src/core/world';
import { getLevel } from '../../src/game/levels';

const WEAPONS = ['revolver', 'dual', 'shotgun', 'carbine'] as const;
const PHASES = ['approach', 'shelter', 'peek', 'fire'];

function run(level: number, seed: number, weapon: typeof WEAPONS[number], rank: number, hp: number, style: number) {
  const config = getLevel(level);
  const world = new World(config, seed);
  world.applyUpgrade({ maxHp: hp, damage: rank * 4, fireRate: rank * .5, volley: rank ? 1 : 0, armor: rank * .1, speed: rank * 20 });
  world.equip(weapon, { gunslinger: rank, cyber: (rank + style) % 4, deadeye: (rank + level) % 4 });
  const frames: unknown[] = [];
  let step = 0;
  for (; step < 5400 && world.state.phase === 'playing'; step++) {
    const x = 200 + (150 - 40 * style) * Math.sin(step / (40 + 9 * style));
    const y = 560 + 60 * Math.cos(step / 97);
    world.followTarget(x, y, 1 / 60);
    if (style === 1 && step % 75 === 0) world.selectTarget(world.enemiesList.at(-1)?.id ?? null);
    if (style === 2 && step % 20 === 0) {
      const turn = Math.floor(step / 20) % 9;
      world.aimToward(turn === 8 ? null : { x: Math.sin(turn / 2 - 2), y: -Math.cos(turn / 2 - 2) });
    }
    if (step % 330 === 200) world.special();
    if (step % 240 === 120) world.startDuel();
    if (world.state.duelRemaining > 0 && step % 9 === 0) {
      const list = world.enemiesList;
      const foe = list[Math.floor(step / 9) % Math.max(1, list.length)];
      if (foe) { world.markTarget(foe.pos.x + 3, foe.pos.y - 4); }
    }
    world.update(1 / 60);
    const s = world.state;
    if (step % 30 && s.phase === 'playing') continue;
    frames.push([step, s.phase === 'victory' ? 'levelComplete' : s.phase,
      [s.score, s.kills, s.combo, s.maxCombo, s.earnedXp, s.credits, s.wave, s.enemiesToSpawn, s.targetId ?? -1, s.markedIds.length],
      [world.heroEntity.pos.x, world.heroEntity.pos.y, world.heroHp, s.shield, s.specialCooldown, s.duelRemaining, s.duelCooldown, s.time],
      s.entities.filter(e => e.kind === 'cover').map(e => [e.id, e.hp]),
      world.enemiesList.map(e => [e.id, e.pos.x, e.pos.y, e.hp, Number(e.data.fireIn), Number(e.data.coverCrouch ?? 0), PHASES.indexOf(String(e.data.coverPhase))]),
      [...world.bulletsList, ...world.enemyBulletsList].map(b => {
        const { point } = b.data.flight as { point: { x: number; y: number } };
        return [b.id, point.x, point.y, b.damage];
      }),
      world.pickupsList.map(p => [p.id, p.pos.x, p.pos.y])].map(v => Array.isArray(v) ? JSON.parse(JSON.stringify(v), (_, n) => typeof n === 'number' ? Number(n.toFixed(9)) : n) : v));
  }
  const seen = world.state;
  console.log(level, weapon, 'rang', rank, 'style', style, step, seen.phase, 'abattus', seen.kills);
  return { level, seed, weapon, rank, hp, style, steps: step, frames };
}

const runs = [];
for (let level = 0; level < 6; level++) for (let i = 0; i < 4; i++)
  runs.push(run(level, 3 + level * 7 + i, WEAPONS[i], (level + i) % 4, i === 0 ? 0 : 1500, (level + i) % 3));
writeFileSync(process.argv[2], JSON.stringify(runs));
