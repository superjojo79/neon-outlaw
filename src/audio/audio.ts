import western from './red-mesa.mp3';
import original from './red-mesa-original.mp3';
import pursuit from './red-mesa-pursuit.mp3';
import type { WeaponId } from '../core/types';
import { LayeredPlayer } from './layers';
import { LEVEL_SONGS } from './songs';
import { Tension } from './tension';

const TRACKS = [western, original, pursuit] as const;

/** Lieu musical : menu, niveau (récit et pause compris) ou boutique. */
export type MusicScene = 'menu' | 'level' | 'shop';

export type SoundEffect = 'shoot' | 'hit' | 'pickup' | 'levelComplete' | 'gameOver' | 'special' | 'boss' | 'duel' | 'critical' | 'ricochet' | 'blast' | 'marshal' | 'baron' | 'phase' | 'victory' | 'wind';

interface Tone {
  wave: OscillatorType;
  frequency: number;
  end?: number;
  duration: number;
  volume: number;
  delay?: number;
}

const GUNS: Record<WeaponId, Tone[]> = {
  revolver: [
    { wave: 'triangle', frequency: 174, end: 53, duration: .13, volume: .13 },
    { wave: 'sine', frequency: 910, end: 410, duration: .055, volume: .028, delay: .02 },
  ],
  dual: [0, .045].map(delay => ({ wave: 'triangle', frequency: 222, end: 74, duration: .084, volume: .089, delay })),
  shotgun: [
    { wave: 'sine', frequency: 124, end: 36, duration: .23, volume: .22 },
    { wave: 'triangle', frequency: 470, end: 188, duration: .06, volume: .037, delay: .18 },
    { wave: 'triangle', frequency: 880, end: 386, duration: .048, volume: .026, delay: .225 },
  ],
  carbine: [
    { wave: 'triangle', frequency: 287, end: 65, duration: .15, volume: .14 },
    { wave: 'sine', frequency: 1080, end: 510, duration: .11, volume: .037, delay: .009 },
  ],
};

interface Noise {
  frequency: number;
  end: number;
  duration: number;
  volume: number;
  delay?: number;
}

const GUN_NOISE: Record<WeaponId, Noise[]> = {
  revolver: [{ frequency: 4300, end: 620, duration: .105, volume: .27 }],
  dual: [0, .045].map((delay, index) => ({
    frequency: 5700 - index * 1100, end: 870, duration: .08, volume: .21 - index * .035, delay,
  })),
  shotgun: [
    { frequency: 3200, end: 140, duration: .235, volume: .41 },
    { frequency: 2700, end: 850, duration: .067, volume: .087, delay: .19 },
  ],
  carbine: [{ frequency: 6500, end: 460, duration: .145, volume: .31 }],
};

const CONTACT = {
  wood: { frequency: 3050, end: 240, duration: .111, volume: .17 },
  metal: { frequency: 7400, end: 1800, duration: .068, volume: .105 },
  body: { frequency: 1350, end: 130, duration: .082, volume: .12 },
  enemy: { frequency: 2800, end: 345, duration: .135, volume: .14 },
};

const IMPACT_NOISE = {
  hit: { frequency: 2250, end: 580, duration: .082, volume: .14 },
  critical: { frequency: 5200, end: 230, duration: .27, volume: .42 },
  blast: { frequency: 3850, end: 95, duration: .49, volume: .41 },
} satisfies Record<'hit' | 'critical' | 'blast', Noise>;

const EFFECTS: Record<Exclude<SoundEffect, 'shoot'>, Tone[]> = {
  duel: [
    { wave: 'sine', frequency: 790, end: 380, duration: .65, volume: .12 },
    { wave: 'sine', frequency: 1180, end: 571, duration: .8, volume: .055 },
  ],
  critical: [{ wave: 'triangle', frequency: 172, end: 35, duration: .3, volume: .22 }],
  ricochet: [{ wave: 'sine', frequency: 1840, end: 570, duration: .17, volume: .055 }],
  blast: [
    { wave: 'sine', frequency: 120, end: 29, duration: .49, volume: .23 },
    { wave: 'triangle', frequency: 221, end: 50, duration: .24, volume: .065, delay: .103 },
    { wave: 'sine', frequency: 530, end: 110, duration: .35, volume: .036, delay: .212 },
  ],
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
  // Signatures western mécaniques, synthétisées sans ressource externe.
  marshal: [
    { wave: 'triangle', frequency: 92, end: 138, duration: .42, volume: .16 },
    { wave: 'sine', frequency: 440, end: 392, duration: .32, volume: .045, delay: .16 },
    { wave: 'triangle', frequency: 660, end: 523, duration: .4, volume: .035, delay: .23 },
  ],
  baron: [
    { wave: 'sawtooth', frequency: 58, end: 43, duration: .72, volume: .11 },
    { wave: 'triangle', frequency: 185, end: 73, duration: .58, volume: .07, delay: .08 },
    { wave: 'sine', frequency: 880, end: 220, duration: .24, volume: .025, delay: .31 },
  ],
  phase: [
    { wave: 'sine', frequency: 330, end: 495, duration: .22, volume: .055 },
    { wave: 'triangle', frequency: 495, end: 742, duration: .24, volume: .04, delay: .09 },
  ],
  victory: [
    { wave: 'triangle', frequency: 392, duration: .42, volume: .06 },
    { wave: 'triangle', frequency: 523.25, duration: .42, volume: .055, delay: .12 },
    { wave: 'sine', frequency: 659.25, duration: .56, volume: .05, delay: .24 },
  ],
  wind: [
    { wave: 'sine', frequency: 310, end: 95, duration: .7, volume: .025 },
    { wave: 'triangle', frequency: 720, end: 260, duration: .48, volume: .012, delay: .06 },
  ],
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
  private tracks: { audio: HTMLAudioElement; gain: GainNode }[] = [];
  private currentSong = 0;
  private readonly tension = new Tension();
  private layers: LayeredPlayer | null = null;
  private layeredSince: number | null = null;
  private tracksIdle = false;
  private noise: AudioBuffer | null = null;
  private lastCritical = -1;
  private lastShot = -1;
  private lastHit = -1;
  private lastImpact = -1;
  private lastEnemyShot = -1;
  private readonly lanes = new Map<number, StereoPannerNode>();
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
        this.tracks = TRACKS.map((url, index) => {
          const audio = new Audio(url);
          audio.loop = true;
          const gain = this.context!.createGain();
          gain.gain.value = index === this.currentSong ? 1 : 0;
          this.context!.createMediaElementSource(audio).connect(gain).connect(this.musicBus!);
          return { audio, gain };
        });
        this.layers = new LayeredPlayer(this.context, this.musicBus);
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

  // Share a small bank of fixed stereo positions instead of allocating a panner per pellet.
  private lane(x: number): AudioNode {
    const ctx = this.context!;
    const index = Math.round(Math.max(-3, Math.min(3, (x - 200) / 65)));
    if (!index || !ctx.createStereoPanner) return this.effectsBus!;
    let node = this.lanes.get(index);
    if (!node) {
      node = ctx.createStereoPanner();
      node.pan.value = index * .19;
      node.connect(this.effectsBus!);
      this.lanes.set(index, node);
    }
    return node;
  }

  combat(kind: 'wood' | 'metal' | 'body' | 'enemy', x: number): void {
    const ctx = this.context;
    if (!ctx || !this.effectsBus || !this.foreground || !this.effectsEnabled || ctx.state !== 'running') return;
    const now = ctx.currentTime;
    if (kind === 'enemy') {
      if (now - this.lastEnemyShot < .11) return;
      this.lastEnemyShot = now;
    } else {
      if (now - this.lastImpact < .06) return;
      this.lastImpact = now;
    }
    const bus = this.lane(x);
    this.percussion(ctx, bus, CONTACT[kind]);
    if (kind === 'metal') this.tone({ wave: 'sine', frequency: 2480, end: 1830, duration: .115, volume: .033 }, now, bus);
    if (kind === 'wood') this.tone({ wave: 'triangle', frequency: 315, end: 96, duration: .085, volume: .066 }, now, bus);
  }

  play(effect: SoundEffect, weapon: WeaponId = 'revolver', x = 200): void {
    const context = this.context;
    if (!context || context.state !== 'running' || !this.effectsEnabled || !this.effectsBus) return;
    const time = context.currentTime;
    if (effect === 'shoot') {
      if (time - this.lastShot < .078) return;
      this.lastShot = time;
    }
    if (effect === 'critical') {
      if (time - this.lastCritical < .05) return;
      this.lastCritical = time;
    }
    if (effect === 'hit') {
      if (time - this.lastHit < .05) return;
      this.lastHit = time;
    }
    const bus = this.lane(x);
    if (effect === 'shoot') {
      for (const spec of GUN_NOISE[weapon]) this.percussion(context, bus, spec);
    } else if (effect === 'critical' || effect === 'hit' || effect === 'blast') {
      this.percussion(context, this.effectsBus, IMPACT_NOISE[effect]);
    }
    if (effect === 'wind') this.wind(context, this.effectsBus);
    const tones = effect === 'shoot' ? GUNS[weapon] : EFFECTS[effect];
    for (const spec of tones) this.tone(spec, time + (spec.delay ?? 0), bus);
  }

  tick(active: boolean, dueling = false, level = 0, pressure = 0, scene: MusicScene = 'level'): void {
    const context = this.context;
    const bus = this.musicBus;
    if (!context || !bus || context.state !== 'running') return;
    const now = context.currentTime;
    if (!active) this.tension.reset();
    else if (!dueling) this.tension.update(pressure, now);
    const wanted = scene === 'shop' ? 'shop' : scene === 'level' ? LEVEL_SONGS[level] ?? null : null;
    const layered = this.layers?.play(this.musicEnabled ? wanted : null) ?? false;
    this.layers?.setIntensity(this.tension.level);
    this.restTracks(layered, now);
    // Red Mesa couvre le menu, le premier niveau et le chargement des autres morceaux.
    const song = layered ? -1 : this.tension.level > 0 ? 2 : active ? 1 : 0;
    if (song !== this.currentSong) {
      this.currentSong = song;
      this.tracks.forEach(({ gain }, index) => {
        gain.gain.setTargetAtTime(index === song ? 1 : 0, now, .56);
      });
    }
    this.filter?.frequency.setTargetAtTime(dueling ? 650 : 18000, now, .08);
    const volume = dueling ? .23 : active ? .56 : scene === 'shop' ? .4 : .17;
    bus.gain.setTargetAtTime(this.musicEnabled ? volume : 0, now, .05);
  }

  /** Suspend les MP3 devenus muets, une fois leur fondu terminé. */
  private restTracks(layered: boolean, now: number): void {
    if (layered) this.layeredSince ??= now;
    else this.layeredSince = null;
    const idle = this.layeredSince !== null && now - this.layeredSince > 3;
    if (idle === this.tracksIdle) return;
    this.tracksIdle = idle;
    this.syncTrack();
  }

  private syncTrack(): void {
    for (const { audio } of this.tracks) {
      if (!this.foreground || !this.musicEnabled || this.tracksIdle) audio.pause();
      else if (audio.paused) void audio.play().catch(() => undefined);
    }
  }

  private wind(ctx: AudioContext, bus: GainNode): void {
    const gust = ctx.createBufferSource();
    const length = 2.4;
    gust.buffer = ctx.createBuffer(1, Math.ceil(ctx.sampleRate * length), ctx.sampleRate);
    const samples = gust.buffer.getChannelData(0);
    for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
    const band = ctx.createBiquadFilter();
    band.type = 'bandpass';
    const now = ctx.currentTime;
    band.frequency.setValueAtTime(220, now);
    band.frequency.exponentialRampToValueAtTime(850, now + .65);
    band.frequency.exponentialRampToValueAtTime(320, now + length);
    const volume = ctx.createGain();
    volume.gain.setValueAtTime(0, now);
    volume.gain.linearRampToValueAtTime(.17, now + .55);
    volume.gain.linearRampToValueAtTime(0, now + length);
    gust.connect(band).connect(volume).connect(bus);
    gust.start(now);
  }

  private percussion(ctx: AudioContext, bus: AudioNode, spec: Noise): void {
    if (!this.noise) {
      this.noise = ctx.createBuffer(1, Math.ceil(ctx.sampleRate * .5), ctx.sampleRate);
      const samples = this.noise.getChannelData(0);
      for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
    }
    const source = ctx.createBufferSource();
    source.buffer = this.noise;
    const filter = ctx.createBiquadFilter();
    const env = ctx.createGain();
    const now = ctx.currentTime + (spec.delay ?? 0);
    filter.frequency.setValueAtTime(spec.frequency, now);
    filter.frequency.exponentialRampToValueAtTime(spec.end, now + spec.duration);
    env.gain.setValueAtTime(spec.volume, now);
    env.gain.exponentialRampToValueAtTime(.001, now + spec.duration);
    source.connect(filter).connect(env).connect(bus);
    source.start(now, 0, spec.duration);
    source.onended = () => {
      source.disconnect();
      filter.disconnect();
      env.disconnect();
    };
  }

  private updateBuses(): void {
    this.syncTrack();
    if (!this.context || !this.effectsBus || !this.musicBus) return;
    const time = this.context.currentTime;
    this.effectsBus.gain.setTargetAtTime(this.effectsEnabled ? 1 : 0, time, .02);
    this.musicBus.gain.setTargetAtTime(this.musicEnabled ? .36 : 0, time, .035);
  }

  private tone(spec: Tone, start: number, destination: AudioNode): void {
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
