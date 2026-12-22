import { expect, test, type Page } from '@playwright/test';
import { fitViewport } from '../../src/core/viewport';
import { roads } from '../../src/render/road';

const LEFT = { x: 70, y: 420 };
const RIGHT = { x: 330, y: 420 };

/** Two sturdy, motionless enemies on either side of the road. */
async function start(page: Page): Promise<void> {
  await page.getByRole('button', { name: 'Nouvelle partie' }).click();
  await page.getByRole('button', { name: 'Entrer en jeu' }).click();
  await page.evaluate((positions) => {
    const world = window.__NEON_OUTLAW__!.game.currentWorld!;
    world.state.enemiesToSpawn = 0;
    positions.forEach((pos, i) => world.enemiesList.push({
      id: 9001 + i, kind: 'enemy', pos, vel: { x: 0, y: 0 }, radius: 16, hp: 1e6, maxHp: 1e6,
      enemyType: 'bandit', speed: 0, score: 1, xp: 1, data: { fireIn: 1e6 },
    }));
  }, [LEFT, RIGHT]);
}

const state = (page: Page) => page.evaluate(() => {
  const world = window.__NEON_OUTLAW__!.game.currentWorld!;
  return { target: world.state.targetId, heroX: world.heroEntity.pos.x,
    hurt: world.enemiesList.filter((e) => e.hp < e.maxHp).map((e) => e.id) };
});

async function locate(page: Page, pos: { x: number; y: number }): Promise<{ x: number; y: number }> {
  const box = (await page.locator('canvas').boundingBox())!;
  const point = roads[0].project(pos);
  const scale = box.width / 400;
  return { x: box.x + point.x * scale, y: box.y + (point.y - fitViewport(box.width, box.height).top) * scale };
}

test('toucher un ennemi le cible, le toucher encore le libère', async ({ page, isMobile }) => {
  await page.goto('/');
  await start(page);
  await expect(page.locator('#aim-stick')).toBeHidden();
  const point = await locate(page, LEFT);
  const tap = () => isMobile ? page.touchscreen.tap(point.x, point.y) : page.mouse.click(point.x, point.y);
  await tap();
  await expect.poll(async () => (await state(page)).target).toBe(9001);
  await expect.poll(async () => (await state(page)).hurt).toEqual([9001]);
  await tap();
  await expect.poll(async () => (await state(page)).target).toBeUndefined();
});

test('un second doigt cible pendant le déplacement', async ({ page, context, isMobile }) => {
  test.skip(!isMobile, 'Multipoint');
  await page.goto('/');
  await start(page);
  const session = await context.newCDPSession(page);
  const enemy = { ...await locate(page, RIGHT), id: 2 };
  const thumb = { x: 90, y: 600, id: 1 };
  const send = (type: 'touchStart' | 'touchMove' | 'touchEnd', touchPoints: { x: number; y: number; id: number }[]) =>
    session.send('Input.dispatchTouchEvent', { type, touchPoints });
  const before = (await state(page)).heroX;
  await send('touchStart', [thumb]);
  await send('touchMove', [{ ...thumb, x: 140 }]);
  await send('touchStart', [{ ...thumb, x: 140 }, enemy]);
  // Chromium lifts the listed finger, the thumb stays down.
  await send('touchEnd', [enemy]);
  await expect.poll(async () => (await state(page)).target).toBe(9002);
  await expect.poll(async () => (await state(page)).heroX).toBeGreaterThan(before + 20);
  await send('touchEnd', []);
});

test('le joystick choisit la cible sans déplacer Vesper et le réglage persiste', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('button', { name: 'Visée : toucher' }).click();
  await page.reload();
  await expect(page.locator('#menu').getByRole('button', { name: 'Visée : joystick' })).toBeVisible();
  await start(page);
  const box = (await page.locator('#aim-stick').boundingBox())!;
  const center = { x: box.x + box.width / 2, y: box.y + box.height / 2 };
  const before = (await state(page)).heroX;
  await page.mouse.move(center.x, center.y);
  await page.mouse.down();
  await page.mouse.move(center.x - 30, center.y - 45, { steps: 3 });
  await expect.poll(async () => (await state(page)).target).toBe(9001);
  await page.mouse.move(center.x + 30, center.y - 45, { steps: 3 });
  await expect.poll(async () => (await state(page)).target).toBe(9002);
  await page.mouse.up();
  await expect.poll(async () => (await state(page)).hurt).toContain(9002);
  const after = await state(page);
  expect(after.target).toBe(9002);
  expect(after.heroX).toBe(before);
});
