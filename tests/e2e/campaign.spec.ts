import { fitViewport } from '../../src/core/viewport';
import { roads } from '../../src/render/road';
import { expect, test, type Page } from '@playwright/test';

async function start(page: Page): Promise<void> {
  await page.goto('/');
  await page.getByRole('button', { name: 'Nouvelle partie' }).click();
  await page.getByRole('button', { name: 'Entrer en jeu' }).click();
  await expect(page.getByRole('progressbar', { name: 'Santé de Vesper' })).toBeVisible();
}

function heroX(page: Page): Promise<number> {
  return page.evaluate(() => window.__NEON_OUTLAW__!.game.currentWorld!.heroEntity.pos.x);
}

test('relative drag, automatic fire and impulse in an offline round', async ({ context, page, isMobile }) => {
  await start(page);
  await context.setOffline(true);
  const x = await heroX(page);
  const rect = (await page.locator('canvas').boundingBox())!;
  const startX = rect.x + rect.width * .15;
  const startY = rect.y + rect.height * .6;
  const drag = rect.width * .16;

  if (isMobile) {
    const session = await context.newCDPSession(page);
    const touch = (type: 'touchStart' | 'touchMove' | 'touchEnd', offset = 0) => (
      session.send('Input.dispatchTouchEvent', {
        type,
        touchPoints: type === 'touchEnd' ? [] : [{ x: startX + offset, y: startY }],
      })
    );
    await touch('touchStart');
    expect(await heroX(page)).toBeCloseTo(x, 1);
    await touch('touchMove', drag);
    await expect.poll(() => heroX(page)).toBeGreaterThan(x + 30);
    await touch('touchEnd');
    await session.detach();
  } else {
    await page.mouse.move(startX, startY);
    await page.mouse.down();
    expect(await heroX(page)).toBeCloseTo(x, 1);
    await page.mouse.move(startX + drag, startY, { steps: 4 });
    await expect.poll(() => heroX(page)).toBeGreaterThan(x + 30);
    await page.mouse.up();
  }
  await expect.poll(() => page.evaluate(() => window.__NEON_OUTLAW__!.game.currentWorld!.state.entities.some((e) => e.kind === 'bullet'))).toBe(true);
  const special = page.getByRole('button', { name: 'Impulsion', exact: false });
  await special.click();
  await expect(special).toBeDisabled();
  await expect(special).toContainText('s');
});

test('instructions, pause and persistent audio preferences', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('button', { name: 'Commandes' }).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await page.getByRole('button', { name: 'Compris' }).click();
  await expect(page.getByRole('dialog')).toBeHidden();
  await page.getByRole('button', { name: 'Effets' }).click();
  await page.getByRole('button', { name: 'Musique' }).click();
  await page.reload();
  await expect(page.getByRole('button', { name: 'Effets' })).toHaveAttribute('aria-pressed', 'false');
  await expect(page.getByRole('button', { name: 'Musique' })).toHaveAttribute('aria-pressed', 'false');
  await page.getByRole('button', { name: 'Nouvelle partie' }).click();
  await page.getByRole('button', { name: 'Entrer en jeu' }).click();
  await page.getByRole('button', { name: 'Mettre en pause' }).click();
  await expect(page.getByRole('heading', { name: 'En pause' })).toBeVisible();
  const elapsed = () => page.evaluate(() => window.__NEON_OUTLAW__!.game.currentWorld!.state.time);
  const paused = await elapsed();
  await page.evaluate(() => new Promise(requestAnimationFrame));
  expect(await elapsed()).toBe(paused);
  await page.getByRole('button', { name: 'Reprendre', exact: true }).click();
  await expect.poll(elapsed).toBeGreaterThan(paused);
  await page.evaluate(() => window.dispatchEvent(new Event('pagehide')));
  await expect(page.getByRole('heading', { name: 'En pause' })).toBeVisible();
});

test('workshop spends credits and survives a reload', async ({ page }) => {
  await start(page);
  await page.evaluate(() => {
    const { game } = window.__NEON_OUTLAW__!;
    const world = game.currentWorld!;
    world.state.phase = 'levelComplete';
    world.state.score = 950;
    world.state.credits = 120;
    world.state.earnedXp = 110;
    game.update(1 / 60);
  });
  const upgrade = page.getByRole('button', { name: /Pistolet Neon/ });
  await expect(upgrade).toBeEnabled();
  await upgrade.click();
  await expect(upgrade).toBeDisabled();
  await expect(page.getByText('20 crédits')).toBeVisible();
  await page.reload();
  await page.getByRole('button', { name: 'Reprendre la campagne' }).click();
  await expect(upgrade).toHaveText(/Installé/);
  await page.getByRole('button', { name: 'Niveau suivant' }).click();
  await page.getByRole('button', { name: 'Entrer en jeu' }).click();
  const status = await page.evaluate(() => {
    const game = window.__NEON_OUTLAW__!.game;
    return { level: game.currentLevel, upgrades: game.currentHero.upgrades, damage: game.currentWorld?.heroDamage };
  });
  expect(status.level).toBe(1);
  expect(status.upgrades).toContain('damage_1');
  expect(status.damage).toBeGreaterThan(5);
});

test('Duel slows the round and resolves marked enemies only once', async ({ page, isMobile }) => {
  await start(page);
  const firstEnemy = () => page.evaluate(() => {
    const world = window.__NEON_OUTLAW__!.game.currentWorld!;
    const enemy = world.enemiesList.find((entry) => entry.pos.y > 105);
    if (!enemy) return null;
    return { id: enemy.id, x: enemy.pos.x, y: enemy.pos.y, hp: enemy.hp };
  });
  await expect.poll(firstEnemy).not.toBeNull();
  const duel = page.getByRole('button', { name: /Duel/ });
  if (isMobile) await duel.tap();
  else await page.keyboard.press('d');
  await expect(duel).toBeDisabled();
  await expect(page.getByText('Marquez vos cibles')).toBeVisible();
  const point = (await firstEnemy())!;
  const metrics = () => page.evaluate(() => {
    const state = window.__NEON_OUTLAW__!.game.currentWorld!.state;
    return { time: state.time, remaining: state.duelRemaining, marks: state.markedIds };
  });
  const before = await metrics();
  const box = (await page.locator('canvas').boundingBox())!;
  const screen = roads[0].project(point);
  const pointX = box.x + screen.x / 400 * box.width;
  const pointY = box.y + (screen.y - fitViewport(box.width, box.height).top) / 400 * box.width;
  if (isMobile) {
    await page.touchscreen.tap(pointX, pointY);
    await page.touchscreen.tap(pointX, pointY);
  } else {
    await page.mouse.click(pointX, pointY);
    await page.mouse.click(pointX, pointY);
  }
  await expect(page.getByText('1 cible marquée')).toBeVisible();
  const after = await metrics();
  expect(after.marks).toEqual([point.id]);
  expect(after.time - before.time).toBeCloseTo((before.remaining - after.remaining) * .2, 2);
  await expect(page.locator('#duel-status')).toBeHidden({ timeout: 5000 });
  const remainingHp = await page.evaluate((id) => {
    return window.__NEON_OUTLAW__!.game.currentWorld!.enemiesList.find((enemy) => enemy.id === id)?.hp ?? 0;
  }, point.id);
  expect(remainingHp).toBeLessThan(point.hp);
});

test('arsenal and skill ranks persist and change the next mission HUD', async ({ page }) => {
  await start(page);
  await page.evaluate(() => {
    const { game } = window.__NEON_OUTLAW__!;
    const world = game.currentWorld!;
    world.state.phase = 'levelComplete';
    world.state.credits = 1000;
    game.update(1 / 60);
  });
  const arsenal = page.getByRole('button', { name: 'Arsenal', exact: true });
  const skills = page.getByRole('button', { name: 'Compétences', exact: true });
  await arsenal.click();
  const twins = page.getByRole('button', { name: /Pistolets jumeaux/ });
  await expect(twins).toContainText('Acheter');
  await twins.click();
  await expect(twins).toContainText('Équiper');
  await twins.click();
  await expect(twins).toContainText('Équipé');
  await skills.click();
  const cyber = page.getByRole('button', { name: /Réflexes cyber/ });
  await cyber.click();
  await expect(cyber).toContainText('Rang 1/3');
  const deadeye = page.getByRole('button', { name: /Œil mort/ });
  await deadeye.click();
  await expect(deadeye).toContainText('Rang 1/3');

  await page.reload();
  await page.getByRole('button', { name: 'Reprendre la campagne' }).click();
  await arsenal.click();
  await expect(twins).toBeDisabled();
  await expect(twins).toContainText('Équipé');
  await page.getByRole('button', { name: 'Niveau suivant' }).click();
  await page.getByRole('button', { name: 'Équipement de Vesper' }).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await expect(twins).toBeDisabled();
  await page.getByRole('button', { name: 'Retour à la mission' }).click();
  await page.getByRole('button', { name: 'Entrer en jeu' }).click();
  await expect(page.locator('#hud-weapon')).toHaveText('Pistolets jumeaux');
  await expect(page.getByRole('progressbar', { name: 'Bouclier cybernétique' })).toHaveAttribute('aria-valuenow', '100');
  const duration = await page.evaluate(() => window.__NEON_OUTLAW__!.game.currentWorld!.state.duelDuration);
  expect(duration).toBeGreaterThan(3);
});