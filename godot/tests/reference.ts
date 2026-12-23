// Référence figée : à lancer dans une copie du commit a26bd60, dernier état du jeu TypeScript (voir godot/README.md).
// Produit reference.json avec le moteur TypeScript d'origine.
// Voir README.md pour la commande.
import { writeFileSync } from 'node:fs';
import { Perspective } from '../../src/core/perspective';
import { Rng } from '../../src/core/rng';
import { World } from '../../src/core/world';
import { getLevel } from '../../src/game/levels';
import type { Vec2 } from '../../src/core/types';

const road = new Perspective(1);
const rng = new Rng(2);
const units = {
  rng: Array.from({ length: 50 }, () => rng.next()),
  points: [] as number[][],
};
for (const x of [-30, 18, 118, 200, 298, 382]) {
  for (const y of [-19, 0, 60, 233.3, 440, 520, 620, 700]) {
    const p = road.project({ x, y });
    const q = road.inverse(p);
    const c = road.constrain({ x: p.x * 1.3 - 40, y: p.y * 1.1 }, 18);
    units.points.push([x, y, p.x, p.y, q.x, q.y, c.x, c.y, road.scale(y), road.objectScale(y), road.heroScale(y)]);
  }
}

// Parcours du doigt, dans le repère de la simulation. Repris à l'identique en GDScript.
const paths: Record<string, (n: number) => Vec2 | null> = {
  immobile: () => null,
  balayage: n => ({ x: 200 + 160 * Math.sin(n / 55), y: 610 }),
  offensif: n => ({ x: 200 + 150 * Math.sin(n / 40), y: 500 + 90 * Math.cos(n / 97) }),
  abri: n => ({ x: 118 + 20 * Math.sin(n / 30), y: 640 }),
};

function run(seed: number, path: string, pick: boolean) {
  const world = new World({ ...getLevel(1), enemyTypes: ['bandit', 'bandit', 'robot'] }, seed);
  const frames: unknown[] = [];
  let step = 0;
  for (; step < 7200 && world.state.phase === 'playing'; step++) {
    const point = paths[path](step);
    if (point) world.followTarget(point.x, point.y, 1 / 60);
    if (pick && step % 90 === 0) world.selectTarget(world.enemiesList.at(-1)?.id ?? null);
    world.update(1 / 60);
    const s = world.state;
    if (step % 20 && s.phase === 'playing') continue;
    frames.push({
      step, phase: s.phase, score: s.score, kills: s.kills, combo: s.combo, xp: s.earnedXp, credits: s.credits,
      wave: s.wave, spawn: s.enemiesToSpawn, target: s.targetId ?? -1,
      hero: [world.heroEntity.pos.x, world.heroEntity.pos.y, world.heroHp],
      cover: s.entities.filter(e => e.kind === 'cover').map(e => [e.id, e.hp]),
      foes: world.enemiesList.map(e => [e.id, e.pos.x, e.pos.y, e.hp, Number(e.data.fireIn), Number(e.data.coverCrouch ?? 0),
        ['approach', 'shelter', 'peek', 'fire'].indexOf(String(e.data.coverPhase))]),
      shots: [...world.bulletsList, ...world.enemyBulletsList].map(b => {
        const { point } = b.data.flight as { point: Vec2 };
        return [b.id, point.x, point.y];
      }),
      loot: world.pickupsList.map(p => [p.id, p.pos.x, p.pos.y]),
    });
  }
  return { seed, path, pick, steps: step, frames };
}

const runs = [run(2, 'immobile', false), run(2, 'balayage', false), run(2, 'offensif', false),
  run(5, 'offensif', true), run(9, 'abri', false), run(14, 'balayage', true)];
writeFileSync(process.argv[2], JSON.stringify({ units, runs }));
for (const r of runs) {
  const last = r.frames.at(-1) as { phase: string; kills: number; cover: unknown[]; foes: number[][] };
  const phases = new Set((r.frames as { foes: number[][] }[]).flatMap(f => f.foes.map(e => e[6])));
  console.log(r.seed, r.path, r.steps, last.phase, 'kills', last.kills, 'caisses', last.cover.length, 'phases', [...phases].join());
}
