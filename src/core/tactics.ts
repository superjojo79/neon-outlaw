import { clamp, distance } from './collision';
import type { Enemy, Entity, Hero, Vec2 } from './types';

const APPROACH_TIME = 2.8;
const SHELTER_TIME = 0.6;
const PEEK_TIME = 2.2;
const COVER_COOLDOWN = 2;
const SIDE_ACCELERATION = 360;
const ARRIVAL = 5;

export type CoverPhase = 'approach' | 'shelter' | 'peek' | 'fire';
export type CoverSide = -1 | 0 | 1;

interface CoverPlan {
  id: number;
  hide: Vec2;
  peek: Vec2;
  phase: CoverPhase;
  side: CoverSide;
  remaining: number;
}

interface Movement {
  age: number;
  originX: number;
  coverCooldown: number;
  plan?: CoverPlan;
  detour?: { id: number; x: number };
}

const movements = new WeakMap<Enemy, Movement>();

function laneX(enemy: Enemy, width: number, x: number): number {
  return clamp(x, enemy.radius, width - enemy.radius);
}

function freeVelocity(enemy: Enemy, hero: Hero, movement: Movement): number {
  const { age, originX } = movement;
  const phase = enemy.id * 2.39996;
  switch (enemy.enemyType) {
    case 'rider':
      return (originX + Math.sin(age * 2.1 + phase) * 62 - enemy.pos.x) * 2.3;
    case 'enforcer':
      return clamp((hero.pos.x - enemy.pos.x) * 0.22, -28, 28);
    case 'robot':
      return (originX + Math.sin(age * 1.25 + phase) * 14 - enemy.pos.x) * 2;
    case 'sniper':
      return (originX + Math.sin(age * 1.5 + phase) * 19 - enemy.pos.x) * 2;
    default:
      return (originX + Math.sin(age * 1.85 + phase) * 26 - enemy.pos.x) * 2;
  }
}

function flankX(enemy: Enemy, obstacle: Entity, width: number, x = enemy.pos.x): number {
  const margin = obstacle.radius + enemy.radius + 13;
  const left = obstacle.pos.x - margin;
  const right = obstacle.pos.x + margin;
  if (left < enemy.radius) return laneX(enemy, width, right);
  if (right > width - enemy.radius) return laneX(enemy, width, left);
  return x < obstacle.pos.x ? left : right;
}

function findCover(enemy: Enemy, enemies: readonly Enemy[], cover: readonly Entity[], hero: Hero, width: number): CoverPlan | undefined {
  let plan: CoverPlan | undefined;
  let best = Infinity;
  for (const obstacle of cover) {
    if (obstacle.hp <= 0 || obstacle.pos.y + 36 >= hero.pos.y ||
        enemies.some(other => other !== enemy && other.hp > 0 && other.data.coverId === obstacle.id)) continue;
    const dx = obstacle.pos.x - hero.pos.x;
    const dy = obstacle.pos.y - hero.pos.y;
    const standOff = obstacle.radius + enemy.radius + 10;
    const scale = standOff / Math.hypot(dx, dy);
    const hide = { x: laneX(enemy, width, obstacle.pos.x + dx * scale), y: obstacle.pos.y + dy * scale };
    const reach = distance(enemy.pos, hide);
    if (hide.y < enemy.pos.y || reach > Math.min(115, enemy.speed * 1.45) || reach >= best) continue;
    const peek = { x: flankX(enemy, obstacle, width, hide.x), y: hide.y };
    if (Math.abs(peek.x - obstacle.pos.x) < obstacle.radius + enemy.radius) continue;
    if ((peek.x - obstacle.pos.x) * (hide.x - obstacle.pos.x) < 0 &&
        obstacle.pos.y - hide.y < obstacle.radius + enemy.radius + 3) continue;
    plan = {
      id: obstacle.id, hide, peek, phase: 'approach',
      side: peek.x < obstacle.pos.x ? -1 : 1,
      remaining: APPROACH_TIME,
    };
    best = reach;
  }
  return plan;
}

function updateCoverPose(enemy: Enemy, plan: CoverPlan | undefined, dt: number): void {
  const previous = Number(enemy.data.coverCrouch ?? 0);
  let target = 0;
  if (plan?.phase === 'approach') {
    target = 0.65 * clamp((45 - distance(enemy.pos, plan.hide)) / (45 - ARRIVAL), 0, 1);
  } else if (plan?.phase === 'shelter') {
    target = 1;
  } else if (plan?.phase === 'peek') {
    // Stand during the last part of the lateral exit, even if the fire timer is already due.
    target = clamp((distance(enemy.pos, plan.peek) - ARRIVAL) / 18, 0, 1);
  }
  const blended = previous + clamp(target - previous, -dt * 6, dt * 5);
  const crouch = plan?.phase === 'peek' ? Math.min(target, blended) : blended;
  enemy.data.coverCrouch = crouch;
  if (plan) {
    enemy.data.coverPhase = plan.phase;
    enemy.data.coverSide = plan.side;
  } else if (crouch === 0) {
    delete enemy.data.coverCrouch;
    delete enemy.data.coverSide;
  }
  if (!plan) delete enemy.data.coverPhase;
}

function updateCover(enemy: Enemy, enemies: readonly Enemy[], cover: readonly Entity[], hero: Hero, width: number, dt: number, movement: Movement): Vec2 | undefined {
  movement.coverCooldown = Math.max(0, movement.coverCooldown - dt);
  let plan = movement.plan;
  if (plan) {
    plan.remaining -= dt;
    if (!cover.some(obstacle => obstacle.id === plan?.id && obstacle.hp > 0)) {
      plan = undefined;
    } else if (plan.phase === 'approach' && distance(enemy.pos, plan.hide) <= ARRIVAL) {
      plan.phase = 'shelter';
      plan.remaining = SHELTER_TIME;
    } else if (plan.phase === 'shelter' && plan.remaining <= 0) {
      plan.phase = 'peek';
      plan.remaining = PEEK_TIME;
    } else if (plan.phase === 'peek' && distance(enemy.pos, plan.peek) <= ARRIVAL) {
      plan.phase = 'fire';
      plan.remaining = 0.4;
      enemy.data.fireIn = Math.min(Number(enemy.data.fireIn ?? 0.25), 0.25);
    } else if (plan.remaining <= 0) {
      plan = undefined;
    }

    if (!plan) movement.coverCooldown = COVER_COOLDOWN;
  } else if (movement.coverCooldown === 0 && ['bandit', 'robot', 'enforcer'].includes(enemy.enemyType)) {
    plan = findCover(enemy, enemies, cover, hero, width);
  }
  movement.plan = plan;
  if (!plan) {
    delete enemy.data.coverId;
    enemy.data.sheltered = false;
    return undefined;
  }
  enemy.data.coverId = plan.id;
  enemy.data.sheltered = plan.phase === 'shelter' || plan.phase === 'peek';
  return plan.phase === 'approach' || plan.phase === 'shelter' ? plan.hide : plan.peek;
}

function detour(enemy: Enemy, cover: readonly Entity[], width: number, movement: Movement): Entity | undefined {
  const previous = cover.find(obstacle => obstacle.id === movement.detour?.id && obstacle.hp > 0);
  if (previous && enemy.pos.y < previous.pos.y + previous.radius + enemy.radius + 8) return previous;
  movement.detour = undefined;
  let nearest: Entity | undefined;
  for (const obstacle of cover) {
    const dy = obstacle.pos.y - enemy.pos.y;
    const margin = obstacle.radius + enemy.radius + 10;
    if (obstacle.hp <= 0 || dy < -margin || dy > margin + enemy.speed * 0.6 ||
        Math.abs(obstacle.pos.x - enemy.pos.x) > margin || (nearest && obstacle.pos.y >= nearest.pos.y)) continue;
    nearest = obstacle;
  }
  if (nearest) movement.detour = { id: nearest.id, x: flankX(enemy, nearest, width) };
  return nearest;
}

function clearMovement(enemy: Enemy, cover: readonly Entity[], axis: keyof Vec2, amount: number): number {
  const cross = axis === 'x' ? 'y' : 'x';
  const start = enemy.pos[axis];
  let end = start + amount;
  for (const obstacle of cover) {
    const radius = obstacle.radius + enemy.radius + 1;
    const offset = obstacle.pos[cross] - enemy.pos[cross];
    if (obstacle.hp <= 0 || Math.abs(offset) >= radius) continue;
    const reach = Math.sqrt(radius * radius - offset * offset);
    const center = obstacle.pos[axis];
    if (amount > 0 && start <= center) end = Math.min(end, Math.max(start, center - reach));
    if (amount < 0 && start >= center) end = Math.max(end, Math.min(start, center + reach));
  }
  return end;
}

export function moveGround(enemy: Enemy, enemies: readonly Enemy[], cover: readonly Entity[], hero: Hero, width: number, dt: number): void {
  if (dt <= 0 || enemy.speed <= 0 || (enemy.enemyType === 'sniper' && enemy.data.telegraph)) return;
  let movement = movements.get(enemy);
  if (!movement) {
    movement = { age: 0, originX: Number(enemy.data.originX ?? enemy.pos.x), coverCooldown: 0 };
    movements.set(enemy, movement);
  }
  movement.age += dt;
  const target = updateCover(enemy, enemies, cover, hero, width, dt, movement);
  let vx = freeVelocity(enemy, hero, movement);
  let vy = enemy.speed;
  const lateralLimit = enemy.enemyType === 'rider' ? enemy.speed * 1.45 : enemy.speed * 0.85;
  if (movement.plan?.phase === 'shelter') {
    vx = 0;
    vy = 0;
  } else if (target) {
    movement.detour = undefined;
    vx = (target.x - enemy.pos.x) * 6;
    vy = clamp((target.y - enemy.pos.y) * 6, -enemy.speed, enemy.speed);
  } else {
    const obstacle = detour(enemy, cover, width, movement);
    if (obstacle && movement.detour) {
      const gap = Math.abs(obstacle.pos.x - enemy.pos.x) - obstacle.radius - enemy.radius;
      vx = (movement.detour.x - enemy.pos.x) * 6;
      if (gap < 7) vy = Math.min(vy, Math.max(0, (obstacle.pos.y - enemy.pos.y - obstacle.radius - enemy.radius - 6) * 5));
    }
  }
  const desiredX = clamp(vx, -lateralLimit, lateralLimit);
  enemy.vel.x += clamp(desiredX - enemy.vel.x, -SIDE_ACCELERATION * dt, SIDE_ACCELERATION * dt);
  enemy.vel.y = vy;
  enemy.pos.x = laneX(enemy, width, clearMovement(enemy, cover, 'x', enemy.vel.x * dt));
  enemy.pos.y = clearMovement(enemy, cover, 'y', vy * dt);
  updateCoverPose(enemy, movement.plan, dt);
}
