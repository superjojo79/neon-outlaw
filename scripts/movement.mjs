import { copyFile, mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { spawn } from 'node:child_process';
import { chromium } from '@playwright/test';
import { createServer } from 'vite';

const fps = 30;
const reports = 'reports';
const version = '0.15.0';
const temp = await mkdtemp(join(tmpdir(), 'neon-movement-'));
let server;
let browser;

function run(exe, args) {
  return new Promise((resolve, reject) => {
    const child = spawn(exe, args, {
      stdio: ['ignore', 'ignore', 'inherit'], windowsHide: true, timeout: 90_000,
    });
    child.once('error', reject);
    child.once('exit', code => code === 0 ? resolve() : reject(new Error(`${exe} exited with ${code}`)));
  });
}

try {
  server = await createServer({ server: { host: '127.0.0.1', port: 5194, strictPort: true } });
  await server.listen();
  browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto(server.resolvedUrls.local[0]);
  const captures = await page.evaluate(async ({ fps, version }) => {
    const { Scene } = await import('/src/render/canvas.ts');
    const { World } = await import('/src/core/world.ts');
    const { getLevel } = await import('/src/game/levels.ts');
    const { roads } = await import('/src/render/road.ts');
    const road = roads[0];

    function surface(width, height) {
      const canvas = document.createElement('canvas');
      canvas.width = width;
      canvas.height = height;
      return canvas.getContext('2d');
    }

    function scenario(type, side) {
      const world = new World({
        ...getLevel(0), boss: false, totalEnemies: 1, spawnRate: 0.001,
        cover: type ? [{ x: 200, y: 460, coverType: 'crate' }] : [],
        openingEnemyTypes: type ? [type] : [],
      }, 22);
      world.heroEntity.pos = { x: type ? 200 - side * 48 : 145, y: 600 };
      world.heroEntity.fireRate = 0;
      const scene = new Scene();
      scene.shakeEnabled = false;
      const ctx = surface(800, 1400);
      ctx.scale(2, 2);
      let actor = world.heroEntity;
      if (type) {
        world.spawnEnemy();
        world.state.enemiesToSpawn = 0;
        actor = world.enemiesList[0];
        actor.pos = { x: 200, y: 362 };
        actor.data.fireIn = 8;
      }
      return { world, scene, ctx, actor, side, type, snapshots: new Map() };
    }

    function draw(q, motion) {
      for (let i = 0; i < 2; i++) {
        const dt = 1 / (fps * 2);
        if (motion) q.world.moveHero(motion.dx * dt, motion.dy * dt);
        q.world.update(dt);
      }
      const state = road.frame(q.world.state);
      q.scene.ingest(state);
      q.scene.render(q.ctx, state, 0);
    }

    function crop(target, q, x, y, w, h) {
      const point = q.type ? road.project({ x: 200 + q.side * 16, y: 418 }) : road.project(q.actor.pos);
      const size = q.type ? 300 : 280;
      target.drawImage(q.ctx.canvas, point.x * 2 - size / 2, point.y * 2 - size / 2,
        size, size, x, y, w, h);
    }

    function label(ctx, value, x, y, size = 20) {
      ctx.font = `bold ${size}px sans-serif`;
      ctx.fillStyle = '#ffc287';
      ctx.fillText(value, x, y);
    }

    function clear(ctx) {
      ctx.fillStyle = '#171122';
      ctx.fillRect(0, 0, ctx.canvas.width, ctx.canvas.height);
    }

    const movement = [
      { name: 'Repos', dx: 0, dy: 0, frames: 14, sample: 10 },
      { name: 'Marche droite', dx: 63, dy: 0, frames: 25, sample: 17 },
      { name: 'Course droite', dx: 260, dy: 0, frames: 14, sample: 10 },
      { name: 'Demi-tour', dx: -260, dy: 0, frames: 15, sample: 3 },
      { name: 'Course gauche', dx: -260, dy: 0, frames: 9, sample: 6 },
      { name: 'Marche diagonale', dx: -50, dy: -45, frames: 28, sample: 16 },
      { name: 'Course diagonale', dx: 176, dy: 176, frames: 15, sample: 10 },
      { name: 'Arrêt', dx: 0, dy: 0, frames: 30, sample: 9 },
    ];
    const coverPhases = [
      ['approach', 'Approche'], ['shelter', 'À couvert'], ['peek', 'Sortie basse'],
      ['fire', 'Redressement'], ['shot', 'Tir'],
    ];
    const cell = 222;
    const movementSheet = surface(cell * 4, 54 + 2 * (cell + 30));
    const coverSheet = surface(cell * 5 + 142, 60 + cell * 6);
    const video = surface(960, 680);
    const clips = [];
    const movementScene = scenario();
    clear(movementSheet);
    label(movementSheet, `NEON OUTLAW ${version}  /  Déplacements de Vesper`, 14, 33, 24);

    for (const [index, motion] of movement.entries()) {
      for (let frame = 0; frame < motion.frames; frame++) {
        draw(movementScene, motion);
        clear(video);
        label(video, `NEON OUTLAW ${version}    /    Vesper · ${motion.name}`, 20, 32, 24);
        video.drawImage(movementScene.ctx.canvas, 0, 0, 800, 1400, 22, 56, 346, 606);
        crop(video, movementScene, 383, 78, 550, 550);
        clips.push(video.canvas.toDataURL('image/jpeg', .91));
        if (frame === motion.sample) {
          const x = index % 4 * cell;
          const y = 52 + Math.floor(index / 4) * (cell + 30);
          label(movementSheet, motion.name, x + 7, y + 22);
          crop(movementSheet, movementScene, x, y + 28, cell - 2, cell - 2);
        }
      }
    }

    const covers = ['bandit', 'robot', 'enforcer'].flatMap(type => [-1, 1].map(side => scenario(type, side)));
    const coverLabel = q => `${q.type[0].toUpperCase()}${q.type.slice(1)} ${q.side < 0 ? '←' : '→'}`;
    const phaseLabels = new Map(coverPhases);
    for (let frame = 0; frame < fps * 5; frame++) {
      clear(video);
      label(video, `NEON OUTLAW ${version}    /    Mise à couvert`, 20, 32, 24);
      for (const [row, q] of covers.entries()) {
        draw(q);
        const phase = q.actor.data.coverPhase;
        if (phase && q.actor.data.coverSide !== q.side) throw new Error(`Wrong cover side: ${coverLabel(q)}`);
        const shot = phase === 'fire' && q.world.enemyBulletsList.length > 0;
        const key = shot ? 'shot' : phase;
        if (phase === 'shelter' || (phase === 'peek' && q.actor.data.coverCrouch > .8) || (key && !q.snapshots.has(key))) {
          const still = surface(cell - 2, cell - 2);
          crop(still, q, 0, 0, cell - 2, cell - 2);
          q.snapshots.set(key, still.canvas);
        }
        const x = 14 + row % 3 * 315;
        const y = 48 + Math.floor(row / 3) * 315;
        crop(video, q, x, y, 309, 309);
        video.fillStyle = '#171122e8';
        video.fillRect(x, y, 309, 31);
        label(video, `${coverLabel(q)}  ·  ${phaseLabels.get(key) ?? 'Avance'}`, x + 8, y + 22);
      }
      clips.push(video.canvas.toDataURL('image/jpeg', .91));
    }

    clear(coverSheet);
    label(coverSheet, `NEON OUTLAW ${version}  /  Mise à couvert`, 14, 27, 24);
    for (const [col, [phase, title]] of coverPhases.entries()) {
      label(coverSheet, title, 142 + col * cell + 7, 53);
      for (const [row, q] of covers.entries()) {
        const y = 60 + row * cell;
        if (col === 0) label(coverSheet, coverLabel(q), 9, y + cell / 2);
        const still = q.snapshots.get(phase);
        if (!still) throw new Error(`Missing ${phase} frame: ${coverLabel(q)}`);
        coverSheet.drawImage(still, 142 + col * cell, y);
      }
    }

    return {
      clips,
      movement: movementSheet.canvas.toDataURL(),
      cover: coverSheet.canvas.toDataURL(),
    };
  }, { fps, version });

  await mkdir(reports, { recursive: true });
  const image = url => Buffer.from(url.split(',')[1], 'base64');
  for (const [i, frame] of captures.clips.entries()) {
    await writeFile(join(temp, `frame${String(i).padStart(3, '0')}.jpg`), image(frame));
  }
  const videoFile = join(temp, 'movement.mp4');
  await run('ffmpeg', ['-y', '-hide_banner', '-loglevel', 'error', '-threads', '1',
    '-framerate', String(fps), '-i', join(temp, 'frame%03d.jpg'), '-c:v', 'libx264',
    '-preset', 'veryfast', '-crf', '18', '-movflags', '+faststart', '-pix_fmt', 'yuv420p', videoFile]);
  await copyFile(videoFile, join(reports, `movement-${version}.mp4`));
  await writeFile(join(reports, `movement-${version}.png`), image(captures.movement));
  await writeFile(join(reports, `cover-${version}.png`), image(captures.cover));
  console.log(`Captured ${captures.clips.length} frames and two contact sheets in ${reports}.`);
} finally {
  try {
    await browser?.close();
  } finally {
    try { await server?.close(); }
    finally { await rm(temp, { recursive: true, force: true }); }
  }
}
