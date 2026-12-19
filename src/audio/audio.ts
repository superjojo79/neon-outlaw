import western from './red-mesa.mp3';

export type SoundEffect = 'shoot' | 'hit' | 'pickup' | 'levelComplete' | 'gameOver' | 'special' | 'boss' | 'duel' | 'critical';

interface Tone {
  wave: OscillatorType;
  frequency: number;
  end?: number;
  duration: number;
  volume: number;
  delay?: number;
}

const EFFECTS: Record<SoundEffect, Tone[]> = {
  duel: [
    { wave: 'sine', frequency: 790, end: 380, duration: .65, volume: .12 },
    { wave: 'sine', frequency: 1180, end: 571, duration: .8, volume: .055 },
  ],
  critical: [{ wave: 'triangle', frequency: 172, end: 35, duration: .3, volume: .22 }],
  shoot: [{ wave: 'triangle', frequency: 154, end: 48, duration: .092, volume: .1 }],
  hit: [{ wave: 'triangle', frequency: 175, end: 48, duration: .17, volume: .12 }],
  pickup: [
    { wave: 'sine', frequency: 480, end: 720, duration: .11, volume: .07 },
    { wave: 'triangle', frequency: 960, duration: .095, volume: .045, delay: .062 },
  ],
  levelComplete: [220, 277.18, 329.63, 440].map((frequency, index) => ({
    wave: 'triangle', frequency, duration: .36, volume: .075, delay: index * .093,
  })),
  gameOver: [{ wave: 'sawtooth', frequency: 110, end: 43, duration: .54, volume: .065 }],
  special: [
    { wave: 'triangle', frequency: 88, end: 460, duration: .23, volume: .18 },
    { wave: 'sine', frequency: 420, end: 77, duration: .48, volume: .12, delay: .09 },
  ],
  boss: [{ wave: 'sawtooth', frequency: 70, end: 62, duration: .58, volume: .09 }],
};

function option(key: string): boolean {
  try {
    return localStorage.getItem('neon-outlaw-' + key) !== 'true';
  } catch {
    return true;
  }
}

function persist(key: string, value: boolean): void {
  try {
    localStorage.setItem('neon-outlaw-' + key, String(!value));
  } catch {
    // The preference remains usable in this session.
  }
}

export class AudioManager {
  private context: AudioContext | null = null;
  private effectsBus: GainNode | null = null;
  private musicBus: GainNode | null = null;
  private filter: BiquadFilterNode | null = null;
  private track: HTMLAudioElement | null = null;
  private noise: AudioBuffer | null = null;
  private lastCritical = -1;
  private lastShot = -1;
  private foreground = true;
  effectsEnabled = option('muted');
  musicEnabled = option('music-muted');

  unlock(): void {
    try {
      if (!this.context) {
        this.context = new AudioContext();
        this.effectsBus = this.context.createGain();
        this.musicBus = this.context.createGain();
        this.effectsBus.connect(this.context.destination);
        this.filter = this.context.createBiquadFilter();
        this.filter.frequency.value = 18000;
        this.musicBus.connect(this.filter).connect(this.context.destination);
        const track = new Audio(western);
        track.loop = true;
        this.context.createMediaElementSource(track).connect(this.musicBus);
        this.track = track;
        this.updateBuses();
      }
      this.syncTrack();
      if (this.foreground && this.context.state !== 'running') void this.context.resume().catch(() => undefined);
    } catch {
      // Audio is optional on devices without Web Audio support.
    }
  }

  toggleEffects(): void {
    this.effectsEnabled = !this.effectsEnabled;
    persist('muted', this.effectsEnabled);
    this.updateBuses();
  }

  toggleMusic(): void {
    this.musicEnabled = !this.musicEnabled;
    persist('music-muted', this.musicEnabled);
    this.updateBuses();
  }

  setForeground(foreground: boolean): void {
    this.foreground = foreground;
    this.syncTrack();
    const action = foreground ? this.context?.resume() : this.context?.suspend();
    void action?.catch(() => undefined);
  }

  play(effect: SoundEffect): void {
    const context = this.context;
    if (!context || context.state !== 'running' || !this.effectsEnabled || !this.effectsBus) return;
    const time = context.currentTime;
    if (effect === 'shoot') {
      if (time - this.lastShot < .11) return;
      this.lastShot = time;
    }
    if (effect === 'critical') {
      if (time - this.lastCritical < .05) return;
      this.lastCritical = time;
    }
    if (effect === 'shoot' || effect === 'critical' || effect === 'hit') {
      this.percussion(context, this.effectsBus, effect === 'critical');
    }
    for (const spec of EFFECTS[effect]) this.tone(spec, time + (spec.delay ?? 0), this.effectsBus);
  }

  tick(active: boolean, dueling = false): void {
    const context = this.context;
    const bus = this.musicBus;
    if (!context || !bus || context.state !== 'running') return;
    const now = context.currentTime;
    this.filter?.frequency.setTargetAtTime(dueling ? 650 : 18000, now, .08);
    bus.gain.setTargetAtTime(this.musicEnabled ? (dueling ? .23 : active ? .56 : .17) : 0, now, .05);
  }

  private syncTrack(): void {
    if (!this.track) return;
    if (!this.foreground || !this.musicEnabled) this.track.pause();
    else if (this.track.paused) void this.track.play().catch(() => undefined);
  }

  // Transitoire sec et résonance grave pour les coups de feu.
  private percussion(ctx: AudioContext, bus: GainNode, critical: boolean): void {
    if (!this.noise) {
      this.noise = ctx.createBuffer(1, Math.floor(ctx.sampleRate * .28), ctx.sampleRate);
      const samples = this.noise.getChannelData(0);
      for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
    }
    const source = ctx.createBufferSource();
    source.buffer = this.noise;
    const filter = ctx.createBiquadFilter();
    const env = ctx.createGain();
    const now = ctx.currentTime;
    const length = critical ? .27 : .11;
    filter.frequency.setValueAtTime(critical ? 5200 : 3500, now);
    filter.frequency.exponentialRampToValueAtTime(230, now + length);
    env.gain.setValueAtTime(critical ? .45 : .16, now);
    env.gain.exponentialRampToValueAtTime(.001, now + length);
    source.connect(filter).connect(env).connect(bus);
    source.start(now, 0, length);
  }

  private updateBuses(): void {
    this.syncTrack();
    if (!this.context || !this.effectsBus || !this.musicBus) return;
    const time = this.context.currentTime;
    this.effectsBus.gain.setTargetAtTime(this.effectsEnabled ? 1 : 0, time, .02);
    this.musicBus.gain.setTargetAtTime(this.musicEnabled ? .36 : 0, time, .035);
  }

  private tone(spec: Tone, start: number, destination: GainNode): void {
    const context = this.context;
    if (!context) return;
    const end = start + spec.duration;
    const oscillator = context.createOscillator();
    const envelope = context.createGain();
    oscillator.type = spec.wave;
    oscillator.frequency.setValueAtTime(spec.frequency, start);
    if (spec.end) oscillator.frequency.exponentialRampToValueAtTime(spec.end, end);
    envelope.gain.setValueAtTime(.001, start);
    envelope.gain.linearRampToValueAtTime(spec.volume, start + .008);
    envelope.gain.exponentialRampToValueAtTime(.001, end);
    oscillator.connect(envelope).connect(destination);
    oscillator.start(start);
    oscillator.stop(end + .015);
    oscillator.onended = () => {
      oscillator.disconnect();
      envelope.disconnect();
    };
  }
}
