const DEAD_ZONE = .28;

/** On-screen aiming stick, independent of the pointer that moves Vesper. */
export class AimStick {
  private pointer: number | null = null;
  private vector: { x: number; y: number } | null = null;

  constructor(private readonly base: HTMLElement, private readonly knob: HTMLElement) {
    base.addEventListener('pointerdown', (event) => {
      if (this.pointer !== null || (event.pointerType === 'mouse' && event.button !== 0)) return;
      event.preventDefault();
      this.pointer = event.pointerId;
      try { base.setPointerCapture(event.pointerId); } catch { /* Window listeners still follow the gesture. */ }
      this.move(event);
    });
    window.addEventListener('pointermove', (event) => this.move(event));
    for (const type of ['pointerup', 'pointercancel'] as const) {
      window.addEventListener(type, (event) => { if (event.pointerId === this.pointer) this.clear(); });
    }
    base.addEventListener('lostpointercapture', (event) => { if (event.pointerId === this.pointer) this.clear(); });
    window.addEventListener('blur', () => this.clear());
  }

  /** Screen direction, or null at rest and inside the dead zone. */
  get direction(): Readonly<{ x: number; y: number }> | null { return this.vector; }

  clear(): void {
    this.pointer = null;
    this.vector = null;
    this.knob.style.transform = '';
  }

  private move(event: PointerEvent): void {
    if (event.pointerId !== this.pointer) return;
    const rect = this.base.getBoundingClientRect();
    const reach = rect.width / 2;
    if (reach <= 0) return;
    let x = (event.clientX - rect.left) / reach - 1;
    let y = (event.clientY - rect.top) / reach - 1;
    const length = Math.hypot(x, y);
    if (length > 1) { x /= length; y /= length; }
    this.vector = length < DEAD_ZONE ? null : { x, y };
    this.knob.style.transform = `translate(${x * reach * .6}px, ${y * reach * .6}px)`;
  }
}
