export type Intensity = 0 | 1 | 2;

const RISE = [3, 5] as const;
// Un seuil différent pour redescendre évite les allers-retours entre deux tirs.
const MARGIN = 2;
const CALM_SECONDS = 4;

/** Convertit la pression du combat en trois paliers musicaux. */
export class Tension {
  private calmSince: number | null = null;
  private value: Intensity = 0;

  get level(): Intensity {
    return this.value;
  }

  reset(): void {
    this.value = 0;
    this.calmSince = null;
  }

  update(pressure: number, now: number): Intensity {
    const wanted: Intensity = pressure >= RISE[1] ? 2 : pressure >= RISE[0] ? 1 : 0;
    if (wanted > this.value) {
      this.value = wanted;
      this.calmSince = null;
    } else if (this.value === 0 || pressure > RISE[this.value - 1] - MARGIN) {
      this.calmSince = null;
    } else {
      this.calmSince ??= now;
      if (now - this.calmSince >= CALM_SECONDS) {
        this.value = this.value === 2 ? 1 : 0;
        this.calmSince = null;
      }
    }
    return this.value;
  }
}
