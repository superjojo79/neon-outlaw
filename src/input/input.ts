/**
 * NEON OUTLAW — Gestion des entrées.
 * Étape 3.1 : clavier (flèches + WASD) et pointeur/tactile (drag sur le canvas).
 * Module autonome : aucune dépendance à src/game, src/core ou src/render.
 */

export interface InputVector {
  dx: number;
  dy: number;
}

export interface PointerPos {
  x: number;
  y: number;
}

/** Codes clavier physiques utilisés par le jeu (indépendants de la disposition). */
const KEY_UP = new Set(['ArrowUp', 'KeyW']);
const KEY_DOWN = new Set(['ArrowDown', 'KeyS']);
const KEY_LEFT = new Set(['ArrowLeft', 'KeyA']);
const KEY_RIGHT = new Set(['ArrowRight', 'KeyD']);
const GAME_KEYS = new Set([...KEY_UP, ...KEY_DOWN, ...KEY_LEFT, ...KEY_RIGHT]);

/** Facteur de normalisation de la diagonale (1 / √2 ≈ 0.7071). */
const DIAGONAL_FACTOR = Math.SQRT1_2;

/**
 * Gestionnaire d'entrées clavier + pointeur.
 * - Clavier : flèches et WASD, écoutés sur `window` (touches suivies dans un Set).
 * - Pointeur : drag sur le canvas, converti en coordonnées canvas (ex. 400×700)
 *   même si le canvas est redimensionné en CSS.
 */
export class InputManager {
  private readonly canvas: HTMLCanvasElement;
  private readonly keys = new Set<string>();
  private pointer: PointerPos | null = null;
  private activePointerId: number | null = null;
  private disposed = false;

  constructor(canvas: HTMLCanvasElement) {
    this.canvas = canvas;

    window.addEventListener('keydown', this.onKeyDown);
    window.addEventListener('keyup', this.onKeyUp);
    window.addEventListener('blur', this.onBlur);

    canvas.addEventListener('pointerdown', this.onPointerDown);
    canvas.addEventListener('lostpointercapture', this.onLostPointerCapture);
    window.addEventListener('pointermove', this.onPointerMove);
    window.addEventListener('pointerup', this.onPointerUp);
    window.addEventListener('pointercancel', this.onPointerCancel);
  }

  /** Retourne la direction courante (dx, dy dans {-1, 0, 1}, diagonale normalisée). */
  getDirection(): InputVector {
    let dx = 0;
    let dy = 0;

    for (const code of this.keys) {
      if (KEY_LEFT.has(code)) dx -= 1;
      else if (KEY_RIGHT.has(code)) dx += 1;
      else if (KEY_UP.has(code)) dy -= 1;
      else if (KEY_DOWN.has(code)) dy += 1;
    }

    if (dx !== 0 && dy !== 0) {
      dx *= DIAGONAL_FACTOR;
      dy *= DIAGONAL_FACTOR;
    }

    return { dx, dy };
  }

  /** Retourne la position du pointeur pendant un drag, ou `null` hors drag. */
  getPointer(): PointerPos | null {
    return this.pointer ? { x: this.pointer.x, y: this.pointer.y } : null;
  }

  /** Annule le pointeur courant (et met fin au drag en cours, le cas échéant). */
  clearPointer(): void {
    this.pointer = null;
    if (this.activePointerId !== null) {
      const pointerId = this.activePointerId;
      this.activePointerId = null;
      this.releaseCapture(pointerId);
    }
  }

  /** Retire tous les listeners et réinitialise l'état. */
  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;

    window.removeEventListener('keydown', this.onKeyDown);
    window.removeEventListener('keyup', this.onKeyUp);
    window.removeEventListener('blur', this.onBlur);

    this.canvas.removeEventListener('pointerdown', this.onPointerDown);
    this.canvas.removeEventListener('lostpointercapture', this.onLostPointerCapture);
    window.removeEventListener('pointermove', this.onPointerMove);
    window.removeEventListener('pointerup', this.onPointerUp);
    window.removeEventListener('pointercancel', this.onPointerCancel);

    this.clearPointer();
    this.keys.clear();
  }

  private readonly onKeyDown = (e: KeyboardEvent): void => {
    if (!GAME_KEYS.has(e.code)) return;
    e.preventDefault();
    this.keys.add(e.code);
  };

  private readonly onKeyUp = (e: KeyboardEvent): void => {
    if (!GAME_KEYS.has(e.code)) return;
    e.preventDefault();
    this.keys.delete(e.code);
  };

  private readonly onBlur = (): void => {
    // Évite les touches « bloquées » si la fenêtre perd le focus pendant un appui.
    this.keys.clear();
    this.clearPointer();
  };

  private readonly onPointerDown = (e: PointerEvent): void => {
    // Un seul pointeur actif à la fois (le pointeur primaire / bouton gauche).
    if (!e.isPrimary) return;
    if (e.pointerType === 'mouse' && e.button !== 0) return;

    this.activePointerId = e.pointerId;
    this.pointer = this.toCanvasPos(e);

    try {
      this.canvas.setPointerCapture(e.pointerId);
    } catch {
      // Capture indisponible : les listeners sur `window` suffisent.
    }
  };

  private readonly onPointerMove = (e: PointerEvent): void => {
    if (this.activePointerId === null || e.pointerId !== this.activePointerId) return;
    this.pointer = this.toCanvasPos(e);
  };

  private readonly onPointerUp = (e: PointerEvent): void => {
    if (this.activePointerId === null || e.pointerId !== this.activePointerId) return;
    this.endDrag(e.pointerId);
  };

  private readonly onPointerCancel = (e: PointerEvent): void => {
    if (this.activePointerId === null || e.pointerId !== this.activePointerId) return;
    this.endDrag(e.pointerId);
  };

  private readonly onLostPointerCapture = (e: PointerEvent): void => {
    if (this.activePointerId === null || e.pointerId !== this.activePointerId) return;
    this.activePointerId = null;
    this.pointer = null;
  };

  private endDrag(pointerId: number): void {
    this.activePointerId = null;
    this.pointer = null;
    this.releaseCapture(pointerId);
  }

  private releaseCapture(pointerId: number): void {
    try {
      if (this.canvas.hasPointerCapture(pointerId)) {
        this.canvas.releasePointerCapture(pointerId);
      }
    } catch {
      // Rien à faire si la capture n'existe plus.
    }
  }

  /** Convertit les coordonnées client en coordonnées de l'espace canvas (width×height). */
  private toCanvasPos(e: PointerEvent): PointerPos {
    const rect = this.canvas.getBoundingClientRect();
    const scaleX = rect.width > 0 ? this.canvas.width / rect.width : 1;
    const scaleY = rect.height > 0 ? this.canvas.height / rect.height : 1;

    return {
      x: (e.clientX - rect.left) * scaleX,
      y: (e.clientY - rect.top) * scaleY,
    };
  }
}
