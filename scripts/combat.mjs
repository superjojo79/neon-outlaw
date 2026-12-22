import { mkdir, writeFile } from 'node:fs/promises';
import { chromium } from '@playwright/test';
import { createServer } from 'vite';

// Fixed camera, controlled lateral movement, no collisions or camera shake.
// This isolates the sprite, the muzzle and the first frames of flight.
const server = await createServer({ server: { host: '127.0.0.1', port: 5193 } });
let browser;
try {
  await server.listen();
  browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto(server.resolvedUrls.local[0]);
  await page.waitForLoadState('networkidle');
  const result = await page.evaluate(async () => {
    const { Scene } = await import('/src/render/canvas.ts');
    const { World } = await import('/src/core/world.ts');
    const { getLevel } = await import('/src/game/levels.ts');
    const { roads } = await import('/src/render/road.ts');
    const sheet = document.createElement('canvas');
    const frames = [-6, 0, 1, 3, 5, 8, 12, 17];
    const names = ['Revolver', 'Double', 'Pompe', 'Carabine', 'Bandit', 'Robot', 'Drone', 'Enforcer',
      'Sniper', 'Cavalier', 'Marshal', 'Baron I', 'Baron II', 'Baron III'];
    const types = ['revolver', 'dual', 'shotgun', 'carbine', 'bandit', 'robot', 'drone', 'enforcer',
      'sniper', 'rider', 'marshal', 'boss', 'boss', 'boss'];
    const cell = 224;
    sheet.width = 160 + frames.length * cell;
    sheet.height = 54 + names.length * cell;
    const g = sheet.getContext('2d');
    g.fillStyle = '#171122';
    g.fillRect(0, 0, sheet.width, sheet.height);
    g.font = 'bold 22px sans-serif';
    g.fillStyle = '#ffc287';
    g.fillText('0.13.0', 18, 35);
    frames.forEach((frame, i) => g.fillText(frame ? Math.round(frame * 1000 / 60) + ' ms' : 'Départ', 212 + i * cell, 35));
    const canvas = document.createElement('canvas');
    canvas.width = 800;
    canvas.height = 1400;
    const ctx = canvas.getContext('2d');
    ctx.scale(2, 2);
    let count = 0, error = 0;
    for (const [row, type] of types.entries()) {
      const scene = new Scene();
      scene.shakeEnabled = false;
      const hero = row < 4;
      const boss = type === 'boss';
      const w = new World({ ...getLevel(0), cover: [], enemyTypes: [type], openingEnemyTypes: [type], boss: false }, 22);
      if (hero) w.equip(type, {});
      else w.spawnEnemy();
      const actor = hero ? w.heroEntity : w.enemiesList[0];
      if (!hero) {
        actor.kind = boss ? 'boss' : 'enemy';
        actor.enemyType = type;
        actor.data.phase = boss ? row - 10 : 1;
        actor.data.aimAngle = -.18;
      }
      const road = roads[0];
      const focus = road.project({ x: 200, y: hero ? 610 : 353 });
      const y = 54 + row * cell;
      g.fillStyle = hero ? '#82f1d7' : '#ffc287';
      g.fillText(names[row], 12, y + 116);
      for (let frame = -15; frame <= 17; frame++) {
        w.state.time = 2 + frame / 60;
        actor.data.age = w.state.time;
        actor.pos = { x: 200 + frame * (row % 2 ? -1 : 1) * (hero ? 2 : 1.1), y: hero ? 610 : 353 };
        actor.vel.x = (row % 2 ? -1 : 1) * (hero ? 120 : 66);
        if (!frame) hero ? w.fireHero() : w.fireEnemy(actor);
        const shots = hero ? w.bulletsList : w.enemyBulletsList;
        if (frame > 0) for (const shot of shots) w.advanceBullet(shot, 1 / 60);
        w.state.entities = [actor, ...shots];
        const state = road.frame(w.state);
        for (const shot of state.entities.filter(e => e.kind.endsWith('ullet'))) {
          const ray = shot.data.flight;
          error = Math.max(error, Math.hypot(shot.pos.x - ray.origin.x - ray.velocity.x * frame / 60,
            shot.pos.y - ray.origin.y - ray.velocity.y * frame / 60));
          count++;
        }
        scene.ingest(state);
        scene.render(ctx, state, 0);
        const col = frames.indexOf(frame);
        if (col >= 0) {
          const size = boss ? 330 : row === 10 ? 270 : 220;
          g.drawImage(canvas, focus.x * 2 - size / 2, focus.y * 2 - size / 2 - (hero ? 23 : 0),
            size, size, 160 + col * cell, y, cell - 2, cell - 2);
        }
      }
    }
    return { data: sheet.toDataURL(), count, error };
  });
  await mkdir('reports', { recursive: true });
  await writeFile('reports/combat.png', Buffer.from(result.data.split(',')[1], 'base64'));
  console.log(result.count, 'positions, écart maximal en pixels', result.error);
  if (result.count !== 666 || !(result.error < 1e-6)) throw new Error('Contrôle des tirs en échec');
} finally {
  try {
    await browser?.close();
  } finally {
    await server.close();
  }
}
