import { expect, test } from '@playwright/test';

test('illustrated combat uses local sprites and remembers vibration settings', async ({ page }) => {
  await page.addInitScript(() => {
    const draw = CanvasRenderingContext2D.prototype.drawImage;
    CanvasRenderingContext2D.prototype.drawImage = function (this: CanvasRenderingContext2D, ...args: Parameters<typeof draw>) {
      const [source] = args;
      if (this.canvas.id === 'game' && source instanceof HTMLCanvasElement && source.width === 960) {
        this.canvas.dataset.illustrated = 'true';
      }
      Reflect.apply(draw, this, args);
    } as typeof draw;
  });
  await page.goto('/');
  const vibration = page.locator('#menu [data-action=haptics]');
  await expect(vibration).toHaveAttribute('aria-pressed', 'false');
  await vibration.click();
  await page.reload();
  await expect(vibration).toHaveAttribute('aria-pressed', 'true');
  await page.locator('#start-btn').click();
  await page.locator('#story-btn').click();
  await expect(page.locator('#game')).toHaveAttribute('data-illustrated', 'true');
  await page.locator('#pause-btn').click();
  const toggle = page.locator('#pause [data-action=haptics]');
  await expect(toggle).toHaveAttribute('aria-pressed', 'true');
  await toggle.click();
  await expect(toggle).toHaveAttribute('aria-pressed', 'false');
});

test('combat still renders when a sprite canvas cannot be allocated', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.addInitScript(() => {
    const getContext = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (this: HTMLCanvasElement, ...args: Parameters<typeof getContext>) {
      if (this.width === 960 && this.height === 960 && !this.id) {
        document.documentElement.dataset.refused = 'true';
        return null;
      }
      return Reflect.apply(getContext, this, args);
    } as typeof getContext;
  });
  await page.goto('/');
  await page.locator('#start-btn').click();
  await page.locator('#story-btn').click();
  await expect(page.locator('html')).toHaveAttribute('data-refused', 'true');
  await expect.poll(() => page.evaluate(() => window.__NEON_OUTLAW__!.game.currentWorld?.state.time ?? 0)).toBeGreaterThan(.3);
  expect(errors).toEqual([]);
});

test('les personnages restent jouables quand la lecture des pixels est refusée', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.addInitScript(() => {
    const read = CanvasRenderingContext2D.prototype.getImageData;
    CanvasRenderingContext2D.prototype.getImageData = function (this: CanvasRenderingContext2D, ...args: Parameters<typeof read>) {
      if (this.canvas.width === 960 && !this.canvas.id) {
        document.documentElement.dataset.readDenied = 'true';
        throw new DOMException('Pixel readback unavailable', 'SecurityError');
      }
      return Reflect.apply(read, this, args);
    };
  });
  await page.goto('/');
  await page.locator('#start-btn').click();
  await page.locator('#story-btn').click();
  await expect(page.locator('html')).toHaveAttribute('data-read-denied', 'true');
  await expect.poll(() => page.evaluate(() => window.__NEON_OUTLAW__!.game.currentWorld?.state.time ?? 0)).toBeGreaterThan(.3);
  await page.locator('#pause-btn').click();
  await expect(page.locator('#pause')).toBeVisible();
  expect(errors).toEqual([]);
});

test('la perte du contexte des têtes restaure le rendu de secours', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.addInitScript(() => {
    const draw = CanvasRenderingContext2D.prototype.drawImage;
    let lost: HTMLCanvasElement | undefined;
    CanvasRenderingContext2D.prototype.drawImage = function (this: CanvasRenderingContext2D, ...args: Parameters<typeof draw>) {
      const [source] = args;
      if (this.canvas.id === 'game' && source instanceof HTMLCanvasElement &&
          (source === lost || (!lost && source.width > 2000 && source.height < 80))) {
        const state = this.canvas.dataset;
        state.headFrames = String(Number(state.headFrames ?? '0') + 1);
        if (!lost) {
          lost = source;
          source.dispatchEvent(new Event('contextlost'));
        }
      }
      Reflect.apply(draw, this, args);
    } as typeof draw;
  });
  await page.goto('/');
  await page.locator('#start-btn').click();
  await page.locator('#story-btn').click();
  await expect(page.locator('#game')).toHaveAttribute('data-head-frames', '1');
  await expect.poll(() => page.evaluate(() => window.__NEON_OUTLAW__!.game.currentWorld?.state.time ?? 0)).toBeGreaterThan(.3);
  await expect(page.locator('#game')).toHaveAttribute('data-head-frames', '1');
  expect(errors).toEqual([]);
});
