import { expect, test } from '@playwright/test';

test('la bande-son embarquée démarre hors ligne et respecte le réglage musique', async ({ page, context }) => {
  await page.goto('/');
  // Capturer uniquement le lecteur créé après le premier geste.
  await page.evaluate(() => {
    window.Audio = class extends Audio {
      constructor(url?: string) {
        super(url);
        this.className = 'test-track';
        document.body.append(this);
      }
    };
  });
  await page.getByRole('button', { name: 'Nouvelle partie' }).click();
  const track = page.locator('.test-track').first();
  await expect.poll(() => track.evaluate(el => (el as HTMLAudioElement).currentTime)).toBeGreaterThan(0);
  await context.setOffline(true);
  await page.locator('#story-btn').click();
  const liveEnemy = () => page.evaluate(() => window.__NEON_OUTLAW__?.game.currentWorld?.enemiesList.some(e => e.pos.y > 0) ?? false);
  await expect.poll(liveEnemy).toBe(true);
  await page.evaluate(() => {
    const enemy = window.__NEON_OUTLAW__!.game.currentWorld!.enemiesList.find(e => e.pos.y > 0)!;
    Object.assign(enemy, { kind: 'boss', enemyType: 'boss', hp: 10000, maxHp: 10000 });
  });
  const gains = () => page.evaluate(() => {
    const audio = window.__NEON_OUTLAW__!.audio as unknown as { tracks: { gain: GainNode }[] };
    return audio.tracks.map(track => track.gain.gain.value);
  });
  await expect.poll(async () => (await gains())[2]).toBeGreaterThan(.8);
  expect((await gains())[0]).toBeLessThan(.2);
  await page.locator('#pause-btn').click();
  await expect.poll(async () => (await gains())[0]).toBeGreaterThan(.8);
  await page.locator('#pause [data-action="music"]').click();
  await expect(track).toHaveJSProperty('paused', true);
  await page.locator('#pause [data-action="music"]').click();
  await expect(track).toHaveJSProperty('paused', false);
});

test('les effets suivent le côté du tir et respectent le réglage sonore', async ({ page }) => {
  await page.goto('/');
  await page.locator('#start-btn').click();
  await expect.poll(() => page.evaluate(() => {
    const audio = window.__NEON_OUTLAW__!.audio as unknown as { context: AudioContext };
    return audio.context?.state;
  })).toBe('running');
  const result = await page.evaluate(() => {
    const audio = window.__NEON_OUTLAW__!.audio;
    const mixer = audio as unknown as { lanes: Map<number, StereoPannerNode> };
    audio.toggleEffects();
    audio.combat('metal', 10);
    const muted = mixer.lanes.size;
    audio.toggleEffects();
    audio.combat('wood', 10);
    audio.combat('enemy', 390);
    return { muted, pan: [...mixer.lanes.values()].map(lane => lane.pan.value) };
  });
  expect(result.muted).toBe(0);
  expect(result.pan[0]).toBeLessThan(0);
  expect(result.pan[1]).toBeGreaterThan(0);
});
