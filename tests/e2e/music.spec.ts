import { expect, test } from '@playwright/test';

test('la bande-son embarquée démarre hors ligne et respecte le réglage musique', async ({ page, context }) => {
  await page.goto('/');
  // Capturer uniquement le lecteur créé après le premier geste.
  await page.evaluate(() => {
    window.Audio = class extends Audio {
      constructor(url?: string) {
        super(url);
        this.id = 'test-track';
        document.body.append(this);
      }
    };
  });
  await page.getByRole('button', { name: 'Nouvelle partie' }).click();
  const track = page.locator('#test-track');
  await expect.poll(() => track.evaluate(el => (el as HTMLAudioElement).currentTime)).toBeGreaterThan(0);
  await context.setOffline(true);
  await page.locator('#story-btn').click();
  await page.locator('#pause-btn').click();
  await page.locator('#pause [data-action="music"]').click();
  await expect(track).toHaveJSProperty('paused', true);
  await page.locator('#pause [data-action="music"]').click();
  await expect(track).toHaveJSProperty('paused', false);
});
