import type { GameState, Vec2 } from '../core/types';
import fallSheet from './falls.webp';
import syndicate from './syndicate.webp';

const CAPACITY = 32;
const HOLD = 1.94;
const FADE = .42;
const TAU = Math.PI * 2;

interface BodyStyle {
  frame: number;
  size: number;
  feet: number;
  lift: number;
  duration: number;
  slide: number;
  tilt: number;
  color: string;
}

const styles = {
  bandit:    { frame: 0, size: 40, feet: .462, lift: 0, duration: .39, slide: .12, tilt: 1.55, color: '#97615c' },
  robot:     { frame: 1, size: 40, feet: .465, lift: 0, duration: .31, slide: .13, tilt: 1.42, color: '#77707c' },
  drone:     { frame: 2, size: 40, feet: .207, lift: 13, duration: .34, slide: .36, tilt: .83, color: '#846b7b' },
  enforcer:  { frame: 3, size: 35, feet: .462, lift: 0, duration: .53, slide: .10, tilt: 1.27, color: '#815766' },
  sniper:    { frame: 4, size: 40, feet: .465, lift: 0, duration: .46, slide: .17, tilt: 1.65, color: '#685470' },
  charger:   { frame: 5, size: 40, feet: .455, lift: 0, duration: .36, slide: .27, tilt: 1.73, color: '#935e61' },
  explosive: { frame: 6, size: 40, feet: .334, lift: 13, duration: .29, slide: .47, tilt: 1.15, color: '#9a604b' },
  rider:     { frame: 7, size: 40, feet: .465, lift: 0, duration: .43, slide: .44, tilt: 1.13, color: '#665768' },
  marshal:   { frame: 12, size: 42, feet: .478, lift: 0, duration: .60, slide: .08, tilt: 1.48, color: '#856d67' },
  boss:      { frame: 13, size: 46, feet: .478, lift: 0, duration: .72, slide: .06, tilt: 1.36, color: '#885766' },
} satisfies Record<string, BodyStyle>;

interface Body {
  style: BodyStyle;
  frame: number;
  x: number;
  ground: number;
  size: number;
  side: number;
  born: number;
  delay: number;
}

const drawnRows = new Map<BodyStyle, number>([
  [styles.bandit, 0], [styles.sniper, 1], [styles.enforcer, 2], [styles.marshal, 3],
]);
// Lowest visible pixel per pose, measured from the top of each 4×4 tile.
const floor = [.96, .95, .95, .92, .96, .94, .94, .92, .96, .92, .92, .89, .96, .94, .94, .91];
let poses: HTMLImageElement | undefined;
let atlas: HTMLImageElement | undefined;

function sheet(): HTMLImageElement | undefined {
  if (!atlas && typeof Image !== 'undefined') {
    atlas = new Image();
    atlas.src = syndicate;
    poses = new Image();
    poses.src = fallSheet;
  }
  return atlas;
}

function ellipse(ctx: CanvasRenderingContext2D, x: number, y: number, rx: number, ry: number, color: string): void {
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.ellipse(x, y, rx, ry, 0, 0, TAU);
  ctx.fill();
}

function sprite(ctx: CanvasRenderingContext2D, body: Body, image: HTMLImageElement | undefined): void {
  const size = body.size;
  if (image?.naturalWidth) {
    const col = body.frame % 4;
    const row = Math.floor(body.frame / 4);
    const sx = Math.round(col * image.naturalWidth / 4);
    const sy = Math.round(row * image.naturalHeight / 4);
    const sw = Math.round((col + 1) * image.naturalWidth / 4) - sx;
    const sh = Math.round((row + 1) * image.naturalHeight / 4) - sy;
    ctx.imageSmoothingQuality = 'medium';
    ctx.drawImage(image, sx, sy, sw, sh, -size / 2, -size / 2, size, size);
    return;
  }
  const flying = body.style.lift > 0;
  ellipse(ctx, 0, flying ? 0 : size * -.09, size * (flying ? .39 : .24), size * .20, body.style.color);
  if (!flying) {
    ctx.fillStyle = '#352a37';
    ctx.fillRect(-size * .14, size * .06, size * .105, size * .40);
    ctx.fillRect(size * .035, size * .06, size * .105, size * .40);
    ellipse(ctx, 0, -size * .32, size * .13, size * .12, '#584858');
  }
}

function paint(ctx: CanvasRenderingContext2D, body: Body, elapsed: number, reduced: boolean,
  image: HTMLImageElement | undefined): void {
  const { style, size, ground, side } = body;
  const age = reduced ? elapsed : elapsed - body.delay;
  const fall = reduced ? 1 : Math.max(0, Math.min(1, age / style.duration));
  const impact = age - style.duration;
  const alpha = Math.min(1, 1 - (age - HOLD) / FADE);

  // The boots stay near their original ground contact until the weight shifts.
  // Sink the hips as the silhouette rotates, then settle the body in the road plane.
  const leaned = fall * fall * (2 - fall);
  const tilt = side * style.tilt * leaned;
  const squash = 1 - .51 * leaned;
  const airborne = style.lift > 0;
  const centerX = body.x + side * size * (style.slide * leaned + (airborne ? 0 : .30 * Math.sin(Math.abs(tilt))));
  const bounce = !reduced && impact >= 0 && impact < .18
    ? Math.sin(Math.PI * impact / .18) * (1 - impact / .18) * size * (airborne ? .12 : .035)
    : 0;
  const support = style.feet * (1 - leaned) + (airborne ? .15 : .12) * leaned;
  const centerY = ground - (support + style.lift / style.size * (1 - fall * fall)) * size - bounce;

  ctx.save();
  ctx.globalAlpha *= alpha;
  const shadowX = body.x + (centerX - body.x) * (.54 + .46 * leaned);
  ellipse(ctx, shadowX, ground, size * (.34 + .23 * leaned), size * (.086 + .032 * leaned), '#160f1b58');
  ellipse(ctx, shadowX, ground, size * (.24 + .16 * leaned), size * .058, '#160f1b69');
  if (!reduced && impact >= 0 && impact < .37) {
    const dissipate = impact / .37;
    const dustAlpha = ctx.globalAlpha;
    ctx.globalAlpha *= (1 - dissipate) ** 2;
    for (let i = 0; i < 5; i++) {
      const travel = (i - 2) * size * (.12 + dissipate * .28);
      ellipse(ctx, centerX + travel, ground - size * dissipate * (.09 + i * .025),
        size * (.055 + dissipate * .09), size * (.028 + dissipate * .039), '#efb58283');
    }
    ctx.globalAlpha = dustAlpha;
  }
  const row = drawnRows.get(style);
  if (row !== undefined && poses?.naturalWidth && age >= 0) {
    const col = fall < .24 ? 0 : fall < .52 ? 1 : fall < .85 ? 2 : 3;
    const cell = poses.naturalWidth / 4;
    const sx = Math.round(col * cell);
    const sy = Math.round(row * cell);
    ctx.translate(body.x + side * size * style.slide * leaned, ground - bounce);
    ctx.scale(side, 1);
    ctx.imageSmoothingQuality = 'medium';
    ctx.drawImage(poses, sx, sy, Math.round((col + 1) * cell) - sx, Math.round((row + 1) * cell) - sy,
      -size / 2, -size * floor[row * 4 + col], size, size);
    ctx.restore();
    return;
  }
  ctx.translate(centerX, centerY);
  ctx.scale(1, squash);
  ctx.rotate(tilt);
  sprite(ctx, body, image);
  ctx.restore();
}

export class Fallen {
  constructor() { sheet(); }

  private readonly bodies: Body[] = [];
  private cursor = 0;
  private count = 0;

  reset(): void {
    this.cursor = 0;
    this.count = 0;
  }

  ingest(state: GameState): void {
    if (!state.events.some(event => event.type === 'kill')) return;
    const hero = state.entities.find(entity => entity.kind === 'hero');
    const criticals = state.events.filter(event => event.type === 'critical' && event.pos).length;
    const step = Math.min(.058, .2 / Math.max(1, criticals - 1));
    let order = 0;
    let target: Vec2 | undefined;
    let arrival = 0;

    for (const { type, pos, data } of state.events) {
      if (type === 'critical' && pos && hero) {
        // Match the streak's scheduled impact in the Duel renderer.
        const distance = Math.hypot(pos.x - hero.pos.x, pos.y - hero.pos.y + hero.radius * 1.15);
        target = pos;
        arrival = order++ * step + .05 + distance / 9100;
      } else if (type === 'ricochet' && pos && data?.to) {
        target = data.to as Vec2;
        arrival += .045;
      }
      if (type !== 'kill' || !pos || typeof data?.id !== 'number' ||
        typeof data.radius !== 'number' || !Number.isFinite(data.radius) || data.radius <= 0) continue;
      const name = String(data.enemyType);
      const style = Object.hasOwn(styles, name) ? styles[name as keyof typeof styles] : styles.bandit;
      const phase = typeof data.phase === 'number' && Number.isInteger(data.phase)
        ? Math.max(1, Math.min(3, data.phase)) : 1;
      const delay = target?.x === pos.x && target.y === pos.y ? arrival : 0;
      this.bodies[this.cursor] = {
        style, frame: style.frame + (name === 'boss' ? phase - 1 : 0),
        x: pos.x, ground: pos.y + 1.6 * data.radius, size: style.size * data.radius / (name === 'boss' ? 16 : 12),
        side: data.id % 2 ? 1 : -1, born: state.time, delay,
      };
      this.cursor = (this.cursor + 1) % CAPACITY;
      this.count = Math.min(this.count + 1, CAPACITY);
      // Keep the arrival time for a ricochet that starts at this impact.
      if (delay > 0) target = undefined;
    }
  }

  render(ctx: CanvasRenderingContext2D, state: GameState, reduced: boolean, terminalAge: number): void {
    if (!this.count) return;
    const time = state.time + terminalAge;
    const image = sheet();
    for (let i = this.count; i > 0; i--) {
      const body = this.bodies[(this.cursor - i + CAPACITY) % CAPACITY];
      const elapsed = time - body.born;
      if (elapsed < 0 || elapsed >= HOLD + FADE + (reduced ? 0 : body.delay)) continue;
      paint(ctx, body, elapsed, reduced, image);
    }
  }
}
