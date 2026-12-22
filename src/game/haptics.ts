import type { WeaponId } from '../core/types';

const STORAGE_KEY = 'neon-outlaw-haptics';

export class Haptics {
  private enabled = false;
  private foreground = true;
  private lastPulse = -Infinity;
  private lastShot = -Infinity;

  constructor() {
    try { this.enabled = localStorage.getItem(STORAGE_KEY) === 'on'; } catch { /* Storage can be unavailable in private contexts. */ }
  }

  get isEnabled(): boolean { return this.enabled; }

  toggle(): void {
    this.enabled = !this.enabled;
    try { localStorage.setItem(STORAGE_KEY, this.enabled ? 'on' : 'off'); } catch { /* Keep the in-session setting. */ }
    if (!this.enabled) this.stop();
  }

  setForeground(active: boolean): void {
    this.foreground = active;
    if (!active) this.stop();
  }

  pulse(kind: 'duel' | 'damage', playing: boolean): void {
    if (!this.enabled || !this.foreground || !playing || typeof navigator.vibrate !== 'function') return;
    const now = performance.now();
    if (now - this.lastPulse < 250) return;
    this.lastPulse = now;
    try { navigator.vibrate(kind === 'duel' ? [35, 25, 55] : 70); } catch { /* Haptics may be blocked by the host. */ }
  }

  shot(weapon: WeaponId, playing: boolean): void {
    if (!this.enabled || !this.foreground || !playing || typeof navigator.vibrate !== 'function') return;
    const now = performance.now();
    if (now - this.lastPulse < 250 || now - this.lastShot < 160) return;
    this.lastShot = now;
    try { navigator.vibrate({ revolver: 12, dual: 8, shotgun: 24, carbine: 17 }[weapon]); } catch { /* Optional. */ }
  }

  private stop(): void {
    try { navigator.vibrate?.(0); } catch { /* The host may deny vibration. */ }
  }
}
