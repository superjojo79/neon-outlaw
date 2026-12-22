// The scene is painted and simulated on 400 × 700. Taller screens reveal more
// sky above it and more ground below it, always at one uniform scale.
export const SCENE_WIDTH = 400;
export const SCENE_HEIGHT = 700;
export const MAX_FOREGROUND = 72;

export interface Viewport {
  /** First visible scene row, zero or negative. */
  top: number;
  /** Row just below the last visible one, at least the scene height. */
  bottom: number;
}

export const SCENE_VIEW: Viewport = { top: 0, bottom: SCENE_HEIGHT };

/** The first rows go below Vesper to clear her boots and the buttons. */
export function fitViewport(width: number, height: number): Viewport {
  if (!(width > 0) || !(height > 0)) return SCENE_VIEW;
  const extra = Math.max(0, height * SCENE_WIDTH / width - SCENE_HEIGHT);
  const below = Math.min(extra, 12 + extra * .3, MAX_FOREGROUND);
  return { top: below - extra, bottom: SCENE_HEIGHT + below };
}
