import baronBase from './songs/baron-base.ogg';
import baronFury from './songs/baron-fury.ogg';
import baronSting from './songs/baron-sting.ogg';
import baronTension from './songs/baron-tension.ogg';
import canyonBase from './songs/canyon-base.ogg';
import canyonFury from './songs/canyon-fury.ogg';
import canyonSting from './songs/canyon-sting.ogg';
import canyonTension from './songs/canyon-tension.ogg';
import citadelBase from './songs/citadel-base.ogg';
import citadelFury from './songs/citadel-fury.ogg';
import citadelSting from './songs/citadel-sting.ogg';
import citadelTension from './songs/citadel-tension.ogg';
import railsBase from './songs/rails-base.ogg';
import railsFury from './songs/rails-fury.ogg';
import railsSting from './songs/rails-sting.ogg';
import railsTension from './songs/rails-tension.ogg';
import relayBase from './songs/relay-base.ogg';
import relayFury from './songs/relay-fury.ogg';
import relaySting from './songs/relay-sting.ogg';
import relayTension from './songs/relay-tension.ogg';
import shopBase from './songs/shop-base.ogg';

/** Tempo et durée repris de scripts/music/compose.py, qui génère les fichiers. */
export interface LayeredSong {
  tempo: number;
  beats: number;
  /** Thème, puis couche de tension, puis couche de fureur : même durée, même départ. */
  layers: readonly string[];
  sting?: string;
}

export const SONGS = {
  rails: { tempo: 126, beats: 96, layers: [railsBase, railsTension, railsFury], sting: railsSting },
  canyon: { tempo: 104, beats: 72, layers: [canyonBase, canyonTension, canyonFury], sting: canyonSting },
  citadel: { tempo: 96, beats: 64, layers: [citadelBase, citadelTension, citadelFury], sting: citadelSting },
  relay: { tempo: 88, beats: 64, layers: [relayBase, relayTension, relayFury], sting: relaySting },
  baron: { tempo: 88, beats: 60, layers: [baronBase, baronTension, baronFury], sting: baronSting },
  shop: { tempo: 80, beats: 72, layers: [shopBase] },
} satisfies Record<string, LayeredSong>;

export type SongId = keyof typeof SONGS;

/** Le premier niveau garde Red Mesa et sa Poursuite, lues par AudioManager. */
export const LEVEL_SONGS: readonly (SongId | null)[] = [null, 'rails', 'canyon', 'citadel', 'relay', 'baron'];
