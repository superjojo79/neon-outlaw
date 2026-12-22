import { SONGS, type LayeredSong, type SongId } from './songs';
import type { Intensity } from './tension';

const MIX: readonly (readonly number[])[] = [[1, 0, 0], [.9, 1, 0], [.85, 1, 1]];
const CROSSFADE = .5;
/** Le fouet précède le temps fort de cette durée dans les fichiers « sting ». */
const STING_LEAD = .19;
const STING_REST = 6;

interface Playing {
  id: SongId;
  startedAt: number;
  output: GainNode;
  gains: GainNode[];
  sources: AudioBufferSourceNode[];
  sting: AudioBuffer | null;
}

/**
 * Joue les couches d'un morceau au même échantillon près et dose leur volume.
 * Seul le morceau en cours reste décodé : une minute stéréo occupe environ 20 Mo.
 */
export class LayeredPlayer {
  private playing: Playing | null = null;
  private wanted: SongId | null = null;
  private intensity: Intensity = 0;
  private lastSting = -Infinity;
  private readonly failed = new Set<SongId>();

  constructor(private readonly context: AudioContext, private readonly destination: AudioNode) {}

  /** Demande un morceau et indique si le lecteur produit déjà du son. */
  play(id: SongId | null): boolean {
    if (id && this.failed.has(id)) id = null;
    if (id !== this.wanted) {
      this.wanted = id;
      if (!id) this.stop();
      else if (this.playing?.id !== id) void this.load(id);
    }
    return this.playing !== null;
  }

  setIntensity(intensity: Intensity): void {
    if (intensity === this.intensity) return;
    const rising = intensity > this.intensity;
    this.intensity = intensity;
    if (!this.playing) return;
    const now = this.context.currentTime;
    const accent = rising ? this.accent(this.playing, now) : now;
    this.playing.gains.forEach((gain, index) => {
      gain.gain.cancelScheduledValues(now);
      gain.gain.setTargetAtTime(MIX[intensity][index], accent, rising ? .12 : 1.1);
    });
  }

  /** Programme l'accent sur le prochain temps et renvoie l'instant du temps fort. */
  private accent(playing: Playing, now: number): number {
    const beat = 60 / SONGS[playing.id].tempo;
    const elapsed = now + STING_LEAD - playing.startedAt;
    const downbeat = playing.startedAt + Math.ceil(elapsed / beat) * beat;
    if (playing.sting && now - this.lastSting >= STING_REST) {
      this.lastSting = now;
      const source = this.context.createBufferSource();
      source.buffer = playing.sting;
      source.connect(playing.output);
      source.start(Math.max(now, downbeat - STING_LEAD));
      source.onended = () => source.disconnect();
    }
    return downbeat;
  }

  private async load(id: SongId): Promise<void> {
    const song: LayeredSong = SONGS[id];
    try {
      const [sting, ...layers] = await Promise.all([
        song.sting ? this.decode(song.sting) : null,
        ...song.layers.map(url => this.decode(url)),
      ]);
      if (this.wanted === id) this.start(id, layers as AudioBuffer[], sting);
    } catch {
      // Sans ce morceau, AudioManager garde les pistes de Red Mesa.
      this.failed.add(id);
      if (this.wanted === id) {
        this.wanted = null;
        this.stop();
      }
    }
  }

  private async decode(url: string): Promise<AudioBuffer> {
    const response = await fetch(url);
    return this.context.decodeAudioData(await response.arrayBuffer());
  }

  private start(id: SongId, layers: AudioBuffer[], sting: AudioBuffer | null): void {
    this.stop();
    const song = SONGS[id];
    const startedAt = this.context.currentTime + .05;
    const output = this.context.createGain();
    output.gain.setValueAtTime(0, startedAt);
    output.gain.setTargetAtTime(1, startedAt, CROSSFADE);
    output.connect(this.destination);
    const gains: GainNode[] = [];
    const sources = layers.map((buffer, index) => {
      const gain = this.context.createGain();
      gain.gain.value = MIX[this.intensity][index];
      const source = this.context.createBufferSource();
      source.buffer = buffer;
      source.loop = true;
      // Le codec peut ajouter quelques échantillons : la boucle suit la partition.
      source.loopEnd = song.beats * 60 / song.tempo;
      source.connect(gain).connect(output);
      source.start(startedAt);
      gains.push(gain);
      return source;
    });
    this.playing = { id, startedAt, output, gains, sources, sting };
  }

  private stop(): void {
    const playing = this.playing;
    if (!playing) return;
    this.playing = null;
    const now = this.context.currentTime;
    playing.output.gain.cancelScheduledValues(now);
    playing.output.gain.setTargetAtTime(0, now, CROSSFADE);
    for (const source of playing.sources) source.stop(now + CROSSFADE * 6);
    playing.sources[0].onended = () => playing.output.disconnect();
  }
}
