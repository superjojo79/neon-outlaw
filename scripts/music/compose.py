"""Compose et exporte les musiques à couches de Neon Outlaw.

Usage : python scripts/music/compose.py [--font FluidR3_GM.sf2] [--only rails] [--preview DOSSIER]
Prérequis : Python 3, numpy, scipy, mido, FluidSynth et ffmpeg (avec libopus).
"""
import argparse
import os
import re
import subprocess
import tempfile
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

from studio import (
    DRUMS, SR, Note, Part, Song, grid, jaw_harp, line, neon_bass, pitch, render, twang, whip, whistle,
)

OUTPUT = Path(__file__).resolve().parents[2] / 'src' / 'audio' / 'songs'
LAYERS = ('base', 'tension', 'fury')
# Le thème seul reste en retrait ; les deux couches ajoutées le portent vers -13 LUFS.
LOUDNESS = {'base': -17.0, 'tension': -19.5, 'fury': -17.0, 'sting': -16.0}
BITRATES = {'base': '72k', 'tension': '56k', 'fury': '56k', 'sting': '56k'}

MUSIC_BOX, BELLS, ORGAN, ACCORDION, HARMONICA = 10, 14, 19, 21, 22
NYLON, STEEL, MUTED, OVERDRIVE = 24, 25, 28, 29
ACOUSTIC_BASS, FIDDLE, TREMOLO, PIZZICATO, TIMPANI = 32, 110, 44, 45, 47
STRINGS, CHOIR, VOICES = 48, 52, 53
TRUMPET, MUTED_TRUMPET, HORNS, BRASS = 56, 59, 60, 61
PAN_FLUTE, OCARINA, BANJO, HONKY_TONK = 75, 79, 105, 3
KICK, STICK, SNARE, HAT, CRASH, TAMBOURINE = 36, 37, 38, 42, 49, 54
CONGA, SHAKER, CASTANETS, BRUSH = 64, 70, 85, 40

QUALITIES = {'': (0, 4, 7), 'm': (0, 3, 7), '7': (0, 4, 7, 10), 'm7': (0, 3, 7, 10)}


def chords(text: str) -> list[tuple[int, tuple[int, ...]]]:
    """« Dm Bb F » : une harmonie par mesure, sous forme (classe de hauteur, intervalles)."""
    out = []
    for name in text.split():
        root, quality = re.fullmatch(r'([A-G][#b]?)(m7|m|7|)', name).groups()
        out.append((pitch(root + '0') % 12, QUALITIES[quality]))
    return out


def near(value: int, low: int) -> int:
    """Première note de cette classe de hauteur à partir de low."""
    return low + (value - low) % 12


def voicing(harmony, low: int, size=3) -> list[int]:
    root, intervals = harmony
    tones = sorted(near(root + step, low) for step in intervals)
    while len(tones) < size:
        tones += [tone + 12 for tone in tones]
    return tones[:size]


def pads(harmonies, meter, low, size=3, velocity=.6, gap=.04) -> list[Note]:
    return [Note(i * meter, meter - gap, tone, velocity) for i, h in enumerate(harmonies) for tone in voicing(h, low, size)]


def picked(harmonies, meter, low, pattern, velocity=.7, ring=1.4) -> list[Note]:
    """Arpège : chaque chiffre désigne une corde de l'accord, - un silence."""
    step = meter / len(pattern)
    out = []
    for i, harmony in enumerate(harmonies):
        strings = voicing(harmony, low, 6)
        for j, mark in enumerate(pattern):
            if mark != '-':
                out.append(Note(i * meter + j * step, step * ring, strings[int(mark)], velocity * (1.12 if j == 0 else 1)))
    return out


def strummed(harmonies, meter, low, pattern, velocity=.7, length=.35, size=4) -> list[Note]:
    step = meter / len(pattern)
    marks = {'x': 1.0, 'o': .75, '.': .5}
    return [
        Note(i * meter + j * step + k * .018, length, tone, velocity * marks[mark])
        for i, h in enumerate(harmonies) for j, mark in enumerate(pattern) if mark != '-'
        for k, tone in enumerate(voicing(h, low, size))
    ]


def bass(harmonies, meter, low, pattern, velocity=.8, length=.9) -> list[Note]:
    """r fondamentale, q quinte, h octave, - silence."""
    step = meter / len(pattern)
    out = []
    for i, (root, _intervals) in enumerate(harmonies):
        floor = near(root, low)
        for j, mark in enumerate(pattern):
            if mark != '-':
                out.append(Note(i * meter + j * step, step * length, floor + {'r': 0, 'q': 7, 'h': 12}[mark], velocity))
    return out


def during(notes: list[Note], bars: range, meter: int) -> list[Note]:
    return [note for note in notes if bars.start * meter <= note.start < bars.stop * meter]


def sting(root: str, harmony: str) -> list[Part]:
    """Coup de fouet, cloche et cri du chœur, joués à chaque montée de tension."""
    chord = chords(harmony)[0]
    low = pitch(root + '2')
    return [
        Part('sting', whip, [Note(0, .5, 60, 1)], gain=-2, hall=.35, loose=0),
        Part('sting', TIMPANI, [Note(.17, 1, low, 1)], gain=1, hall=.3, loose=0),
        Part('sting', BELLS, [Note(.17, 2, low + 24, .9)], gain=-3, pan=.2, hall=.5, loose=0),
        Part('sting', CHOIR, [Note(.17, .34, tone, 1) for tone in voicing(chord, 57, 4)], gain=1, hall=.6, loose=0),
        Part('sting', twang, [Note(.17, 1.6, low, 1)], gain=-2, pan=-.25, spring=.5, loose=0),
    ]


def rails() -> Song:
    """La Ligne des néons : galop en ré mineur, sifflet et guitare twang."""
    m, bars = 4, 24
    h = chords('Dm Dm Bb F Gm Dm A7 Dm  F C Gm Dm Bb F A7 A7  Dm C Bb A7 Gm Dm A7 Dm')
    tune = line(
        'D5:1.5 E5:.5 F5:2 | A5:1.5 G5:.5 F5:1 E5:1 | D5:3 F5:1 | C5:3 r:1 |'
        'Bb4:1.5 D5:.5 G5:2 | F5:1 E5:.5 F5:.5 D5:2 | C#5:1.5 E5:.5 A4:2 | D5:3 r:1', m)
    answer = line(
        'A4:.5 C5:.5 F5:2 C5:1 | E5:1.5 D5:.5 C5:2 | Bb4:.5 D5:.5 G5:2 D5:1 | F5:1.5 E5:.5 D5:2 |'
        'D5:.5 F5:.5 Bb5:2 F5:1 | A5:1.5 G5:.5 F5:2 | E5:2 G5:2 | A5:3 r:1', m)
    finale = line(
        'D5:.75 D5:.25 F5:1 A5:2 | G5:.75 G5:.25 E5:1 C5:2 | F5:.75 F5:.25 D5:1 Bb4:2 | E5:2 C#5:2 |'
        'G5:1 Bb5:1 A5:1 G5:1 | F5:1.5 E5:.5 D5:2 | E5:1 F5:.5 E5:.5 C#5:2 | D5:3 r:1', m)
    song = Song('rails', 126, m, bars)
    every = range(bars)
    lead = [Note(n.start + 16 * m, n.length, n.pitch, n.velocity) for n in finale]
    song.parts = [
        Part('base', whistle, tune + lead, gain=3, pan=.05, hall=.5),
        Part('base', twang, [Note(n.start + 8 * m, n.length, n.pitch - 12, .9) for n in answer], gain=2, pan=-.15, spring=.35),
        Part('base', NYLON, picked(h, m, 50, '0-1202-10-12021-'), gain=-3, pan=.4),
        Part('base', ACOUSTIC_BASS, bass(h, m, 33, 'r--rq--q'), gain=0, hall=.08),
        Part('base', neon_bass, bass(h, m, 38, 'rrhrrrhr', length=.55), gain=-9, pan=-.1, hall=.1),
        Part('base', DRUMS, grid('x--.x--.x--.x--.', SHAKER, every, m) + grid('x-------o-------', KICK, every, m), gain=-6, hall=.12),
        Part('tension', DRUMS, grid('x-..x-..x-..x-.o', SNARE, every, m, .7) + grid('x---x---x---x---', KICK, every, m), gain=0, hall=.2),
        Part('tension', MUTED, picked(h, m, 50, '0-000-000-000-00', ring=.7), gain=-2, pan=-.45, spring=.15),
        Part('tension', jaw_harp, bass(h, m, 38, 'r-rrr-rr', length=1), gain=-3, pan=.35, hall=.15),
        Part('tension', TREMOLO, pads(h, m, 62), gain=-4, pan=.15, hall=.35),
        Part('fury', TRUMPET, line(
            'r:2 A4:.5 D5:.5 F5:1 | A5:3 r:1 | Bb5:1.5 A5:.5 F5:2 | A5:3 r:1 |'
            'r:2 G4:.5 Bb4:.5 D5:1 | F5:3 r:1 | E5:.5 E5:.5 E5:1 G5:2 | F5:1 E5:1 D5:2', m, .95), gain=1, pan=-.1, hall=.45),
        Part('fury', TRUMPET, [Note(n.start + 8 * m, n.length, n.pitch, .95) for n in answer], gain=1, pan=.1, hall=.45),
        Part('fury', BRASS, [Note(n.start, n.length, n.pitch - 12, .9) for n in lead], gain=0, hall=.4),
        Part('fury', CHOIR, strummed(h, m, 57, 'x--xx---', .95, .3, 3), gain=2, hall=.55),
        Part('fury', TIMPANI, bass(h, m, 38, 'r---r-rr', .9), gain=0, hall=.3),
        Part('fury', BELLS, [Note(i * m, 3, near(h[i][0], 62), .8) for i in range(0, bars, 2)], gain=-5, pan=.3, hall=.5),
    ]
    song.sting = sting('D', 'Dm')
    return song


def canyon() -> Song:
    """Le Canyon de verre : valse lente en la mineur, boîte à musique et ocarina."""
    m, bars = 3, 24
    h = chords('Am Am F E7 Am G F E7  C G Am Em F C Dm E7  Am F Dm E7 F Dm E7 Am')
    song = Song('canyon', 104, m, bars)
    every = range(bars)
    first = line(
        'r:1 E5:1 A5:1 | B5:.5 C6:.5 B5:1 A5:1 | A5:2 F5:1 | G#5:3 | r:1 C6:1 B5:1 | D6:.5 C6:.5 B5:1 G5:1 | A5:2 C6:1 | B5:3', m)
    second = line(
        'G5:2 E5:1 | D5:2 B4:1 | C5:1 E5:1 A5:1 | G5:3 | A5:2 F5:1 | E5:2 C5:1 | D5:1 F5:1 A5:1 | G#5:2 r:1', m)
    third = line(
        'C6:1.5 B5:.5 A5:1 | A5:1.5 G5:.5 F5:1 | F5:1 A5:1 D6:1 | B5:3 | C6:1 A5:1 F5:1 | D5:1 F5:1 A5:1 | G#5:1.5 A5:.5 B5:1 | A5:3', m)
    song.parts = [
        Part('base', OCARINA, first, gain=2, pan=-.1, hall=.7),
        Part('base', whistle, [Note(n.start + 8 * m, n.length, n.pitch, .8) for n in second], gain=2, pan=.1, hall=.7),
        Part('base', OCARINA, [Note(n.start + 16 * m, n.length, n.pitch, .8) for n in third], gain=2, pan=-.1, hall=.7),
        Part('base', MUSIC_BOX, picked(h, m, 76, '021324', .6), gain=-3, pan=.35, hall=.45),
        Part('base', NYLON, picked(h, m, 45, '0-2-3-', .75, 2), gain=-1, pan=-.35, hall=.35),
        Part('base', STRINGS, pads(h, m, 55, 3, .45), gain=-8, hall=.5),
        Part('base', neon_bass, bass(h, m, 33, 'r--', .7, .9), gain=-7, hall=.2),
        Part('tension', PIZZICATO, picked(h, m, 57, '012021', .8, .8), gain=0, pan=.3, hall=.3),
        Part('tension', DRUMS, grid('x-.o-.x.o-..', CONGA, every, m) + grid('x-----------', KICK, every, m), gain=0, pan=0, hall=.25),
        Part('tension', DRUMS, grid('--x.--x.--xx', CASTANETS, every, m, .8), gain=-6, pan=-.4, hall=.3),
        Part('tension', jaw_harp, bass(h, m, 33, 'r-r', length=1), gain=-4, pan=.4, hall=.2),
        Part('tension', TREMOLO, pads(h, m, 64), gain=-3, pan=-.15, hall=.4),
        Part('fury', CHOIR, pads(h, m, 60, 4, .9), gain=2, hall=.6),
        Part('fury', ORGAN, pads(h, m, 48, 3, .7), gain=-5, hall=.45),
        Part('fury', HORNS, [Note(n.start + 8 * m, n.length, n.pitch - 12, .95) for n in second], gain=0, hall=.4),
        Part('fury', TRUMPET, [Note(n.start + 16 * m, n.length, n.pitch - 12, .95) for n in third], gain=1, hall=.45),
        Part('fury', TIMPANI, bass(h, m, 38, 'r-r--r', .9), gain=1, hall=.35),
        Part('fury', BELLS, [Note(i * m, 3, near(h[i][0], 69), .8) for i in range(0, bars, 2)], gain=-4, pan=.3, hall=.6),
    ]
    song.sting = sting('A', 'Am')
    return song


def citadel() -> Song:
    """La Citadelle : marche en mi phrygien, caisse claire et trompette bouchée."""
    m, bars = 4, 16
    h = chords('Em Em F Em Am G F E  Am Em F Em G D7 F E')
    song = Song('citadel', 96, m, bars)
    every = range(bars)
    first = line(
        'E4:1 G4:.5 A4:.5 B4:2 | B4:.5 A4:.5 G4:1 E4:2 | A4:1 C5:.5 A4:.5 F4:2 | E4:3 r:1 |'
        'C5:1.5 B4:.5 A4:2 | B4:1.5 A4:.5 G4:2 | A4:.5 G4:.5 F4:1 A4:2 | G#4:3 r:1', m)
    second = line(
        'E5:1.5 D5:.5 C5:1 A4:1 | B4:3 G4:1 | A4:1 C5:1 F5:1 A4:1 | G4:3 r:1 |'
        'D5:1.5 B4:.5 G4:2 | F#4:1 A4:1 C5:2 | C5:.5 A4:.5 F4:1 A4:2 | B4:1 G#4:1 E4:2', m)
    march = 'x---x-.-x---x.x.'
    song.parts = [
        Part('base', MUTED_TRUMPET, first, gain=1, pan=.1, hall=.6),
        Part('base', twang, [Note(n.start + 8 * m, n.length, n.pitch, .9) for n in second], gain=2, pan=-.1, spring=.35),
        Part('base', NYLON, strummed(h, m, 52, 'x--.x-.-', .75, .5), gain=-2, pan=-.4, hall=.3),
        Part('base', ACOUSTIC_BASS, bass(h, m, 28, 'r-q-'), gain=0, hall=.1),
        Part('base', neon_bass, bass(h, m, 40, 'r-r-r-rh', length=.4), gain=-10, pan=.2, hall=.15),
        Part('base', DRUMS, grid(march, SNARE, every, m, .45), gain=-7, pan=.15, hall=.35),
        Part('tension', DRUMS, grid('x..xx.x.x..xxxxx', SNARE, every, m, .85) + grid('x---x---x---x---', KICK, every, m), gain=1, hall=.3),
        Part('tension', DRUMS, grid('x-xxx-x-', CASTANETS, every, m), gain=-6, pan=.45, hall=.3),
        Part('tension', STRINGS, strummed(h, m, 45, 'x-xxx-xx', .85, .22, 3), gain=0, pan=-.2, hall=.3),
        Part('tension', MUTED, picked(h, m, 52, '0011001100110011', ring=.7), gain=-4, pan=.35, spring=.15),
        Part('fury', TRUMPET, [Note(n.start, n.length, n.pitch + 12, .95) for n in first], gain=0, pan=-.1, hall=.45),
        Part('fury', TRUMPET, [Note(n.start + 8 * m, n.length, n.pitch, .95) for n in second], gain=1, pan=.1, hall=.45),
        Part('fury', HORNS, pads(h, m, 52, 3, .85), gain=-2, hall=.35),
        Part('fury', CHOIR, pads(h, m, 59, 4, .9), gain=1, hall=.55),
        Part('fury', TIMPANI, bass(h, m, 40, 'r---r---r-rrrrrr', .9), gain=1, hall=.3),
        Part('fury', BELLS, [Note(i * m, 3, near(h[i][0], 64), .85) for i in range(0, bars, 2)], gain=-3, pan=.3, hall=.6),
    ]
    song.sting = sting('E', 'Em')
    return song


def relay() -> Song:
    """Le Dernier Relais : harmonica solitaire en sol mineur sur un rythme de train."""
    m, bars = 4, 16
    h = chords('Gm Gm Eb Bb Cm Gm D7 Gm  Bb F Cm Gm Eb Cm D7 D7')
    song = Song('relay', 88, m, bars)
    every = range(bars)
    first = line(
        'G4:.5 Bb4:.5 D5:3 | F5:.5 D5:.5 C5:.5 Bb4:.5 G4:2 | G4:1 Bb4:1 Eb5:2 | D5:3 r:1 |'
        'C5:.5 Eb5:.5 G5:2 Eb5:1 | D5:1.5 C5:.5 Bb4:2 | A4:1 C5:1 F#4:2 | G4:3 r:1', m)
    second = line(
        'D5:1 F5:1 Bb5:2 | A5:1.5 G5:.5 F5:2 | Eb5:1 G5:1 C6:1 G5:1 | Bb5:3 r:1 |'
        'G5:1 Bb5:.5 G5:.5 Eb5:2 | C5:1 Eb5:1 G5:2 | F#5:1 A5:1 D5:2 | A5:1.5 G5:.5 F#5:2', m)
    train = '..x...x...x...xo'
    song.parts = [
        Part('base', HARMONICA, first, gain=1, pan=.05, hall=.55),
        Part('base', whistle, [Note(n.start + 8 * m, n.length, n.pitch, .8) for n in second], gain=2, hall=.55),
        Part('base', twang, picked(h, m, 43, '0--12-3-', .85, 2), gain=-1, pan=-.35, spring=.3),
        Part('base', STEEL, strummed(h, m, 55, '--x---x-', .6, .3), gain=-6, pan=.4, hall=.2),
        Part('base', ACOUSTIC_BASS, bass(h, m, 31, 'r-q-'), gain=0, hall=.1),
        Part('base', DRUMS, grid(train, BRUSH, every, m, .5), gain=-8, pan=.1, hall=.2),
        Part('tension', DRUMS, grid(train, SNARE, every, m, .85) + grid('x-x-x-x-x-x-x-x-', KICK, every, m, .8), gain=1, hall=.2),
        Part('tension', BANJO, picked(h, m, 55, '0213021302130213', .75, 1), gain=-1, pan=.4, hall=.15),
        Part('tension', jaw_harp, bass(h, m, 31, 'r-rrr-rr', length=1), gain=-3, pan=-.4, hall=.15),
        Part('tension', TREMOLO, pads(h, m, 62), gain=-3, pan=-.1, hall=.35),
        Part('fury', TRUMPET, [Note(n.start, n.length, n.pitch, .95) for n in first], gain=1, pan=.1, hall=.45),
        Part('fury', TRUMPET, [Note(n.start + 8 * m, n.length, n.pitch, .95) for n in second], gain=1, pan=-.1, hall=.45),
        Part('fury', CHOIR, pads(h, m, 58, 4, .9), gain=1, hall=.55),
        Part('fury', OVERDRIVE, strummed(h, m, 43, 'x-xxx-xx', .8, .24, 2), gain=-4, pan=-.35, hall=.2),
        Part('fury', TIMPANI, bass(h, m, 38, 'r-----r-r-----rr', .9), gain=0, hall=.3),
        Part('fury', BELLS, [Note(i * m, 3, near(h[i][0], 67), .8) for i in range(0, bars, 2)], gain=-5, pan=.3, hall=.6),
    ]
    song.sting = sting('G', 'Gm')
    return song


def baron() -> Song:
    """Le Baron Neon : boléro de duel en do mineur, montre à gousset et orgue."""
    m, bars = 3, 20
    h = chords('Cm Cm Ab G7 Cm Bb Ab G7  Fm Cm Ab Eb Fm Cm D7 G7  Ab Bb G7 Cm')
    song = Song('baron', 88, m, bars)
    every = range(bars)
    theme = line(
        'C5:1.5 D5:.5 Eb5:1 | G5:2 Eb5:1 | Ab5:1.5 G5:.5 Eb5:1 | D5:3 | Eb5:1.5 F5:.5 G5:1 | Bb5:2 F5:1 | Ab5:1 G5:.5 F5:.5 Eb5:1 | D5:2 B4:1 |'
        'Ab5:1.5 G5:.5 F5:1 | Eb5:1.5 D5:.5 C5:1 | C5:1 Eb5:1 Ab5:1 | G5:3 | F5:1 Ab5:1 C6:1 | G5:2 Eb5:1 | F#5:1.5 A5:.5 F#5:1 | G5:3 |'
        'Ab5:1 C6:1 Ab5:1 | Bb5:1.5 Ab5:.5 F5:1 | G5:1 F5:1 D5:1 | C5:3', m)
    bolero = 'x-...x-...x-x-x-..'
    song.parts = [
        Part('base', MUSIC_BOX, [Note(n.start, n.length, n.pitch + 12, .7) for n in during(theme, range(0, 8), m)], gain=1, pan=.15, hall=.55),
        Part('base', twang, [Note(n.start, n.length, n.pitch - 12, .9) for n in during(theme, range(8, 20), m)], gain=2, pan=-.1, spring=.4),
        Part('base', NYLON, picked(h, m, 48, '0-213-', .75, 1.6), gain=-1, pan=-.35, hall=.35),
        Part('base', ORGAN, pads(h, m, 48, 3, .5), gain=-9, hall=.5),
        Part('base', ACOUSTIC_BASS, bass(h, m, 31, 'r-q'), gain=-1, hall=.12),
        Part('base', DRUMS, grid('x--.--x--.--x--.--', CASTANETS, every, m, .7), gain=-9, pan=.4, hall=.4),
        Part('base', neon_bass, bass(h, m, 36, 'rrrrrr', .7, .4), gain=-10, hall=.15),
        Part('tension', DRUMS, grid(bolero, SNARE, every, m, .85) + grid('x-----x-----x-----', KICK, every, m), gain=1, hall=.3),
        Part('tension', STRINGS, strummed(h, m, 48, 'x-xxx-', .85, .25, 3), gain=0, pan=-.2, hall=.35),
        Part('tension', TREMOLO, pads(h, m, 67), gain=-3, pan=.2, hall=.4),
        Part('tension', jaw_harp, bass(h, m, 36, 'r-rr-r', length=1), gain=-5, pan=.4, hall=.15),
        Part('fury', TRUMPET, [Note(n.start, n.length, n.pitch, .98) for n in theme], gain=2, hall=.5),
        Part('fury', CHOIR, pads(h, m, 60, 4, .95), gain=2, hall=.6),
        Part('fury', BRASS, strummed(h, m, 48, 'x----x', .9, .4, 3), gain=-2, pan=-.2, hall=.35),
        Part('fury', TIMPANI, bass(h, m, 36, 'r--r-r', .95), gain=1, hall=.35),
        Part('fury', BELLS, [Note(i * m, 3, near(h[i][0], 60), .9) for i in range(0, bars, 2)], gain=-3, pan=.3, hall=.6),
    ]
    song.sting = sting('C', 'Cm')
    return song


def shop() -> Song:
    """La boutique : valse country lente en sol majeur, guitare, violon et piano de saloon."""
    m, bars = 3, 24
    h = chords('G G C G Em Am D7 D7  G G C G Em D7 G G  C C G Em Am D7 G D7')
    song = Song('shop', 80, m, bars)
    every = range(bars)
    first = line(
        'B4:2 D5:1 | G4:2 A4:1 | C5:2 B4:.5 A4:.5 | B4:3 | G4:1 B4:1 E5:1 | C5:2 A4:1 | F#4:1 A4:1 C5:1 | A4:3', m)
    second = line(
        'D5:2 B4:1 | D5:1 E5:.5 D5:.5 B4:1 | E5:2 C5:1 | D5:3 | B4:1 E5:1 G5:1 | F#5:1.5 E5:.5 D5:1 | B4:3 | r:3', m)
    third = line(
        'E5:1 G5:1 E5:1 | C5:2 E5:1 | D5:2 B4:1 | G4:2 B4:1 | A4:1 C5:1 E5:1 | D5:1 C5:1 A4:1 | G4:3 | r:3', m)
    song.parts = [
        Part('base', HARMONICA, first, gain=-1, pan=.1, hall=.35),
        Part('base', FIDDLE, [Note(n.start + 8 * m, n.length, n.pitch, .65) for n in second], gain=-1, pan=-.15, hall=.4),
        Part('base', twang, [Note(n.start + 16 * m, n.length, n.pitch - 12, .75) for n in third], gain=0, pan=.1, spring=.2),
        Part('base', STEEL, picked(h, m, 43, '0-2-3-', .65, 2.4), gain=0, pan=-.35, hall=.2),
        Part('base', HONKY_TONK, strummed(h, m, 59, '-xo', .5, .6, 3), gain=-9, pan=.4, hall=.3),
        Part('base', ACOUSTIC_BASS, bass(h, m, 31, 'r--', .7), gain=-1, hall=.1),
        Part('base', DRUMS, grid('--x-x-', BRUSH, every, m, .35), gain=-15, hall=.2),
        Part('base', ACCORDION, pads(h, m, 55, 3, .4), gain=-13, pan=.2, hall=.35),
    ]
    return song


SONGS = {song.__name__: song for song in (rails, canyon, citadel, relay, baron, shop)}


def write(path: Path, audio: np.ndarray) -> None:
    with wave.open(str(path), 'wb') as file:
        file.setnchannels(2)
        file.setsampwidth(2)
        file.setframerate(SR)
        file.writeframes((np.clip(audio, -1, 1) * 32767).astype('<i2').tobytes())


def loudness(path: Path) -> float:
    report = subprocess.run(
        ['ffmpeg', '-hide_banner', '-nostats', '-i', str(path), '-af', 'ebur128=framelog=quiet', '-f', 'null', '-'],
        capture_output=True, text=True, check=True).stderr
    return float(re.findall(r'I:\s+(-?[\d.]+) LUFS', report)[-1])


def soften(audio: np.ndarray, ceiling=.89) -> np.ndarray:
    """Écrêtage doux des seules crêtes au-dessus de -4 dB."""
    knee = .63
    size = np.abs(audio)
    over = size > knee
    audio[over] = np.sign(audio[over]) * (knee + (ceiling - knee) * np.tanh((size[over] - knee) / (ceiling - knee)))
    return audio


def job(task):
    part, tempo, seconds, loop, font, scratch, seed = task
    return part.layer, render(part, tempo, seconds, loop, font, scratch, seed)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--font', type=Path, default=Path('/usr/share/sounds/sf2/FluidR3_GM.sf2'))
    parser.add_argument('--only', choices=SONGS, action='append')
    parser.add_argument('--preview', type=Path, help='dossier où écrire aussi les mixages WAV')
    options = parser.parse_args()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder, ProcessPoolExecutor(os.cpu_count()) as pool:
        scratch = Path(folder)
        for name in options.only or SONGS:
            song = SONGS[name]()
            for part in song.parts:
                last = max(note.start for note in part.notes)
                if last >= song.beats:
                    raise ValueError(f'{name} : une piste dépasse la boucle')
            tasks = [(p, song.tempo, song.seconds, True, options.font, scratch / f'{name}-{i}', i) for i, p in enumerate(song.parts)]
            tasks += [(p, 60, 0, False, options.font, scratch / f'{name}-sting-{i}', i) for i, p in enumerate(song.sting)]
            mixes: dict[str, np.ndarray] = {}
            for layer, audio in pool.map(job, tasks):
                mixes[layer] = mixes[layer] + audio if layer in mixes else audio
            if 'sting' in mixes:
                tail = np.linspace(1, 0, int(3.2 * SR))[:, None] ** 1.5
                mixes['sting'] = mixes['sting'][:len(tail)] * tail
            for layer, audio in mixes.items():
                path = scratch / f'{name}-{layer}.wav'
                audio /= np.abs(audio).max()
                write(path, audio)
                audio *= 10 ** ((LOUDNESS[layer] - loudness(path)) / 20)
                write(path, soften(audio))
                target = OUTPUT / f'{name}-{layer}.ogg'
                subprocess.run(
                    ['ffmpeg', '-v', 'error', '-y', '-i', str(path), '-c:a', 'libopus', '-b:a', BITRATES[layer], '-map_metadata', '-1', '-fflags', '+bitexact', '-flags', '+bitexact', str(target)],
                    check=True)
                print(f'{target.name:20} {len(audio) / SR:7.3f} s {loudness(path):6.1f} LUFS {target.stat().st_size / 1024:6.0f} Kio', flush=True)
            if options.preview:
                options.preview.mkdir(parents=True, exist_ok=True)
                total = np.zeros_like(mixes['base'])
                for layer in LAYERS:
                    if layer in mixes:
                        total = total + mixes[layer]
                        write(options.preview / f'{name}-{layer}.wav', soften(total * .7))


if __name__ == '__main__':
    main()
