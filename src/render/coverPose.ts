import { clamp } from '../core/collision';
import type { CoverPhase, CoverSide } from '../core/tactics';

export interface CoverPose {
  phase: CoverPhase | 'none';
  side: CoverSide;
  crouch: number;
}

export function readCoverPose(enemy: { data: Record<string, unknown> }): CoverPose {
  const { coverPhase, coverSide, coverCrouch } = enemy.data;
  const phase = coverPhase === 'approach' || coverPhase === 'shelter' || coverPhase === 'peek' || coverPhase === 'fire'
    ? coverPhase : 'none';
  const side = coverSide === -1 || coverSide === 1 ? coverSide : 0;
  const amount = typeof coverCrouch === 'number' && Number.isFinite(coverCrouch) ? clamp(coverCrouch, 0, 1) : 0;
  const crouch = phase === 'fire' ? 0 : amount * amount * (3 - 2 * amount);
  return { phase, side, crouch };
}
