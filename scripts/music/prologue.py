"""Musique du prologue : un fichier par ambiance, plus l'effondrement du toit.

Usage : python scripts/music/prologue.py [--font banque.sf2] [--out DOSSIER] [--only incendie] [--banque-seule]
Prérequis : ceux de compose.py, et MuseScore General (MIT) pour la trompette et les
cordes de l'incendie. L'harmonica est la relecture ACE-Step ref/harmonica-base-3.ogg
(générée par IA). --banque-seule revient à la première version, entièrement FluidR3.
La partition (score) est séparée du rendu : changer d'instruments ne touche pas aux notes. Chaque fichier dure au moins autant
que ses cases jouées sans toucher (godot/view/prologue.gd).
"""
import argparse
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

from studio import DRUMS, SR, Note, Part, band, hall, high_pass, line, low_pass, neon_bass, pitch, render

OUTPUT = Path(__file__).resolve().parents[2] / 'godot' / 'assets' / 'prologue' / 'son'
TEMPO = 72
# Remplacements retenus après comparaison à l'écoute (ambiance, instrument).
SECOND_FONT = Path('/usr/share/sounds/sf2/MuseScore_General_Full.sf2')
SECOND = {('incendie', 61), ('incendie', 44)}         # trompette (cuivres) et cordes en trémolo
TAKE = Path(__file__).resolve().parent / 'ref' / 'harmonica-base-3.ogg'
LAST_NOTE_END = 6.7          # fin de la dernière note du solo, en secondes
TAIL = 2.0
LOUDNESS = -16.0
# Ambiance : durée de ses cases, en secondes.
SECONDS = {'maison': 16.5, 'refus': 10.0, 'trahison': 8.5, 'incendie': 15.0, 'ruines': 9.5,
           'syndicat': 17.0, 'camp': 8.5, 'crepuscule': 7.0, 'nom': 5.5}
MUSIC_BOX, BELLS, HARMONICA, NYLON, BASS, TREMOLO, PIZZICATO, TIMPANI = 10, 14, 22, 24, 32, 44, 45, 47
STRINGS, CHOIR, MUTED_TRUMPET, HORNS, BRASS = 48, 52, 59, 60, 61


def beat(seconds):
    return seconds * TEMPO / 60


def p(voice, notes, **kw):
    return Part('base', voice, notes, **kw)


def chord(names, start, length, velocity):
    return [Note(start, length, pitch(n), velocity) for n in names.split()]


def arpeggio(bars, velocity, order=(0, 1, 2, 3, 2, 1, 2, 1)):
    return [Note(bar * 4 + j * .5, .9, pitch(tones.split()[s]), velocity * (1.3 if not j else 1))
            for bar, tones in enumerate(bars) for j, s in enumerate(order)]


# --- Partition --------------------------------------------------------------

def score(name):
    if name == 'maison':          # le thème de Clara, en majeur
        theme = 'r:1.5 A4:.5 D5:.5 F#5:1.5|E5:1 D5:1 B4:2|A4:1.5 D5:.5 G5:2|F#5:2.5 E5:.5 D5:1|D5:3 r:1'
        arp = arpeggio(['D3 A3 D4 F#4', 'G2 D3 B3 G4', 'E3 B3 E4 G4', 'D3 A3 F#4 A4', 'D3 A3 D4 F#4'], .5)
        return [p(MUSIC_BOX, line(theme, 4, .7, 12), gain=-4, hall=.5, pan=.15),
                p(NYLON, line(theme, 4, .62), gain=-1, hall=.3),
                p(NYLON, arp, gain=-7, pan=-.3, hall=.25),
                p(STRINGS, chord('D3 A3 F#4', 8, 4, .4) + chord('D3 A3 D4', 12, 8, .4), gain=-12, hall=.5)]
    if name == 'refus':           # le Baron : un demi-ton qui insiste
        motif = [Note(2, 1.4, pitch('D4'), .7), Note(3.5, 1, pitch('Eb4'), .75), Note(4.6, 3, pitch('C#4'), .7), Note(8, 1.4, pitch('D4'), .65), Note(9.5, 2.2, pitch('C#4'), .6)]
        return [p(TREMOLO, chord('D2 A2 D3', 0, 12, .45), gain=-6, hall=.4),
                p(PIZZICATO, [Note(i, .5, pitch('D3' if i % 4 else 'A2'), .6) for i in range(12)], gain=-5, hall=.3),
                p(MUTED_TRUMPET, motif, gain=-2, hall=.45),
                p(TIMPANI, chord('D2', 0, 1, .6) + chord('D2', 8, 1, .5), gain=-6, hall=.5)]
    if name == 'trahison':        # tension, puis le coup sur « Cole a ouvert la porte »
        hit = beat(5.2)
        rise = chord('D3 F3', 0, 2.1, .35) + chord('D3 F#3', 2.1, 2.1, .45) + chord('D3 G#3', 4.2, hit - 4.2, .65)
        return [p(TREMOLO, rise + chord('D3 A3 Eb4', hit, 10 - hit, .7), gain=-4, hall=.4),
                p(NYLON, [Note(1, 2, pitch('A2'), .7), Note(3, 2, pitch('Bb2'), .75)], gain=-3, hall=.5),
                p(TIMPANI, chord('D2', hit, 2, 1.0), gain=-1, hall=.55),
                p(BELLS, chord('D4', hit, 4, .85), gain=-5, hall=.6),
                p(DRUMS, chord('C#3', hit, 2, .7), gain=-9, hall=.5)]      # cymbale
    if name == 'incendie':        # le même thème, en mineur et brisé
        theme = 'A4:1.5 D5:.5 F5:2|r:1 E5:1 r:.5 Bb4:1.5|A4:.5 r:.5 D5:.5 G5:2.5|r:1 F5:1 E5:.5 r:1.5|r:4'
        pulse = [Note(i * .5, .35, pitch('D2' if i % 8 else 'D3'), .55 + .4 * i / 36) for i in range(36)]
        strings = (chord('D3 A3 F4', 0, 4, .45) + chord('Bb2 F3 D4', 4, 4, .6) + chord('G2 D4 Bb4', 8, 4, .75)
                   + chord('D3 A3 F4 D5', 12, 5.6, .95))
        drum = [Note(b, 1, pitch('D2'), v) for b, v in [(0, .9), (4, .6), (6, .7), (8, .85), (10, .8), (12, .95),
                (13, .6), (14, .7), (15, .75), (15.5, .8), (16, .85), (16.5, .9), (17, 1.0)]]
        choir = chord('D4 F4 A4', 8, 4, .5) + chord('D4 F4 A4 D5', 12, 5.6, .8)
        return [p(BRASS, line(theme, 4, .85), gain=0, hall=.45),
                p(TREMOLO, strings, gain=-4, hall=.45),
                p(BASS, pulse, gain=-3, hall=.2),
                p(TIMPANI, drum, gain=-2, hall=.5),
                p(DRUMS, [Note(d.start, .3, 38, d.velocity) for d in drum], gain=-9, hall=.4),
                p(BELLS, chord('D4', 0, 4, .8) + chord('D4', 8, 4, .8), gain=-5, hall=.6),
                p(CHOIR, choir, gain=-7, hall=.6)]
    if name == 'ruines':          # la boîte à musique de June, qui s'arrête
        box = [Note(b, n, pitch(x), v) for b, n, x, v in [(1, 1, 'A5', .5), (2.3, .7, 'D6', .45), (3.2, 1.6, 'F6', .4), (8.4, 2.5, 'E6', .25)]]
        back = beat(4.6)
        return [p(MUSIC_BOX, box, gain=-3, hall=.7, loose=.03),
                p(STRINGS, chord('D3 A3', 0, back, .25) + chord('C3 G3 Eb4', back, 11.4 - back, .45), gain=-9, hall=.6),
                p(TIMPANI, [Note(back + i, .8, pitch('C2'), .4 + .07 * i) for i in range(6)], gain=-7, hall=.5)]
    if name == 'syndicat':        # la machine, puis l'évasion au galop (case 9, à 8,5 s)
        run = beat(8.5)
        machine = [Note(i * .5, .4, pitch('D2' if i % 4 < 3 else 'Eb2'), .75) for i in range(int(run * 2))]
        gallop = [Note(run + i + o, .2, pitch('D2'), v) for i in range(10) for o, v in ((0, .9), (.5, .55), (.75, .65))]
        drums = [Note(run + i + o, .2, k, v) for i in range(10) for o, k, v in ((0, 36, .8), (.5, 38, .5), (.75, 38, .6))]
        horns = line('r:2 D4:1 F4:1|A4:2.5 G4:.5 F4:1|E4:4', 4, .75)
        return [p(neon_bass, machine, gain=-3, hall=.15),
                p(CHOIR, chord('D3 A3', 0, run, .45), gain=-9, hall=.6),
                p(BELLS, [Note(b, 1, pitch('A4'), .4) for b in (0, 3, 6, 9)], gain=-10, hall=.6),
                p(neon_bass, gallop, gain=-4, hall=.15),
                p(DRUMS, drums, gain=-6, hall=.3),
                p(TREMOLO, chord('D3 A3 D4', run, 5, .6) + chord('Bb2 F3 D4', run + 5, 5.2, .7), gain=-7, hall=.4),
                p(HORNS, [Note(n.start + run, n.length, n.pitch, n.velocity) for n in horns], gain=-2, hall=.45)]
    if name == 'camp':            # réapprendre : la guitare reprend, hésitante
        arp = arpeggio(['D3 A3 D4 F4', 'Bb2 F3 D4 F4', 'G2 D3 B3 G4'], .5, (0, 1, 2, 1, 3, 1, 2, 1))
        return [p(NYLON, [n for n in arp if n.start < 10], gain=-3, hall=.3, loose=.015),
                p(HARMONICA, [Note(3, 1, pitch('A4'), .5), Note(4, 2, pitch('D5'), .55), Note(6.2, 1.8, pitch('C5'), .5), Note(8, 2.2, pitch('B4'), .55)],
                  gain=-6, hall=.55)]
    if name == 'crepuscule':      # le thème, seul, à l'harmonica
        solo = line('A4:.75 D5:.25 F#5:1.5 E5:.5 D5:.5 B4:1 A4:3.5', 8, .75)
        return [p(HARMONICA, [Note(n.start, n.length * .98, n.pitch, n.velocity) for n in solo], gain=0, hall=.55, loose=.02),
                p(STRINGS, chord('D3 A3', 0, 8, .3), gain=-15, hall=.5)]
    if name == 'nom':             # silence, puis une note sur « Il lui reste un nom »
        at = beat(2.0)
        return [p(NYLON, [Note(at + i * .07, 4, pitch(n), v) for i, (n, v) in enumerate((('D3', .9), ('A3', .7), ('D4', .6)))], gain=0, hall=.55),
                p(BELLS, chord('D4', at, 4, .6), gain=-7, hall=.7)]
    raise ValueError(name)


# --- Ambiances et bruits, synthétisés ----------------------------------------

def noise(rng, seconds):
    return rng.normal(0, 1, int(seconds * SR))


def wind(rng, seconds, level):
    time = np.arange(int(seconds * SR)) / SR
    out = np.stack([band(noise(rng, seconds), 250, 700) * (.55 + .45 * np.sin(2 * np.pi * .17 * time + s * 1.7))
                    + .4 * band(noise(rng, seconds), 700, 1500) * (.5 + .5 * np.sin(2 * np.pi * .11 * time + 2 + s))
                    for s in range(2)], axis=1)
    return out / np.abs(out).max() * level


def fire(rng, seconds, level):
    out = np.zeros((int(seconds * SR), 2))
    for side in range(2):
        roar = band(noise(rng, seconds), 90, 420)
        hiss = band(noise(rng, seconds), 900, 3500)
        cracks = np.zeros(len(roar))
        for at in rng.integers(0, len(cracks) - 900, int(seconds * 22)):
            size = int(rng.integers(60, 700))
            cracks[at:at + size] += rng.normal(0, 1, size) * np.exp(-np.arange(size) / (size / 5)) * rng.random() ** 2
        cracks = high_pass(cracks, 1200)
        out[:, side] = .7 * roar / np.abs(roar).max() + .14 * hiss / np.abs(hiss).max() + .9 * cracks / np.abs(cracks).max()
    return out / np.abs(out).max() * level


def collapse(rng):
    """Le toit cède : un choc grave, et des craquements que le téléphone restitue."""
    time = np.arange(int(1.8 * SR)) / SR
    thud = low_pass(noise(rng, 1.8), 140)
    wood = band(noise(rng, 1.8), 300, 2200)
    splinter = np.zeros(len(time))
    for at in rng.integers(0, int(.9 * SR), 90):
        size = int(rng.integers(100, 1400))
        splinter[at:at + size] += rng.normal(0, 1, size) * np.exp(-np.arange(size) / (size / 6))
    out = (.8 * thud / np.abs(thud).max() * np.exp(-time * 2.6) + .7 * wood / np.abs(wood).max() * np.exp(-time * 4.5)
           + .6 * splinter / np.abs(splinter).max() * np.exp(-time * 2.0))
    out = out / np.abs(out).max() * .7
    return np.stack([out, out], axis=1)


def fade(signal, rise, fall):
    time = np.arange(len(signal)) / SR
    envelope = np.minimum(1, time / max(rise, 1e-3)) * np.clip((len(signal) / SR - time) / max(fall, 1e-3), 0, 1)
    return signal * envelope[:, None]


def harmonica_take(size):
    """La prise ACE-Step, au niveau d'une piste de banque et sans son fond sonore."""
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(TAKE), '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'],
                         capture_output=True, check=True).stdout
    dry = np.frombuffer(raw, np.float32).reshape(-1, 2).astype(float)[:size]
    dry = np.stack([high_pass(high_pass(dry[:, s], 200), 200) for s in range(2)], axis=1)
    time = np.arange(len(dry)) / SR
    # Le modèle laisse un souffle après la dernière note : fondu jusqu'au silence.
    dry *= np.clip((LAST_NOTE_END + .7 - time) / .7, 0, 1)[:, None]
    loud = np.sqrt(np.convolve((dry ** 2).mean(axis=1), np.ones(4800) / 4800, 'same')[::480])
    dry *= .125 / (np.percentile(loud[loud > loud.max() * .05], 80) + 1e-9)     # +2 dB : la note tenue ressort moins
    out = np.zeros((size, 2))
    out[:len(dry)] = dry
    impulse = hall(np.random.default_rng(7))
    for s in range(2):                       # un peu de la même salle que les autres ambiances
        out[:, s] += .2 * np.convolve(out[:, s], impulse[:, s])[:size]
    return out


def mix(name, font, scratch, bank_only=False):
    seconds = SECONDS[name]
    out = np.zeros((int((seconds + 9) * SR), 2))
    for i, part in enumerate(score(name)):
        if not bank_only and part.voice == HARMONICA and name == 'crepuscule':
            sound = harmonica_take(len(out))
        else:
            bank = SECOND_FONT if not bank_only and (name, part.voice) in SECOND else font
            sound = render(part, TEMPO, seconds, False, bank, scratch, 11 + i)[:len(out)]
        out[:len(sound)] += sound
    out = fade(out[:int((seconds + TAIL) * SR)], .01, TAIL)
    rng = np.random.default_rng(sum(map(ord, name)))
    length = len(out) / SR
    if name in ('maison', 'ruines', 'crepuscule', 'camp', 'trahison'):
        level = {'maison': .04, 'ruines': .09, 'crepuscule': .06, 'camp': .03, 'trahison': .04}[name]
        out += fade(wind(rng, length, level), 1.5, 1.5)[:len(out)]
    if name == 'incendie':
        flames = fire(rng, length, .3) * np.linspace(.55, 1, int(length * SR))[:, None]
        out += fade(flames, .8, TAIL)[:len(out)]
    if name == 'camp':
        out += fade(fire(rng, length, .07), .8, TAIL)[:len(out)]
    # Rien sous 80 Hz : un téléphone ne le restitue pas et cela mange la marge.
    return np.stack([high_pass(out[:, s], 80) for s in range(2)], axis=1)


def save(path, signal):
    with wave.open(str(path), 'wb') as file:
        file.setnchannels(2)
        file.setsampwidth(2)
        file.setframerate(SR)
        file.writeframes((np.clip(signal, -1, 1) * 32767).astype(np.int16).tobytes())


def loudness(path):
    text = subprocess.run(['ffmpeg', '-i', str(path), '-af', 'ebur128', '-f', 'null', '-'],
                          capture_output=True, text=True, check=True).stderr
    return float(text.rsplit('I:', 1)[1].split()[0])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--font', type=Path, default=Path('/usr/share/sounds/sf2/FluidR3_GM.sf2'))
    parser.add_argument('--out', type=Path, default=OUTPUT)
    parser.add_argument('--only', action='append', choices=list(SECONDS))
    parser.add_argument('--banque-seule', action='store_true')
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        scratch = Path(folder) / 'piste'
        cues = {name: mix(name, args.font, scratch, args.banque_seule) for name in (args.only or SECONDS)}
        if not args.only:
            cues['effondrement'] = collapse(np.random.default_rng(5))
        # Un seul gain pour tout : les écarts entre ambiances sont voulus.
        whole = Path(folder) / 'tout.wav'
        save(whole, np.concatenate(list(cues.values())) * .5)
        gain = 10 ** ((LOUDNESS - loudness(whole)) / 20) * .5
        for name, signal in cues.items():
            raw = Path(folder) / f'{name}.wav'
            save(raw, signal * .25)
            subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(raw), '-af',
                            f'volume={gain * 4},alimiter=limit=0.89:level=false', '-ar', str(SR),
                            '-c:a', 'libvorbis', '-q:a', '4', str(args.out / f'{name}.ogg')], check=True)


if __name__ == '__main__':
    main()
