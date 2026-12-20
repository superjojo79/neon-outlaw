import { expect, test } from '@playwright/test';

test('six illustrated chapters, combat and ending remain accessible with reduced motion', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.setViewportSize({ width: 320, height: 568 });
  await page.goto('/');
  await page.locator('#start-btn').click();
  const tiles = new Set<string>();
  for (let level = 0; level < 6; level++) {
    await expect(page.locator('#story-overlay')).toBeVisible();
    await expect(page.locator('#story-act')).toContainText('Niveau ' + (level + 1));
    await expect(page.locator('#story-btn')).toBeInViewport({ ratio: 1 });
    tiles.add(await page.locator('#chapter').evaluate(async node => {
      const style = getComputedStyle(node);
      const art = new Image();
      art.src = style.backgroundImage.slice(5, -2);
      await art.decode();
      return style.backgroundPosition;
    }));
    await page.locator('#story-btn').click();
    await expect(page.locator('#hud')).toBeVisible();
    await page.evaluate(() => {
      const game = window.__NEON_OUTLAW__!.game;
      game.currentWorld!.state.phase = 'levelComplete';
      game.update(1 / 60);
    });
    await page.locator('#next-level-btn').click();
  }
  expect(tiles.size).toBe(6);
  await expect(page.locator('#victory')).toBeVisible();
  expect(errors).toEqual([]);
});
