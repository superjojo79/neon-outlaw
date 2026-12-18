/**
 * NEON OUTLAW — Audio.
 * Étape 3.2 : stub audio WebAudio synthétique (aucun fichier asset son/musique fourni).
 * Module autonome : aucune dépendance à src/game, src/core ou src/render.
 *
 * L'AudioContext est créé PARESSEUSEMENT au premier `play()` : les navigateurs
 * bloquent l'audio tant que l'utilisateur n'a pas interagi avec la page.
 * Tous les échecs (API absente, contexte refusé, etc.) sont silencieux.
 */

export type SoundEffect = 'shoot' | 'hit' | 'pickup' | 'levelComplete' | 'gameOver';

/** Clé de persistance du mute dans localStorage. */
const MUTE_STORAGE_KEY = 'neon-outlaw-muted';

/** Durée de l'attaque d'enveloppe (s) : évite les clics au démarrage du son. */
const ATTACK = 0.008;

/** Gain de crête par défaut (volume modéré). */
const DEFAULT_PEAK = 0.06;

/** Description d'une note synthétique (fréquence glissante sur `duration`). */
interface ToneSpec {
  /** Forme d'onde de l'oscillateur. */
  type: OscillatorType;
  /** Fréquence de départ (Hz). */
  from: number;
  /** Fréquence d'arrivée (Hz) ; égale à `from` pour une note tenue. */
  to: number;
  /** Durée totale (s), enveloppe comprise. */
  duration: number;
  /** Décalage de départ par rapport au présent (s), pour les arpèges. */
  delay?: number;
  /** Gain de crête (0-1). */
  peak?: number;
}

/** Récupère l'état mute persisté, sans jamais planter si localStorage est absent. */
function loadMuted(): boolean {
  try {
    if (typeof localStorage === 'undefined') return false;
    return localStorage.getItem(MUTE_STORAGE_KEY) === 'true';
  } catch {
    return false;
  }
}

/** Persiste l'état mute, sans jamais planter si localStorage est absent/refusé. */
function persistMuted(muted: boolean): void {
  try {
    if (typeof localStorage === 'undefined') return;
    localStorage.setItem(MUTE_STORAGE_KEY, muted ? 'true' : 'false');
  } catch {
    // Stockage indisponible (mode privé, quota…) : on ignore.
  }
}

/**
 * Gestionnaire audio minimal.
 * Génère des bips synthétiques à la volée : aucun asset requis.
 */
export class AudioManager {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private _muted: boolean;
  private disposed = false;

  constructor() {
    this._muted = loadMuted();
  }

  /** Indique si le son est coupé. */
  get muted(): boolean {
    return this._muted;
  }

  /** Coupe ou rétablit le son (persisté dans localStorage si disponible). */
  setMuted(muted: boolean): void {
    this._muted = muted;

    if (this.ctx && this.master) {
      try {
        this.master.gain.setValueAtTime(muted ? 0 : 1, this.ctx.currentTime);
      } catch {
        // Contexte fermé/invalide : rien à faire.
      }
    }

    persistMuted(muted);
  }

  /** Joue un effet sonore. No-op silencieux si le son est coupé ou l'API absente. */
  play(effect: SoundEffect): void {
    if (this._muted || this.disposed) return;

    const ctx = this.ensureContext();
    if (!ctx) return;

    // Un contexte créé avant interaction peut être suspendu : on tente de le réveiller.
    if (ctx.state === 'suspended') {
      try {
        void ctx.resume().catch(() => {
          // Reprise refusée : le son restera muet, sans erreur.
        });
      } catch {
        // `resume` indisponible : on continue quand même.
      }
    }

    try {
      switch (effect) {
        case 'shoot':
          // Carré aigu court, descendant.
          this.tone({ type: 'square', from: 880, to: 440, duration: 0.12 });
          break;
        case 'hit':
          // Saw court et grave.
          this.tone({ type: 'sawtooth', from: 220, to: 110, duration: 0.15, peak: 0.07 });
          break;
        case 'pickup':
          // Triangle montant, brillant.
          this.tone({ type: 'triangle', from: 660, to: 1320, duration: 0.12 });
          break;
        case 'levelComplete':
          // Arpège majeur de 3 notes.
          this.tone({ type: 'triangle', from: 523.25, to: 523.25, duration: 0.1, delay: 0 });
          this.tone({ type: 'triangle', from: 659.25, to: 659.25, duration: 0.1, delay: 0.1 });
          this.tone({ type: 'triangle', from: 783.99, to: 783.99, duration: 0.16, delay: 0.2 });
          break;
        case 'gameOver':
          // Note descendante grave, plus longue.
          this.tone({ type: 'sawtooth', from: 220, to: 55, duration: 0.6, peak: 0.08 });
          break;
      }
    } catch {
      // Toute erreur WebAudio est ignorée : l'audio ne doit jamais casser le jeu.
    }
  }

  /** Ferme l'AudioContext et libère les références. */
  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;

    const ctx = this.ctx;
    this.ctx = null;
    this.master = null;

    if (ctx && ctx.state !== 'closed') {
      try {
        void ctx.close().catch(() => {
          // Fermeture déjà en cours : on ignore.
        });
      } catch {
        // Contexte invalide : on ignore.
      }
    }
  }

  /** Crée le contexte audio au premier besoin ; retourne `null` si indisponible. */
  private ensureContext(): AudioContext | null {
    if (this.ctx) return this.ctx;
    if (this.disposed) return null;
    if (typeof window === 'undefined') return null;

    try {
      const Ctor =
        window.AudioContext ??
        (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (!Ctor) return null;

      const ctx = new Ctor();
      const master = ctx.createGain();
      master.gain.value = this._muted ? 0 : 1;
      master.connect(ctx.destination);

      this.ctx = ctx;
      this.master = master;
      return ctx;
    } catch {
      return null;
    }
  }

  /** Programme une note : oscillateur + enveloppe de gain, auto-nettoyée à la fin. */
  private tone(spec: ToneSpec): void {
    const ctx = this.ctx;
    const master = this.master;
    if (!ctx || !master) return;

    const start = ctx.currentTime + (spec.delay ?? 0);
    const end = start + spec.duration;
    const peak = spec.peak ?? DEFAULT_PEAK;

    const osc = ctx.createOscillator();
    const gain = ctx.createGain();

    osc.type = spec.type;
    osc.frequency.setValueAtTime(spec.from, start);
    if (spec.to !== spec.from) {
      osc.frequency.linearRampToValueAtTime(spec.to, end);
    }

    // Enveloppe : montée rapide puis retour à ~0 (évite les clics).
    gain.gain.setValueAtTime(0.0001, start);
    gain.gain.linearRampToValueAtTime(peak, start + ATTACK);
    gain.gain.linearRampToValueAtTime(0.0001, end);

    osc.connect(gain);
    gain.connect(master);

    osc.onended = (): void => {
      osc.disconnect();
      gain.disconnect();
    };

    osc.start(start);
    osc.stop(end + 0.02);
  }
}
