interface Point { x: number; y: number }

const MOVEMENT: Readonly<Record<string, Point>> = {
  ArrowLeft: { x: -1, y: 0 }, KeyA: { x: -1, y: 0 },
  ArrowRight: { x: 1, y: 0 },
  ArrowUp: { x: 0, y: -1 }, KeyW: { x: 0, y: -1 },
  ArrowDown: { x: 0, y: 1 }, KeyS: { x: 0, y: 1 },
};

interface Drag {
  id: number;
  last: Point;
  target: Point;
}

export class InputManager {
  private keys = new Set<string>();
  private drag: Drag | null = null;

  constructor(
    private readonly canvas: HTMLCanvasElement,
    private readonly heroPosition: () => (Point & { radius: number }) | null,
    private readonly width: number,
    private readonly height: number,
    private readonly markIfDueling: (point: Point) => boolean,
    private readonly constrain?: (point: Point, radius: number) => Point,
    private readonly top: () => number = () => 0,
  ) {
    window.addEventListener('keydown', (event) => {
      if (!MOVEMENT[event.code] || event.altKey || event.ctrlKey || event.metaKey || !heroPosition()) return;
      event.preventDefault();
      this.keys.add(event.code);
    });
    window.addEventListener('keyup', (event) => this.keys.delete(event.code));
    window.addEventListener('blur', () => this.clear());
    canvas.addEventListener('pointerdown', (event) => this.begin(event));
    window.addEventListener('pointermove', (event) => this.move(event));
    window.addEventListener('pointerup', (event) => this.end(event));
    window.addEventListener('pointercancel', (event) => this.end(event));
    canvas.addEventListener('lostpointercapture', (event) => this.end(event));
  }

  getDirection(): { dx: number; dy: number } {
    let x = 0;
    let y = 0;
    for (const key of this.keys) {
      x += MOVEMENT[key].x;
      y += MOVEMENT[key].y;
    }
    const magnitude = Math.hypot(x, y) || 1;
    return { dx: x / magnitude, dy: y / magnitude };
  }

  getPointer(): Point | null {
    return this.drag?.target ?? null;
  }

  clear(): void {
    this.keys.clear();
    this.clearPointer();
  }

  clearPointer(): void {
    const id = this.drag?.id;
    this.drag = null;
    if (id !== undefined && this.canvas.hasPointerCapture(id)) this.canvas.releasePointerCapture(id);
  }

  private begin(event: PointerEvent): void {
    if (event.pointerType === 'mouse' && event.button !== 0) return;
    const point = this.point(event);
    if (this.markIfDueling(point)) return;
    const hero = this.heroPosition();
    if (!hero || this.drag) return;
    this.drag = { id: event.pointerId, last: point, target: { x: hero.x, y: hero.y } };
    try {
      this.canvas.setPointerCapture(event.pointerId);
    } catch {
      // Window listeners also handle gestures without pointer capture.
    }
  }

  private move(event: PointerEvent): void {
    const drag = this.drag;
    const hero = this.heroPosition();
    if (!hero || !drag || drag.id !== event.pointerId) return;
    const point = this.point(event);
    const x = drag.target.x + point.x - drag.last.x;
    const y = drag.target.y + point.y - drag.last.y;
    drag.target.x = Math.max(hero.radius, Math.min(this.width - hero.radius, x));
    drag.target.y = Math.max(hero.radius, Math.min(this.height - hero.radius, y));
    if (this.constrain) drag.target = this.constrain(drag.target, hero.radius);
    drag.last = point;
  }

  private end(event: PointerEvent): void {
    if (this.drag?.id === event.pointerId) this.clearPointer();
  }

  private point(event: PointerEvent): Point {
    const rect = this.canvas.getBoundingClientRect();
    const scale = this.width / rect.width;
    return {
      x: (event.clientX - rect.left) * scale,
      y: (event.clientY - rect.top) * scale + this.top(),
    };
  }
}
