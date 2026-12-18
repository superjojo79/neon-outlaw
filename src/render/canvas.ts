/**
 * NEON OUTLAW — Renderer Canvas 2D.
 * Étape 2.1 : palette + décor de fond (ciel étoilé, horizon néon, grille en perspective).
 * Étape 2.2 : héros (glow cyan) et ennemis (glow rose, boss + barre de HP).
 * Étape 2.3 : balles (joueur cyan / ennemi rose-orange) et pickups (santé, XP).
 * Étape 2.4 : événements (étincelles, vignette, textes de fin) et composition du rendu.
 * Aucune dépendance autre que l'API Canvas 2D.
 */

import type { Bullet, Enemy, GameEvent, GameState, Hero, Pickup } from '../core/types';

export const PALETTE = {
  bg: '#0a0a0f',
  deepPurple: '#1a0a2e',
  nightBlue: '#1a1a2e',
  pink: '#ff2d78',
  pinkLight: '#ff6b9d',
  cyan: '#00ffff',
  text: '#e0e0e0',
  gray: '#888',
} as const;

type StarTint = 'text' | 'pinkLight' | 'cyan';

interface Star {
  /** Position horizontale en fraction de la largeur (0..1). */
  readonly x: number;
  /** Position verticale en fraction de la hauteur de l'horizon (0..1). */
  readonly y: number;
  readonly r: number;
  readonly alpha: number;
  readonly tint: StarTint;
}

/** Étoiles fixes du ciel (positions déterministes). */
const STARS: readonly Star[] = [
  { x: 0.05, y: 0.10, r: 1.0, alpha: 0.65, tint: 'text' },
  { x: 0.12, y: 0.42, r: 0.8, alpha: 0.45, tint: 'cyan' },
  { x: 0.17, y: 0.22, r: 1.3, alpha: 0.80, tint: 'text' },
  { x: 0.23, y: 0.68, r: 0.8, alpha: 0.50, tint: 'pinkLight' },
  { x: 0.29, y: 0.12, r: 1.0, alpha: 0.60, tint: 'text' },
  { x: 0.34, y: 0.50, r: 0.7, alpha: 0.45, tint: 'text' },
  { x: 0.40, y: 0.30, r: 1.2, alpha: 0.75, tint: 'cyan' },
  { x: 0.45, y: 0.80, r: 0.7, alpha: 0.40, tint: 'text' },
  { x: 0.50, y: 0.06, r: 1.4, alpha: 0.85, tint: 'text' },
  { x: 0.54, y: 0.58, r: 0.8, alpha: 0.50, tint: 'pinkLight' },
  { x: 0.59, y: 0.20, r: 1.0, alpha: 0.65, tint: 'text' },
  { x: 0.63, y: 0.44, r: 1.2, alpha: 0.70, tint: 'cyan' },
  { x: 0.68, y: 0.74, r: 0.7, alpha: 0.40, tint: 'text' },
  { x: 0.72, y: 0.10, r: 0.9, alpha: 0.55, tint: 'pinkLight' },
  { x: 0.77, y: 0.36, r: 1.3, alpha: 0.80, tint: 'text' },
  { x: 0.81, y: 0.64, r: 0.8, alpha: 0.45, tint: 'cyan' },
  { x: 0.86, y: 0.18, r: 1.0, alpha: 0.65, tint: 'text' },
  { x: 0.90, y: 0.52, r: 0.7, alpha: 0.45, tint: 'text' },
  { x: 0.94, y: 0.30, r: 1.2, alpha: 0.75, tint: 'pinkLight' },
  { x: 0.97, y: 0.76, r: 0.8, alpha: 0.40, tint: 'text' },
  { x: 0.08, y: 0.84, r: 0.7, alpha: 0.35, tint: 'text' },
  { x: 0.26, y: 0.90, r: 0.7, alpha: 0.30, tint: 'text' },
  { x: 0.61, y: 0.88, r: 0.7, alpha: 0.30, tint: 'cyan' },
  { x: 0.83, y: 0.90, r: 0.7, alpha: 0.30, tint: 'text' },
];

const TINT_COLOR: Record<StarTint, string> = {
  text: PALETTE.text,
  pinkLight: PALETTE.pinkLight,
  cyan: PALETTE.cyan,
};

/** Convertit une couleur hexadécimale `#rrggbb` en `rgba(...)` avec l'alpha demandé. */
function withAlpha(hex: string, alpha: number): string {
  const value = hex.replace('#', '');
  const r = parseInt(value.slice(0, 2), 16);
  const g = parseInt(value.slice(2, 4), 16);
  const b = parseInt(value.slice(4, 6), 16);
  const a = Math.max(0, Math.min(1, alpha));
  return `rgba(${r}, ${g}, ${b}, ${a})`;
}

/**
 * Dessine le décor de fond :
 * - dégradé vertical sombre (violet profond en haut → noir en bas) ;
 * - étoiles fixes dans le ciel ;
 * - ligne d'horizon néon (rose/cyan) à ~35 % de la hauteur ;
 * - grille en perspective sous l'horizon, convergent vers le centre de l'horizon,
 *   avec un défilement des lignes horizontales animé par `time`.
 */
export function drawBackground(
  ctx: CanvasRenderingContext2D,
  width: number,
  height: number,
  time: number,
): void {
  if (width <= 0 || height <= 0) return;

  const horizonY = height * 0.35;
  const cx = width / 2;
  const groundHeight = height - horizonY;

  ctx.save();

  // --- 1. Ciel : dégradé vertical sombre --------------------------------
  const sky = ctx.createLinearGradient(0, 0, 0, height);
  sky.addColorStop(0, PALETTE.deepPurple);
  sky.addColorStop(0.35, PALETTE.nightBlue);
  sky.addColorStop(1, PALETTE.bg);
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, width, height);

  // --- 2. Étoiles fixes (avec léger scintillement) ----------------------
  for (let i = 0; i < STARS.length; i++) {
    const star = STARS[i];
    const twinkle = 0.78 + 0.22 * Math.sin(time * 1.4 + i * 1.73);
    ctx.fillStyle = withAlpha(TINT_COLOR[star.tint], star.alpha * twinkle);
    ctx.beginPath();
    ctx.arc(star.x * width, star.y * horizonY, star.r, 0, Math.PI * 2);
    ctx.fill();
  }

  // --- 3. Halo lumineux au-dessus de l'horizon --------------------------
  const haloHeight = Math.min(64, horizonY * 0.6);
  const halo = ctx.createLinearGradient(0, horizonY - haloHeight, 0, horizonY + 8);
  halo.addColorStop(0, withAlpha(PALETTE.pink, 0));
  halo.addColorStop(0.72, withAlpha(PALETTE.pink, 0.10));
  halo.addColorStop(0.9, withAlpha(PALETTE.pink, 0.26));
  halo.addColorStop(1, withAlpha(PALETTE.cyan, 0.14));
  ctx.fillStyle = halo;
  ctx.fillRect(0, horizonY - haloHeight, width, haloHeight + 8);

  // --- 4. Grille en perspective sous l'horizon --------------------------
  // Point de fuite : centre de la ligne d'horizon.
  const vpX = cx;
  const vpY = horizonY;

  // 4a. Lignes verticales (convergent vers le point de fuite).
  const verticalHalfCount = 9;
  const bottomSpacing = width / 5.5;
  const drift = Math.sin(time * 0.35) * bottomSpacing * 0.06;
  for (let i = -verticalHalfCount; i <= verticalHalfCount; i++) {
    const xb = cx + i * bottomSpacing + drift;
    if (xb < -bottomSpacing || xb > width + bottomSpacing) continue;

    const lineGrad = ctx.createLinearGradient(vpX, vpY, xb, height);
    lineGrad.addColorStop(0, withAlpha(PALETTE.cyan, 0));
    lineGrad.addColorStop(0.18, withAlpha(PALETTE.cyan, 0.10));
    lineGrad.addColorStop(0.65, withAlpha(PALETTE.pinkLight, 0.24));
    lineGrad.addColorStop(1, withAlpha(PALETTE.pink, 0.46));

    ctx.strokeStyle = lineGrad;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(vpX, vpY);
    ctx.lineTo(xb, height);
    ctx.stroke();
  }

  // 4b. Lignes horizontales (défilent vers le joueur, animées par `time`).
  const rowCount = 14;
  const scroll = time * 0.32;
  const offset = ((scroll % 1) + 1) % 1;

  ctx.shadowColor = PALETTE.pink;
  for (let k = 0; k < rowCount; k++) {
    const depth = (k + offset) / rowCount; // 0 = horizon, 1 = bas de l'écran
    if (depth <= 0.001) continue;

    const y = horizonY + groundHeight * Math.pow(depth, 2.1);
    const fade = Math.min(1, depth * 1.4);
    const alpha = (0.07 + 0.40 * depth) * fade;

    ctx.strokeStyle = withAlpha(PALETTE.pink, alpha);
    ctx.lineWidth = 0.7 + depth * 0.9;
    ctx.shadowBlur = 3 + depth * 9;
    ctx.beginPath();
    ctx.moveTo(0, y);
    ctx.lineTo(width, y);
    ctx.stroke();
  }
  ctx.shadowBlur = 0;

  // --- 5. Ligne d'horizon néon (rose → cyan → rose) ---------------------
  const horizonGrad = ctx.createLinearGradient(0, 0, width, 0);
  horizonGrad.addColorStop(0, PALETTE.pink);
  horizonGrad.addColorStop(0.5, PALETTE.cyan);
  horizonGrad.addColorStop(1, PALETTE.pink);

  // Passe « glow » large.
  ctx.shadowColor = PALETTE.pink;
  ctx.shadowBlur = 18;
  ctx.strokeStyle = withAlpha(PALETTE.pink, 0.55);
  ctx.lineWidth = 3;
  ctx.beginPath();
  ctx.moveTo(0, horizonY);
  ctx.lineTo(width, horizonY);
  ctx.stroke();

  // Passe nette et lumineuse.
  ctx.shadowColor = PALETTE.cyan;
  ctx.shadowBlur = 10;
  ctx.strokeStyle = horizonGrad;
  ctx.lineWidth = 1.6;
  ctx.beginPath();
  ctx.moveTo(0, horizonY);
  ctx.lineTo(width, horizonY);
  ctx.stroke();

  // Reflet fin juste sous l'horizon.
  ctx.shadowBlur = 0;
  ctx.strokeStyle = withAlpha(PALETTE.cyan, 0.22);
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(0, horizonY + 2.5);
  ctx.lineTo(width, horizonY + 2.5);
  ctx.stroke();

  ctx.restore();
}

/**
 * Dessine une petite barre de vie horizontale centrée sur `cx`.
 * `top` est le bord supérieur de la barre, `ratio` est borné à [0, 1].
 */
function drawHealthBar(
  ctx: CanvasRenderingContext2D,
  cx: number,
  top: number,
  barWidth: number,
  barHeight: number,
  ratio: number,
  color: string,
): void {
  const clamped = Math.max(0, Math.min(1, ratio));
  const left = cx - barWidth / 2;

  ctx.save();
  ctx.shadowBlur = 0;

  // Cadre sombre.
  ctx.fillStyle = withAlpha(PALETTE.bg, 0.85);
  ctx.fillRect(left - 1, top - 1, barWidth + 2, barHeight + 2);

  // Fond de barre.
  ctx.fillStyle = withAlpha(PALETTE.gray, 0.30);
  ctx.fillRect(left, top, barWidth, barHeight);

  // Remplissage lumineux.
  if (clamped > 0) {
    ctx.shadowColor = color;
    ctx.shadowBlur = 6;
    ctx.fillStyle = color;
    ctx.fillRect(left, top, barWidth * clamped, barHeight);
  }

  ctx.restore();
}

/**
 * Dessine le héros : silhouette de cowboy/outlaw (buste + chapeau) orientée vers le haut,
 * avec un glow cyan. Une barre de vie cyan apparaît au-dessus lorsqu'il est blessé.
 */
export function drawHero(ctx: CanvasRenderingContext2D, hero: Hero): void {
  const x = hero.pos.x;
  const y = hero.pos.y;
  const r = hero.radius;

  ctx.save();
  ctx.shadowColor = PALETTE.cyan;

  // Halo diffus autour du héros.
  ctx.shadowBlur = 26;
  ctx.fillStyle = withAlpha(PALETTE.cyan, 0.10);
  ctx.beginPath();
  ctx.arc(x, y, r * 1.45, 0, Math.PI * 2);
  ctx.fill();

  // Buste (cercle du corps).
  ctx.shadowBlur = 18;
  ctx.fillStyle = withAlpha(PALETTE.nightBlue, 0.95);
  ctx.strokeStyle = PALETTE.cyan;
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fill();
  ctx.stroke();

  // Poncho : arc ouvert vers le haut.
  ctx.shadowBlur = 12;
  ctx.strokeStyle = withAlpha(PALETTE.cyan, 0.72);
  ctx.lineWidth = 2.2;
  ctx.beginPath();
  ctx.arc(x, y + r * 0.18, r * 0.78, Math.PI * 1.12, Math.PI * 1.88);
  ctx.stroke();

  // Point lumineux du visage (regard vers le haut).
  ctx.fillStyle = withAlpha(PALETTE.cyan, 0.9);
  ctx.beginPath();
  ctx.arc(x, y - r * 0.3, Math.max(1.2, r * 0.2), 0, Math.PI * 2);
  ctx.fill();

  // Chapeau : bord large puis calotte arrondie.
  ctx.shadowBlur = 14;
  ctx.fillStyle = withAlpha(PALETTE.deepPurple, 0.95);
  ctx.strokeStyle = PALETTE.cyan;
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.ellipse(x, y - r * 0.78, r * 1.02, r * 0.26, 0, 0, Math.PI * 2);
  ctx.fill();
  ctx.stroke();

  ctx.beginPath();
  ctx.moveTo(x - r * 0.52, y - r * 0.86);
  ctx.quadraticCurveTo(x - r * 0.46, y - r * 1.5, x, y - r * 1.56);
  ctx.quadraticCurveTo(x + r * 0.46, y - r * 1.5, x + r * 0.52, y - r * 0.86);
  ctx.closePath();
  ctx.fill();
  ctx.stroke();

  // Barre de vie uniquement si le héros est blessé.
  if (hero.hp < hero.maxHp) {
    drawHealthBar(ctx, x, y - r * 2.05, r * 2.3, 4, hero.hp / hero.maxHp, PALETTE.cyan);
  }

  ctx.restore();
}

/** Silhouette de bandit (corps circulaire + chapeau), éventuellement agrandie pour un boss. */
function drawBandit(
  ctx: CanvasRenderingContext2D,
  x: number,
  y: number,
  r: number,
  glow: string,
  isBoss: boolean,
): void {
  // Corps.
  ctx.shadowBlur = isBoss ? 22 : 16;
  ctx.fillStyle = withAlpha(PALETTE.deepPurple, 0.95);
  ctx.strokeStyle = glow;
  ctx.lineWidth = isBoss ? 2.6 : 2;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fill();
  ctx.stroke();

  // Bandana lumineux.
  ctx.shadowBlur = 10;
  ctx.fillStyle = withAlpha(glow, 0.85);
  ctx.fillRect(x - r * 0.45, y - r * 0.35, r * 0.9, r * 0.22);

  // Yeux.
  ctx.beginPath();
  ctx.arc(x - r * 0.3, y - r * 0.58, Math.max(1, r * 0.09), 0, Math.PI * 2);
  ctx.arc(x + r * 0.3, y - r * 0.58, Math.max(1, r * 0.09), 0, Math.PI * 2);
  ctx.fill();

  // Chapeau : bord puis calotte.
  ctx.shadowBlur = isBoss ? 16 : 12;
  ctx.fillStyle = withAlpha(PALETTE.bg, 0.95);
  ctx.strokeStyle = glow;
  ctx.lineWidth = isBoss ? 2.4 : 1.8;
  ctx.beginPath();
  ctx.ellipse(x, y - r * 0.82, r * 1.08, r * 0.28, 0, 0, Math.PI * 2);
  ctx.fill();
  ctx.stroke();

  ctx.beginPath();
  ctx.moveTo(x - r * 0.55, y - r * 0.9);
  ctx.quadraticCurveTo(x - r * 0.5, y - r * 1.62, x, y - r * 1.66);
  ctx.quadraticCurveTo(x + r * 0.5, y - r * 1.62, x + r * 0.55, y - r * 0.9);
  ctx.closePath();
  ctx.fill();
  ctx.stroke();

  // Épaulettes anguleuses réservées au boss.
  if (isBoss) {
    ctx.shadowBlur = 18;
    ctx.fillStyle = withAlpha(glow, 0.28);
    ctx.strokeStyle = glow;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(x - r, y - r * 0.1);
    ctx.lineTo(x - r * 1.32, y + r * 0.42);
    ctx.lineTo(x - r * 0.72, y + r * 0.38);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(x + r, y - r * 0.1);
    ctx.lineTo(x + r * 1.32, y + r * 0.42);
    ctx.lineTo(x + r * 0.72, y + r * 0.38);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
  }
}

/** Silhouette de robot : forme carrée/anguleuse avec visière lumineuse. */
function drawRobot(
  ctx: CanvasRenderingContext2D,
  x: number,
  y: number,
  r: number,
  glow: string,
): void {
  const h = r * 0.92; // demi-côté

  ctx.shadowBlur = 18;
  ctx.fillStyle = withAlpha(PALETTE.nightBlue, 0.95);
  ctx.strokeStyle = glow;
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(x - h, y - h * 0.55);
  ctx.lineTo(x - h * 0.55, y - h);
  ctx.lineTo(x + h * 0.55, y - h);
  ctx.lineTo(x + h, y - h * 0.55);
  ctx.lineTo(x + h, y + h * 0.55);
  ctx.lineTo(x + h * 0.55, y + h);
  ctx.lineTo(x - h * 0.55, y + h);
  ctx.lineTo(x - h, y + h * 0.55);
  ctx.closePath();
  ctx.fill();
  ctx.stroke();

  // Visière.
  ctx.shadowBlur = 10;
  ctx.fillStyle = withAlpha(glow, 0.9);
  ctx.fillRect(x - h * 0.6, y - h * 0.18, h * 1.2, h * 0.28);

  // Antennes.
  ctx.strokeStyle = withAlpha(glow, 0.7);
  ctx.lineWidth = 1.6;
  ctx.beginPath();
  ctx.moveTo(x - h * 0.7, y - h);
  ctx.lineTo(x - h * 0.9, y - h * 1.5);
  ctx.moveTo(x + h * 0.7, y - h);
  ctx.lineTo(x + h * 0.9, y - h * 1.5);
  ctx.stroke();
}

/**
 * Dessine un ennemi avec un glow rose.
 * - `bandit` : silhouette simple (corps + chapeau) ;
 * - `robot`  : forme carrée/anguleuse ;
 * - boss (`kind === 'boss'` ou `enemyType === 'boss'`) : silhouette plus grande
 *   + barre de HP rose proportionnelle à `hp / maxHp`.
 */
export function drawEnemy(ctx: CanvasRenderingContext2D, enemy: Enemy): void {
  const x = enemy.pos.x;
  const y = enemy.pos.y;
  const r = enemy.radius;
  const isBoss = enemy.kind === 'boss' || enemy.enemyType === 'boss';
  const glow = isBoss ? PALETTE.pinkLight : PALETTE.pink;

  ctx.save();
  ctx.shadowColor = glow;

  // Halo diffus.
  ctx.shadowBlur = isBoss ? 34 : 22;
  ctx.fillStyle = withAlpha(glow, isBoss ? 0.14 : 0.1);
  ctx.beginPath();
  ctx.arc(x, y, r * 1.4, 0, Math.PI * 2);
  ctx.fill();

  if (enemy.enemyType === 'robot') {
    drawRobot(ctx, x, y, r, glow);
  } else {
    drawBandit(ctx, x, y, r, glow, isBoss);
  }

  // Barre de HP du boss.
  if (isBoss) {
    drawHealthBar(ctx, x, y - r * 2, r * 2.2, 5, enemy.hp / enemy.maxHp, PALETTE.pink);
  }

  ctx.restore();
}

/** Orange chaud des projectiles ennemis (complète le rose de la palette). */
const ENEMY_BULLET_ORANGE = '#ff8a3d';

/** Vert néon des soins (complète le rose de la palette). */
const HEALTH_GREEN = '#39ff88';

/**
 * Dessine un projectile du joueur : petit trait/ellipse cyan avec glow,
 * orienté vers le haut (pointe vers `y - r`, traînée vers le bas).
 */
export function drawBullet(ctx: CanvasRenderingContext2D, bullet: Bullet): void {
  const x = bullet.pos.x;
  const y = bullet.pos.y;
  const r = bullet.radius;

  ctx.save();
  ctx.shadowColor = PALETTE.cyan;

  // Halo diffus.
  ctx.shadowBlur = 16;
  ctx.fillStyle = withAlpha(PALETTE.cyan, 0.16);
  ctx.beginPath();
  ctx.ellipse(x, y, r * 1.5, r * 2.3, 0, 0, Math.PI * 2);
  ctx.fill();

  // Traînée vers le bas (le projectile monte).
  ctx.shadowBlur = 0;
  const trail = ctx.createLinearGradient(x, y, x, y + r * 3.2);
  trail.addColorStop(0, withAlpha(PALETTE.cyan, 0.55));
  trail.addColorStop(1, withAlpha(PALETTE.cyan, 0));
  ctx.strokeStyle = trail;
  ctx.lineWidth = Math.max(1.2, r * 0.55);
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(x, y + r * 0.4);
  ctx.lineTo(x, y + r * 3.2);
  ctx.stroke();

  // Corps lumineux (ellipse verticale, pointe vers le haut).
  ctx.shadowBlur = 14;
  ctx.fillStyle = withAlpha(PALETTE.cyan, 0.92);
  ctx.beginPath();
  ctx.ellipse(x, y, r * 0.68, r * 1.55, 0, 0, Math.PI * 2);
  ctx.fill();

  // Cœur très clair.
  ctx.shadowBlur = 8;
  ctx.fillStyle = withAlpha(PALETTE.text, 0.92);
  ctx.beginPath();
  ctx.ellipse(x, y - r * 0.3, r * 0.3, r * 0.85, 0, 0, Math.PI * 2);
  ctx.fill();

  ctx.restore();
}

/**
 * Dessine un projectile ennemi : petite goutte rose/orange avec glow,
 * orientée vers le bas (pointe vers `y + r`, traînée vers le haut).
 */
export function drawEnemyBullet(ctx: CanvasRenderingContext2D, bullet: Bullet): void {
  const x = bullet.pos.x;
  const y = bullet.pos.y;
  const r = bullet.radius;

  ctx.save();
  ctx.shadowColor = PALETTE.pink;

  // Halo rose/orange.
  ctx.shadowBlur = 18;
  ctx.fillStyle = withAlpha(ENEMY_BULLET_ORANGE, 0.14);
  ctx.beginPath();
  ctx.ellipse(x, y, r * 1.55, r * 2.4, 0, 0, Math.PI * 2);
  ctx.fill();

  // Traînée vers le haut (le projectile descend).
  ctx.shadowBlur = 0;
  const trail = ctx.createLinearGradient(x, y, x, y - r * 3.2);
  trail.addColorStop(0, withAlpha(ENEMY_BULLET_ORANGE, 0.7));
  trail.addColorStop(1, withAlpha(PALETTE.pink, 0));
  ctx.strokeStyle = trail;
  ctx.lineWidth = Math.max(1.2, r * 0.55);
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(x, y - r * 0.4);
  ctx.lineTo(x, y - r * 3.2);
  ctx.stroke();

  // Corps en goutte orienté vers le bas.
  ctx.shadowColor = ENEMY_BULLET_ORANGE;
  ctx.shadowBlur = 14;
  const bodyGrad = ctx.createLinearGradient(x, y - r * 1.4, x, y + r * 1.7);
  bodyGrad.addColorStop(0, PALETTE.pink);
  bodyGrad.addColorStop(1, ENEMY_BULLET_ORANGE);
  ctx.fillStyle = bodyGrad;
  ctx.beginPath();
  ctx.moveTo(x, y + r * 1.75);
  ctx.quadraticCurveTo(x + r * 1.02, y + r * 0.35, x + r * 0.78, y - r * 0.45);
  ctx.quadraticCurveTo(x + r * 0.55, y - r * 1.25, x, y - r * 1.25);
  ctx.quadraticCurveTo(x - r * 0.55, y - r * 1.25, x - r * 0.78, y - r * 0.45);
  ctx.quadraticCurveTo(x - r * 1.02, y + r * 0.35, x, y + r * 1.75);
  ctx.closePath();
  ctx.fill();

  // Cœur clair.
  ctx.shadowColor = PALETTE.pinkLight;
  ctx.shadowBlur = 8;
  ctx.fillStyle = withAlpha(PALETTE.text, 0.88);
  ctx.beginPath();
  ctx.ellipse(x, y + r * 0.15, r * 0.28, r * 0.7, 0, 0, Math.PI * 2);
  ctx.fill();

  ctx.restore();
}

/**
 * Dessine un pickup avec un glow et une légère pulsation basée sur `pickup.ttl` :
 * - `health` : croix rose néon à halo vert ;
 * - `xp`     : losange cyan avec facette lumineuse ;
 * - autre    : petit losange rose clair (repli).
 */
export function drawPickup(ctx: CanvasRenderingContext2D, pickup: Pickup): void {
  const x = pickup.pos.x;
  const y = pickup.pos.y;
  const r = pickup.radius;
  const pulse = 0.5 + 0.5 * Math.sin(pickup.ttl * 7);
  const scale = 1 + 0.07 * pulse;
  const alpha = 0.82 + 0.18 * pulse;

  ctx.save();
  ctx.globalAlpha = alpha;

  if (pickup.pickupType === 'health') {
    const arm = r * 0.62 * scale;
    const span = r * 1.05 * scale;

    // Halo vert.
    ctx.shadowColor = HEALTH_GREEN;
    ctx.shadowBlur = 22;
    ctx.fillStyle = withAlpha(HEALTH_GREEN, 0.16);
    ctx.beginPath();
    ctx.arc(x, y, r * 1.35, 0, Math.PI * 2);
    ctx.fill();

    // Croix rose à contour vert.
    ctx.shadowBlur = 16;
    ctx.fillStyle = PALETTE.pink;
    ctx.strokeStyle = withAlpha(HEALTH_GREEN, 0.95);
    ctx.lineWidth = 1.6;
    ctx.beginPath();
    ctx.moveTo(x - arm, y - span);
    ctx.lineTo(x + arm, y - span);
    ctx.lineTo(x + arm, y - arm);
    ctx.lineTo(x + span, y - arm);
    ctx.lineTo(x + span, y + arm);
    ctx.lineTo(x + arm, y + arm);
    ctx.lineTo(x + arm, y + span);
    ctx.lineTo(x - arm, y + span);
    ctx.lineTo(x - arm, y + arm);
    ctx.lineTo(x - span, y + arm);
    ctx.lineTo(x - span, y - arm);
    ctx.lineTo(x - arm, y - arm);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();

    // Reflet central.
    ctx.shadowBlur = 0;
    ctx.fillStyle = withAlpha(PALETTE.pinkLight, 0.9);
    ctx.fillRect(x - arm * 0.35, y - span * 0.72, arm * 0.7, span * 1.44);
    ctx.fillRect(x - span * 0.72, y - arm * 0.35, span * 1.44, arm * 0.7);
  } else {
    const isXp = pickup.pickupType === 'xp';
    const glow = isXp ? PALETTE.cyan : PALETTE.pinkLight;
    const w = r * 0.85 * scale;
    const h = r * 1.15 * scale;

    // Halo diffus.
    ctx.shadowColor = glow;
    ctx.shadowBlur = 20;
    ctx.fillStyle = withAlpha(glow, 0.15);
    ctx.beginPath();
    ctx.arc(x, y, r * 1.35, 0, Math.PI * 2);
    ctx.fill();

    // Losange.
    ctx.shadowBlur = 16;
    ctx.fillStyle = withAlpha(glow, 0.28);
    ctx.strokeStyle = glow;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(x, y - h);
    ctx.lineTo(x + w, y);
    ctx.lineTo(x, y + h);
    ctx.lineTo(x - w, y);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();

    // Facette lumineuse (XP).
    if (isXp) {
      ctx.shadowBlur = 8;
      ctx.fillStyle = withAlpha(PALETTE.text, 0.75);
      ctx.beginPath();
      ctx.moveTo(x, y - h * 0.52);
      ctx.lineTo(x + w * 0.42, y);
      ctx.lineTo(x, y + h * 0.52);
      ctx.lineTo(x - w * 0.42, y);
      ctx.closePath();
      ctx.fill();
    }
  }

  ctx.restore();
}

/** Rouge néon des dégâts du héros. */
const HIT_RED = '#ff2244';

/** Dessine une petite explosion/étincelle rose centrée en `(x, y)`. */
function drawKillSpark(ctx: CanvasRenderingContext2D, x: number, y: number): void {
  const r = 16;

  ctx.save();
  ctx.shadowColor = PALETTE.pink;
  ctx.lineCap = 'round';

  // Halo rose.
  ctx.shadowBlur = 22;
  ctx.fillStyle = withAlpha(PALETTE.pink, 0.22);
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fill();

  // Branches de l'explosion.
  ctx.shadowBlur = 14;
  ctx.strokeStyle = withAlpha(PALETTE.pink, 0.92);
  ctx.lineWidth = 2.2;
  ctx.beginPath();
  for (let i = 0; i < 8; i++) {
    const angle = (i / 8) * Math.PI * 2 + Math.PI / 8;
    const inner = r * 0.3;
    const outer = r * (i % 2 === 0 ? 1.0 : 0.68);
    ctx.moveTo(x + Math.cos(angle) * inner, y + Math.sin(angle) * inner);
    ctx.lineTo(x + Math.cos(angle) * outer, y + Math.sin(angle) * outer);
  }
  ctx.stroke();

  // Anneau lumineux.
  ctx.shadowBlur = 10;
  ctx.strokeStyle = withAlpha(PALETTE.pinkLight, 0.8);
  ctx.lineWidth = 1.4;
  ctx.beginPath();
  ctx.arc(x, y, r * 0.58, 0, Math.PI * 2);
  ctx.stroke();

  // Cœur clair.
  ctx.shadowColor = PALETTE.pinkLight;
  ctx.shadowBlur = 12;
  ctx.fillStyle = withAlpha(PALETTE.text, 0.95);
  ctx.beginPath();
  ctx.arc(x, y, r * 0.2, 0, Math.PI * 2);
  ctx.fill();

  ctx.restore();
}

/** Dessine une petite étincelle cyan/verte centrée en `(x, y)`. */
function drawPickupSpark(ctx: CanvasRenderingContext2D, x: number, y: number): void {
  const r = 13;

  ctx.save();
  ctx.lineCap = 'round';

  // Halo cyan/vert.
  ctx.shadowColor = HEALTH_GREEN;
  ctx.shadowBlur = 20;
  ctx.fillStyle = withAlpha(HEALTH_GREEN, 0.2);
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fill();

  // Éclat en croix (rayons cyan).
  ctx.shadowColor = PALETTE.cyan;
  ctx.shadowBlur = 12;
  ctx.strokeStyle = withAlpha(PALETTE.cyan, 0.95);
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(x - r, y);
  ctx.lineTo(x + r, y);
  ctx.moveTo(x, y - r);
  ctx.lineTo(x, y + r);
  ctx.stroke();

  // Diagonales vertes plus courtes.
  const d = r * 0.62;
  ctx.shadowColor = HEALTH_GREEN;
  ctx.strokeStyle = withAlpha(HEALTH_GREEN, 0.85);
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.moveTo(x - d, y - d);
  ctx.lineTo(x + d, y + d);
  ctx.moveTo(x + d, y - d);
  ctx.lineTo(x - d, y + d);
  ctx.stroke();

  // Cœur clair.
  ctx.shadowColor = PALETTE.cyan;
  ctx.shadowBlur = 10;
  ctx.fillStyle = withAlpha(PALETTE.text, 0.95);
  ctx.beginPath();
  ctx.arc(x, y, r * 0.24, 0, Math.PI * 2);
  ctx.fill();

  ctx.restore();
}

/** Dessine un flash/vignette rouge sur les bords de l'écran (dégâts du héros). */
function drawHeroHitVignette(ctx: CanvasRenderingContext2D, width: number, height: number): void {
  const edge = Math.max(24, Math.min(width, height) * 0.22);

  ctx.save();

  // Vignette globale rougeâtre autour du centre.
  const vignette = ctx.createRadialGradient(
    width / 2,
    height / 2,
    Math.min(width, height) * 0.28,
    width / 2,
    height / 2,
    Math.hypot(width, height) / 2,
  );
  vignette.addColorStop(0, withAlpha(HIT_RED, 0));
  vignette.addColorStop(0.7, withAlpha(HIT_RED, 0.14));
  vignette.addColorStop(1, withAlpha(HIT_RED, 0.5));
  ctx.fillStyle = vignette;
  ctx.fillRect(0, 0, width, height);

  // Bords renforcés (haut, bas, gauche, droite).
  const top = ctx.createLinearGradient(0, 0, 0, edge);
  top.addColorStop(0, withAlpha(HIT_RED, 0.55));
  top.addColorStop(1, withAlpha(HIT_RED, 0));
  ctx.fillStyle = top;
  ctx.fillRect(0, 0, width, edge);

  const bottom = ctx.createLinearGradient(0, height, 0, height - edge);
  bottom.addColorStop(0, withAlpha(HIT_RED, 0.55));
  bottom.addColorStop(1, withAlpha(HIT_RED, 0));
  ctx.fillStyle = bottom;
  ctx.fillRect(0, height - edge, width, edge);

  const left = ctx.createLinearGradient(0, 0, edge, 0);
  left.addColorStop(0, withAlpha(HIT_RED, 0.55));
  left.addColorStop(1, withAlpha(HIT_RED, 0));
  ctx.fillStyle = left;
  ctx.fillRect(0, 0, edge, height);

  const right = ctx.createLinearGradient(width, 0, width - edge, 0);
  right.addColorStop(0, withAlpha(HIT_RED, 0.55));
  right.addColorStop(1, withAlpha(HIT_RED, 0));
  ctx.fillStyle = right;
  ctx.fillRect(width - edge, 0, edge, height);

  ctx.restore();
}

/** Dessine un texte néon centré horizontalement, avec bandeau sombre pour la lisibilité. */
function drawEventBanner(
  ctx: CanvasRenderingContext2D,
  text: string,
  color: string,
  width: number,
  height: number,
): void {
  const cy = height * 0.42;

  ctx.save();

  // Bandeau sombre translucide.
  const bandHeight = 56;
  const band = ctx.createLinearGradient(0, cy - bandHeight / 2, 0, cy + bandHeight / 2);
  band.addColorStop(0, withAlpha(PALETTE.bg, 0));
  band.addColorStop(0.5, withAlpha(PALETTE.bg, 0.72));
  band.addColorStop(1, withAlpha(PALETTE.bg, 0));
  ctx.fillStyle = band;
  ctx.fillRect(0, cy - bandHeight / 2, width, bandHeight);

  // Texte néon centré.
  ctx.font = 'bold 34px system-ui, "Segoe UI", sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.shadowColor = color;
  ctx.shadowBlur = 22;
  ctx.fillStyle = color;
  ctx.fillText(text, width / 2, cy);
  ctx.shadowBlur = 10;
  ctx.fillText(text, width / 2, cy);

  ctx.restore();
}

/**
 * Rend les événements transitoires de la frame (sans durée propre : le tableau est
 * réinitialisé à chaque `World.update`) :
 * - `kill` : petite explosion/étincelle rose à `pos` ;
 * - `heroHit` : flash/vignette rouge sur les bords ;
 * - `pickup` : petite étincelle cyan/verte à `pos` ;
 * - `levelComplete` / `gameOver` / `victory` : texte néon centré.
 */
export function drawEvents(
  ctx: CanvasRenderingContext2D,
  events: GameEvent[],
  width: number,
  height: number,
): void {
  for (const event of events) {
    switch (event.type) {
      case 'kill':
        if (event.pos) drawKillSpark(ctx, event.pos.x, event.pos.y);
        break;
      case 'pickup':
        if (event.pos) drawPickupSpark(ctx, event.pos.x, event.pos.y);
        break;
      case 'heroHit':
        drawHeroHitVignette(ctx, width, height);
        break;
      case 'levelComplete':
        drawEventBanner(ctx, 'NIVEAU TERMINÉ', PALETTE.cyan, width, height);
        break;
      case 'gameOver':
        drawEventBanner(ctx, 'GAME OVER', HIT_RED, width, height);
        break;
      case 'victory':
        drawEventBanner(ctx, 'VICTOIRE', PALETTE.pinkLight, width, height);
        break;
      default:
        break;
    }
  }
}

/**
 * Compose une frame complète du jeu :
 * 1. décor (`drawBackground` animé par `state.time`) ;
 * 2. entités de `state.entities`, dispatchées selon `kind` ;
 * 3. événements de la frame (`state.events`).
 */
export function renderGame(
  ctx: CanvasRenderingContext2D,
  state: GameState,
  width: number,
  height: number,
): void {
  drawBackground(ctx, width, height, state.time);

  for (const entity of state.entities) {
    switch (entity.kind) {
      case 'hero':
        drawHero(ctx, entity as Hero);
        break;
      case 'enemy':
      case 'boss':
        drawEnemy(ctx, entity as Enemy);
        break;
      case 'bullet':
        drawBullet(ctx, entity as Bullet);
        break;
      case 'enemyBullet':
        drawEnemyBullet(ctx, entity as Bullet);
        break;
      case 'pickup':
        drawPickup(ctx, entity as Pickup);
        break;
      default:
        break;
    }
  }

  drawEvents(ctx, state.events, width, height);
}
