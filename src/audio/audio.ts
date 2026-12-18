export type SoundEffect = 'shoot' | 'hit' | 'pickup' | 'levelComplete' | 'gameOver' | 'special' | 'boss';

interface Tone {
  wave: OscillatorType;
  frequency: number;
  end?: number;
  duration: number;
  volume: number;
  delay?: number;
}

const EFFECTS: Record<SoundEffect, Tone[]> = {
  shoot: [{ wave: 'square', frequency: 410, end: 121, duration: .067, volume: .025 }],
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

function note(semitone: number): number {
  return 440 * 2 ** ((semitone - 69) / 12);
}

const BASS = [45, 45, 48, 45, 43, 43, 45, 48, 41, 41, 48, 41, 43, 43, 40, 43];
const MELODY = [69, 72, 76, 79, 74, 72, 69, 67, 69, 72, 77, 76, 74, 71, 67, 64];

export class AudioManager {
  private context: AudioContext | null = null;
  private effectsBus: GainNode | null = null;
  private musicBus: GainNode | null = null;
  private nextBeat = 0;
  private beat = 0;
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
        this.musicBus.connect(this.context.destination);
        this.updateBuses();
      }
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
    for (const spec of EFFECTS[effect]) this.tone(spec, time + (spec.delay ?? 0), this.effectsBus);
  }

  tick(active: boolean): void {
    const context = this.context;
    const bus = this.musicBus;
    if (!context || !bus || context.state !== 'running') return;
    const now = context.currentTime;
    bus.gain.setTargetAtTime(this.musicEnabled ? (active ? .56 : .17) : 0, now, .05);
    if (!this.musicEnabled) return;
    if (this.nextBeat < now) this.nextBeat = now + .025;
    while (this.nextBeat - now < .18) {
      const index = this.beat % BASS.length;
      const bass = note(BASS[index]);
      this.tone({ wave: 'triangle', frequency: bass, duration: .28, volume: .12 }, this.nextBeat, bus);
      if (index % 2 === 0 || index === 15) {
        const frequency = note(MELODY[index]);
        this.tone({ wave: 'triangle', frequency, duration: .33, volume: .055 }, this.nextBeat + .04, bus);
        this.tone({ wave: 'sine', frequency: frequency * 1.004, duration: .22, volume: .021 }, this.nextBeat + .16, bus);
      }
      if (index % 4 === 0) this.tone({ wave: 'sine', frequency: 93, end: 40, duration: .11, volume: .15 }, this.nextBeat, bus);
      this.beat++;
      this.nextBeat += .305;
    }
  }

  private updateBuses(): void {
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
