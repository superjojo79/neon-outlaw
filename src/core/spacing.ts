import { clamp } from './collision';
import type { Perspective } from './perspective';
import type { Enemy, Entity } from './types';

// Favour the planned formation, but leave a clear line behind the previous
// arrivals. No extra random draws: changing a lane never changes the loot.
export function approachLane(lane: number, radius: number, group: readonly Enemy[], width: number): number {
  const edge = radius + 8;
  let choice = lane;
  let best = Infinity;
  for (const offset of [0, -56, 56, -112, 112, -168, 168, -224, 224, -280, 280]) {
    const x = clamp(lane + offset, edge, width - edge);
    let cost = Math.abs(x - lane) * .17;
    for (const other of group) {
      if (other.hp <= 0 || other.pos.y > 112) continue;
      const gap = Math.abs(other.pos.x - x);
      cost += Math.max(0, 115 - gap) * (1 - other.pos.y / 112);
    }
    if (cost < best) { best = cost; choice = x; }
  }
  return choice;
}

// Separation is measured in screen space, but applied to the simulation.
// Steering rather than rendering offsets keeps Duel, projectiles and cover in sync.
export function separateGroup(group: readonly Enemy[], cover: readonly Entity[], road: Perspective,
  width: number, dt: number): void {
  if (group.length < 2 || dt <= 0) return;
  const visible = group.filter(e => e.hp > 0 && e.pos.y >= 0).map(e => ({
    enemy: e, center: road.project(e.pos), size: e.radius * road.scale(e.pos.y), push: 0,
  }));
  for (let i = 0; i < visible.length; i++) {
    const a = visible[i];
    for (let j = i + 1; j < visible.length; j++) {
      const b = visible[j];
      const span = a.size + b.size;
      const dy = (a.center.y - b.center.y) / (1.72 * span);
      if (Math.abs(dy) >= 1) continue;
      const dx = a.center.x - b.center.x;
      const deficit = 1.18 * span * Math.sqrt(1 - dy * dy) - Math.abs(dx);
      if (deficit <= 0) continue;
      const direction = Math.sign(dx) || (a.enemy.id < b.enemy.id ? -1 : 1);
      const impulse = direction * Math.min(115, 6 * deficit);
      a.push += impulse;
      b.push -= impulse;
    }
  }

  for (const { enemy, push } of visible) {
    const { pos, radius, data, enemyType } = enemy;
    if (enemy.kind === 'boss' || enemyType === 'marshal' || data.sheltered || data.charging ||
        data.coverId != null || (data.telegraph && ['sniper', 'explosive', 'charger'].includes(enemyType))) {
      data.yieldSpeed = 0;
      continue;
    }
    const previous = Number(data.yieldSpeed ?? 0);
    const speed = previous + (clamp(push, -110, 110) - previous) * Math.min(1, dt * 13);
    const x = clamp(pos.x + speed * dt, radius, width - radius);
    if (enemyType !== 'drone' && enemyType !== 'explosive' && cover.some(c => {
      if (c.hp <= 0 || Math.abs(c.pos.y - pos.y) > radius + c.radius) return false;
      return Math.abs(x - c.pos.x) < Math.abs(pos.x - c.pos.x)
        && Math.hypot(x - c.pos.x, pos.y - c.pos.y) < radius + c.radius + 3;
    })) {
      data.yieldSpeed = 0;
      continue;
    }
    pos.x = x;
    data.yieldSpeed = speed;
  }
}
