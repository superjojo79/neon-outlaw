import { copyFile, mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { spawn } from 'node:child_process';
import { chromium } from '@playwright/test';
import { createServer } from 'vite';

const FPS = 30;
const DURATION = 6;
const COUNT = FPS * DURATION;
const CROP = 300;
const names = ['Vesper', 'Bandit', 'Sniper', 'Marshal'];
const types = ['vesper', 'bandit', 'sniper', 'marshal'];
const phaseNames = ['Repos', 'Accélération', 'Demi-tour', 'Arrêt', 'Tir', 'Recul'];

const server = await createServer({ server: { host: '127.0.0.1', port: 5194 } });
let browser;
const temp = await mkdtemp(join(tmpdir(), 'neon-movement-'));
const run = (exe, args) => new Promise((resolve, reject) => {
  const child = spawn(exe, args, {
    stdio: ['ignore', 'ignore', 'inherit'], windowsHide: true, timeout: 90_000,
  });
  child.once('error', reject);
  child.once('exit', code => code === 0 ? resolve() : reject(new Error(`${exe} exited with ${code}`)));
});

try {
  await server.listen();
  browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto(server.resolvedUrls.local[0]);
  await page.waitForLoadState('networkidle');
  const captures = await page.evaluate(async ({ types, names, phases, count, fps, crop }) => {
    const { Scene } = await import('/src/render/canvas.ts');
    const { World } = await import('/src/core/world.ts');
    const { getLevel } = await import('/src/game/levels.ts');
    const { roads } = await import('/src/render/road.ts');
    const sequences = types.map(type => {
      const enemyType = type === 'vesper' ? 'bandit' : type;
      const world = new World({ ...getLevel(0), cover: [], enemyTypes: [enemyType], openingEnemyTypes: [enemyType], boss: false }, 22);
      if (type === 'vesper') world.equip('revolver', {});
      else world.spawnEnemy();
      const actor = type === 'vesper' ? world.heroEntity : world.enemiesList[0];

      actor.pos = { x: 132, y: type === 'vesper' ? 610 : 353 };
      const scene = new Scene(); scene.shakeEnabled = false;
      const canvas = document.createElement('canvas'); canvas.width = 800; canvas.height = 1400;
      const ctx = canvas.getContext('2d'); ctx.scale(2, 2);
      return { world, actor, scene, canvas, ctx };
    });
    const video = document.createElement('canvas');
    video.width = 800; video.height = 874;
    const vg = video.getContext('2d');
    const clips = [];
    const phaseFrames = [6, 39, 68, 109, 150, 152];
    const sheet = document.createElement('canvas');
    sheet.width = crop * 6 + 150;
    sheet.height = crop * 4 + 80;
    const g = sheet.getContext('2d');
    g.fillStyle = '#171122'; g.fillRect(0, 0, sheet.width, sheet.height);
    g.fillStyle = '#ffc287'; g.font = 'bold 22px sans-serif'; g.fillText('0.14.0 / Mouvement et recul', 16, 30);
    phases.forEach((name, i) => g.fillText(name, 150 + i * crop, 66));
    names.forEach((name, row) => {
      g.fillStyle = row ? '#ffc287' : '#76ffd8';
      g.fillText(name, 12, 88 + row * crop + crop / 2);
    });
    for (let frame = 0; frame < count; frame++) {
      const t = frame / fps;
      const dt = 1 / fps;
      const col = phaseFrames.indexOf(frame);
      vg.fillStyle = '#171122'; vg.fillRect(0, 0, 800, 874);
      vg.font = 'bold 25px sans-serif'; vg.fillStyle = '#ffc287'; vg.fillText('NEON OUTLAW    /    0.14.0', 22, 43);
      vg.fillStyle = '#76ffd8'; vg.fillText(phases[t < .5 ? 0 : t < 2 ? 1 : t < 3.5 ? 2 : t < 5 ? 3 : frame === 150 ? 4 : 5], 588, 43);
      for (const [row, q] of sequences.entries()) {
        const a = q.actor;
        const u = Math.min(1, Math.max(0, (t - .5) / 3));
        const x = 132 + 136 * Math.sin(Math.PI * u) ** 2;
        a.vel.x = (x - a.pos.x) / dt;
        a.pos.x = x;
        a.data.age = t;
        q.world.state.time = 2 + t;
        const shots = row ? q.world.enemyBulletsList : q.world.bulletsList;
        for (const shot of shots) q.world.advanceBullet(shot, dt);
        const warning = row === 2 ? .9 : row === 3 ? .45 : .2;
        if (row && t >= 5 - warning && t < 5) {
          a.data.telegraph = 5 - t;
          if (row === 2) {
            a.data.aimPoint = roads[0].project(q.world.heroEntity.pos);
            a.data.aimAngle = .18;
          }
        }
        if (frame === 150) {
          a.data.telegraph = 0;
          a.data.aimAngle = .18;
          if (row) q.world.fireEnemy(a);
          else q.world.fireHero();
        }
        const raw = { ...q.world.state, entities: [a, ...shots], events: [] };
        const projected = roads[0].frame(raw);
        q.scene.ingest(projected); q.scene.render(q.ctx, projected, 0);
        const actor = projected.entities.find(entity => entity.id === a.id);
        const sx = actor.pos.x * 2, sy = actor.pos.y * 2;
        const size = [256, 186, 186, 258][row];
        const left = 5 + row % 2 * 398;
        const top = 70 + Math.floor(row / 2) * 400;
        vg.drawImage(q.canvas, sx - size / 2, sy - size / 2, size, size, left, top, 392, 392);
        vg.fillStyle = '#171122d9'; vg.fillRect(left, top, 116, 35);
        vg.font = 'bold 20px sans-serif'; vg.fillStyle = row ? '#ffc287' : '#76ffd8';
        vg.fillText(names[row], left + 10, top + 25);
        if (col >= 0) g.drawImage(q.canvas, sx - size / 2, sy - size / 2, size, size,
          150 + col * crop, 80 + row * crop, crop - 2, crop - 2);
      }
      clips.push(video.toDataURL('image/jpeg', .94));
    }
    return { clips, sheet: sheet.toDataURL() };
  }, { types, names, phases: phaseNames, count: COUNT, fps: FPS, crop: CROP });

  await mkdir('reports', { recursive: true });
  for (let i = 0; i < captures.clips.length; i++) {
    await writeFile(join(temp, `frame${String(i).padStart(3, '0')}.jpg`), Buffer.from(captures.clips[i].split(',')[1], 'base64'));
  }
  const videoFile = join(temp, 'movement.mp4');
  await run('ffmpeg', ['-y', '-hide_banner', '-loglevel', 'error', '-threads', '1', '-framerate', String(FPS), '-i', join(temp, 'frame%03d.jpg'), '-t', String(DURATION), '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '18', '-movflags', '+faststart', '-pix_fmt', 'yuv420p', videoFile]);
  await copyFile(videoFile, 'reports/movement.mp4');
  await writeFile('reports/movement.png', Buffer.from(captures.sheet.split(',')[1], 'base64'));
  console.log('Created reports/movement.png and reports/movement.mp4 (6 s, 800x874, 30 fps).');
} finally {
  try {
    await browser?.close();
  } finally {
    try { await server.close(); }
    finally { await rm(temp, { recursive: true, force: true }); }
  }
}
