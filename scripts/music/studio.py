"""Petit studio : notation, instruments et effets utilisés par compose.py.

Les instruments acoustiques viennent d'une banque SoundFont lue par FluidSynth.
Le sifflet, la guitare twang, la guimbarde, le fouet et la basse néon sont
synthétisés ici. Toutes les pistes sont repliées sur la durée de la boucle : la
réverbération de la fin se retrouve au début et la reprise est inaudible.
"""
import re
import subprocess
import wave
from dataclasses import dataclass, field
from pathlib import Path

import mido
import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 48000
LEAD = .5
TAIL = 6.0
STEPS = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
DRUMS = -1


@dataclass
class Note:
    start: float
    length: float
    pitch: int
    velocity: float = .8


@dataclass
class Part:
    """Une piste : ses notes en temps musicaux et sa place dans le mixage."""
    layer: str
    voice: object
    notes: list[Note]
    gain: float = 0.0
    pan: float = 0.0
    hall: float = .25
    spring: float = 0.0
    low_cut: float = 0.0
    loose: float = .006


@dataclass
class Song:
    name: str
    tempo: float
    meter: int
    bars: int
    parts: list[Part] = field(default_factory=list)
    sting: list[Part] = field(default_factory=list)

    @property
    def beats(self) -> int:
        return self.bars * self.meter

    @property
    def seconds(self) -> float:
        return self.beats * 60 / self.tempo


def pitch(name: str) -> int:
    match = re.fullmatch(r'([A-G])([#b]?)(\d)', name)
    if not match:
        raise ValueError(f'Note illisible : {name}')
    letter, alteration, octave = match.groups()
    return STEPS[letter] + {'': 0, '#': 1, 'b': -1}[alteration] + 12 * (int(octave) + 1)


def line(text: str, meter: int, velocity=.8, shift=0) -> list[Note]:
    """« D5:1.5 r:.5 D4+F4:2 | … » ; chaque mesure doit tomber juste."""
    notes, start = [], 0.0
    for number, bar in enumerate(text.split('|')):
        for token in bar.split():
            names, length = token.split(':')
            accent = names.endswith('!')
            names = names.rstrip('!')
            if names != 'r':
                level = min(1.0, velocity * (1.25 if accent else 1))
                notes += [Note(start, float(length), pitch(n) + shift, level) for n in names.split('+')]
            start += float(length)
        if abs(start - (number + 1) * meter) > 1e-6:
            raise ValueError(f'Mesure {number + 1} fausse : {bar.strip()} ({start})')
    return notes


def grid(pattern: str, key: int, bars: range, meter: int, velocity=.8) -> list[Note]:
    """Motif de batterie d'une mesure : x fort, o moyen, . faible, - silence."""
    levels = {'x': 1.0, 'o': .7, '.': .42}
    step = meter / len(pattern)
    return [
        Note(bar * meter + i * step, step, key, velocity * levels[mark])
        for bar in bars for i, mark in enumerate(pattern) if mark != '-'
    ]


def hertz(note: float) -> float:
    return 440 * 2 ** ((note - 69) / 12)


def band(signal, low, high):
    return sosfilt(butter(2, [low, high], 'bandpass', fs=SR, output='sos'), signal)


def low_pass(signal, cutoff):
    return sosfilt(butter(2, cutoff, 'lowpass', fs=SR, output='sos'), signal)


def high_pass(signal, cutoff):
    return sosfilt(butter(2, cutoff, 'highpass', fs=SR, output='sos'), signal)


# --- Instruments synthétisés : (note, durée en secondes, rng) -> mono ---

def twang(note, length, rng):
    """Guitare électrique au son clair : corde de Karplus-Strong et trémolo."""
    frequency = hertz(note)
    size = int((length + 1.1) * SR)
    period = SR / frequency
    whole = int(period - 1)
    fraction = period - 1 - whole
    pick = np.zeros(size)
    burst = int(period)
    pick[:burst] = rng.uniform(-1, 1, burst)
    pick = low_pass(pick, 5200)
    pick -= .8 * np.concatenate([np.zeros(int(period * .13)), pick])[:size]
    sustain = 10 ** (-3 / (frequency * 3.8))
    taps = np.convolve([1 - fraction, fraction], [.045, .91, .045]) * sustain
    loop = np.concatenate([[1], np.zeros(whole - 1), -taps])
    string = lfilter([1], loop, pick)
    string /= np.abs(string).max() + 1e-9
    time = np.arange(size) / SR
    release = np.clip((length + 1.1 - time) / .9, 0, 1) ** 2
    tremolo = 1 - .26 * (.5 + .5 * np.sin(2 * np.pi * 5.6 * time))
    return np.tanh(string * 1.6) * release * tremolo


def jaw_harp(note, length, rng):
    """Guimbarde : harmoniques d'une note grave balayées par la bouche."""
    size = int(max(length, .32) * SR)
    time = np.arange(size) / SR
    base = hertz(note)
    top = rng.uniform(1500, 2300)
    mouth = 480 + (top - 480) * np.sin(np.pi * np.clip(time / time[-1], 0, 1)) ** 1.4
    out = np.zeros(size)
    for harmonic in range(1, int(3800 / base)):
        frequency = base * harmonic
        level = np.exp(-((frequency - mouth) / 260) ** 2) + .22 / harmonic
        out += level * np.sin(2 * np.pi * frequency * time + harmonic * .7)
    return out * np.exp(-time * 5.5) * np.clip(time / .004, 0, 1) * .3


def whip(_note, _length, rng):
    size = int(.5 * SR)
    time = np.arange(size) / SR
    noise = rng.normal(0, 1, size)
    swish = band(noise, 700, 2600) * np.where(time < .16, (time / .16) ** 3, 0) * .35
    snap = high_pass(noise, 1500) * np.where(time >= .16, np.exp(-(time - .16) * 75), 0)
    return swish + snap * .6


def neon_bass(note, length, _rng):
    """Basse électronique pulsée : la part cyberpunk du décor."""
    size = int((length + .08) * SR)
    time = np.arange(size) / SR
    base = hertz(note)
    cutoff = 230 + 1500 * np.exp(-time * 13)
    out = np.zeros(size)
    for harmonic in range(1, int(4200 / base)):
        frequency = base * harmonic
        level = 1 / (harmonic * np.sqrt(1 + (frequency / cutoff) ** 4))
        out += level * (np.sin(2 * np.pi * frequency * time) + .6 * np.sin(2 * np.pi * frequency * 1.004 * time))
    return out * np.clip(time / .004, 0, 1) * np.clip((length + .08 - time) / .08, 0, 1) * .45


def whistle(notes: list[tuple[float, float, int, float]], size: int, rng) -> np.ndarray:
    """Sifflet humain : une seule voix, avec portamento, vibrato et souffle."""
    target = np.zeros(size)
    volume = np.zeros(size)
    time = np.arange(size) / SR
    vibrato = np.zeros(size)
    last = 0
    for start, length, note, velocity in notes:
        a, b = int(start * SR), min(size, int((start + length) * SR))
        target[last:] = note
        last = a
        target[a:] = note
        volume[a:b] = velocity
        held = time[a:b] - start
        vibrato[a:b] = np.clip((held - .22) / .35, 0, 1) * .27
    glide = np.exp(-1 / (.016 * SR))
    pitch_line = lfilter([1 - glide], [1, -glide], target - target[0]) + target[0]
    pitch_line += vibrato * np.sin(2 * np.pi * 5.4 * time)
    breath = np.exp(-1 / (.022 * SR))
    volume = lfilter([1 - breath], [1, -breath], volume)
    phase = 2 * np.pi * np.cumsum(hertz(pitch_line)) / SR
    air = low_pass(rng.normal(0, 1, size), 240)
    air /= air.std()
    return volume * (np.sin(phase) * (1 + .09 * air) + .05 * np.sin(2 * phase) + .055 * air * np.cos(phase)) * .6


# --- Rendu ---

def play_soundfont(program: int, events, size: int, font: Path, scratch: Path) -> np.ndarray:
    ticks = 960
    midi = mido.MidiFile(ticks_per_beat=ticks)
    track = mido.MidiTrack()
    midi.tracks.append(track)
    channel = 9 if program == DRUMS else 0
    track.append(mido.MetaMessage('set_tempo', tempo=1_000_000))
    if channel == 0:
        track.append(mido.Message('program_change', program=program, channel=0))
    messages = []
    for start, length, note, velocity in events:
        level = max(1, min(127, round(velocity * 127)))
        messages.append((round((start + length) * ticks), 0, note, 0))
        messages.append((round(start * ticks), 1, note, level))
    now = 0
    for tick, on, note, level in sorted(messages):
        kind = 'note_on' if on else 'note_off'
        track.append(mido.Message(kind, note=note, velocity=level, channel=channel, time=tick - now))
        now = tick
    source, target = scratch.with_suffix('.mid'), scratch.with_suffix('.wav')
    midi.save(source)
    subprocess.run(
        ['fluidsynth', '-ni', '-q', '-R', '0', '-C', '0', '-g', '.7', '-r', str(SR), '-F', str(target), str(font), str(source)],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    with wave.open(str(target)) as file:
        audio = np.frombuffer(file.readframes(file.getnframes()), np.int16).reshape(-1, 2) / 32768
    out = np.zeros((size, 2))
    out[:min(size, len(audio))] = audio[:size]
    return out


def hall(rng) -> np.ndarray:
    """Grande salle : queue de 2,6 s dont les aigus s'éteignent plus vite."""
    time = np.arange(int(2.9 * SR)) / SR
    out = np.zeros((len(time), 2))
    for low, high, decay in ((120, 700, 2.6), (700, 2500, 2.0), (2500, 7500, 1.1)):
        for side in range(2):
            out[:, side] += band(rng.normal(0, 1, len(time)), low, high) * np.exp(-6.9 * time / decay)
    out = np.concatenate([np.zeros((int(.024 * SR), 2)), out])
    return out / np.sqrt((out ** 2).sum(axis=0))


def spring(rng) -> np.ndarray:
    """Réverbération à ressort des amplis : échos rapprochés et dispersés."""
    size = int(1.7 * SR)
    out = np.zeros((size, 2))
    for side in range(2):
        for echo in range(1, 26):
            length = int((.012 + .0016 * echo) * SR)
            time = np.arange(length) / SR
            chirp = np.sin(2 * np.pi * (4200 * time - (4200 - 350) * time ** 2 / (2 * time[-1])))
            start = int((echo * (.041 + .003 * side) + rng.uniform(0, .003)) * SR)
            stop = min(size, start + length)
            out[start:stop, side] += (chirp * np.hanning(length))[:stop - start] * (-.8) ** echo
    return out / np.sqrt((out ** 2).sum(axis=0))


def render(part: Part, tempo: float, seconds: float, loop: bool, font: Path, scratch: Path, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    size = int((LEAD + seconds + TAIL) * SR)
    beat = 60 / tempo
    events = sorted(
        (LEAD + n.start * beat + rng.uniform(-1, 1) * part.loose, n.length * beat, n.pitch, n.velocity * rng.uniform(.92, 1.04))
        for n in part.notes
    )
    if isinstance(part.voice, int):
        dry = play_soundfont(part.voice, events, size, font, scratch)
    elif part.voice is whistle:
        dry = np.repeat(whistle(events, size, rng)[:, None], 2, axis=1)
    else:
        mono = np.zeros(size)
        for start, length, note, velocity in events:
            sound = part.voice(note, length, rng) * velocity
            at = int(start * SR)
            mono[at:at + len(sound)] += sound[:size - at]
        dry = np.repeat(mono[:, None], 2, axis=1)
    if part.low_cut:
        dry = np.stack([high_pass(dry[:, side], part.low_cut) for side in range(2)], axis=1)
    # Niveau de référence mesuré sur les passages joués, puis gain choisi au mixage.
    loud = np.sqrt(np.convolve((dry ** 2).mean(axis=1), np.ones(4800) / 4800, 'same')[::480])
    dry *= .1 / (np.percentile(loud[loud > loud.max() * .05], 80) + 1e-9) * 10 ** (part.gain / 20)
    angle = (part.pan + 1) * np.pi / 4
    dry = dry * np.array([np.cos(angle), np.sin(angle)]) * np.sqrt(2)
    room = np.random.default_rng(7)
    wet = dry.copy()
    for amount, response in ((part.hall, hall), (part.spring, spring)):
        if amount:
            impulse = response(room)
            wet += amount * np.stack([fftconvolve(dry[:, s], impulse[:, s])[:size] for s in range(2)], axis=1)
    lead = int(LEAD * SR)
    if not loop:
        return wet[lead - int(.02 * SR):]
    length = round(seconds * SR)
    folded = np.zeros((length, 2))
    np.add.at(folded, (np.arange(size) - lead) % length, wet)
    return folded
