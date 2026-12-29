"""Rend les bruitages de src/audio/audio.ts en fichiers : mêmes ondes, mêmes
enveloppes, mêmes filtres que Web Audio. Aucune ressource externe.
    python art/sons.py assets/sons"""
import sys, wave
import numpy as np

RATE = 48000
rng = np.random.default_rng(1886)
NOISE = rng.uniform(-1, 1, RATE // 2)
S, T, W = 'sine', 'triangle', 'sawtooth'

# (onde, fréquence, fréquence finale ou None, durée, volume, retard)
TONES = {
    'revolver': [(T, 174, 53, .13, .13, 0), (S, 910, 410, .055, .028, .02)],
    'dual': [(T, 222, 74, .084, .089, 0), (T, 222, 74, .084, .089, .045)],
    'shotgun': [(S, 124, 36, .23, .22, 0), (T, 470, 188, .06, .037, .18), (T, 880, 386, .048, .026, .225)],
    'carbine': [(T, 287, 65, .15, .14, 0), (S, 1080, 510, .11, .037, .009)],
    'wood': [(T, 315, 96, .085, .066, 0)],
    'metal': [(S, 2480, 1830, .115, .033, 0)],
    'body': [], 'enemy': [],
    'duel': [(S, 790, 380, .65, .12, 0), (S, 1180, 571, .8, .055, 0)],
    'critical': [(T, 172, 35, .3, .22, 0)],
    'ricochet': [(S, 1840, 570, .17, .055, 0)],
    'blast': [(S, 120, 29, .49, .23, 0), (T, 221, 50, .24, .065, .103), (S, 530, 110, .35, .036, .212)],
    'hit': [(T, 175, 48, .17, .12, 0)],
    'pickup': [(S, 480, 720, .11, .07, 0), (T, 960, None, .095, .045, .062)],
    'level_complete': [(T, f, None, .36, .075, i * .093) for i, f in enumerate((220, 277.18, 329.63, 440))],
    'game_over': [(W, 110, 43, .54, .065, 0)],
    'special': [(T, 88, 460, .23, .18, 0), (S, 420, 77, .48, .12, .09)],
    'marshal': [(T, 92, 138, .42, .16, 0), (S, 440, 392, .32, .045, .16), (T, 660, 523, .4, .035, .23)],
    'baron': [(W, 58, 43, .72, .11, 0), (T, 185, 73, .58, .07, .08), (S, 880, 220, .24, .025, .31)],
    'phase': [(S, 330, 495, .22, .055, 0), (T, 495, 742, .24, .04, .09)],
    'victory': [(T, 392, None, .42, .06, 0), (T, 523.25, None, .42, .055, .12), (S, 659.25, None, .56, .05, .24)],
    'wind': [(S, 310, 95, .7, .025, 0), (T, 720, 260, .48, .012, .06)],
    # Le grave seul ne passe pas sur un haut-parleur de téléphone : un harmonique le double.
    'heart': [(S, 72, 46, .12, .30, 0), (T, 160, 95, .08, .13, 0), (S, 62, 40, .14, .24, .2), (T, 138, 82, .09, .10, .2)],
    'graze': [(S, 2300, 820, .12, .035, .015)],
}
# (coupure, coupure finale, durée, volume, retard)
NOISES = {
    'revolver': [(4300, 620, .105, .27, 0)],
    'dual': [(5700, 870, .08, .21, 0), (4600, 870, .08, .175, .045)],
    'shotgun': [(3200, 140, .235, .41, 0), (2700, 850, .067, .087, .19)],
    'carbine': [(6500, 460, .145, .31, 0)],
    'wood': [(3050, 240, .111, .17, 0)],
    'metal': [(7400, 1800, .068, .105, 0)],
    'body': [(1350, 130, .082, .12, 0)],
    'enemy': [(2800, 345, .135, .14, 0)],
    'hit': [(2250, 580, .082, .14, 0)],
    'critical': [(5200, 230, .27, .42, 0)],
    'blast': [(3850, 95, .49, .41, 0)],
    'graze': [(7000, 1200, .13, .16, 0)],
}


def sweep(first, last, n):
    return first * (last / first) ** (np.arange(n) / n)


def tone(kind, first, last, length, volume, _):
    n = int(length * RATE)
    phase = np.cumsum(sweep(first, last or first, n)) / RATE
    top = max(first, last or first)
    out = np.zeros(n)
    if kind == S:
        out = np.sin(2 * np.pi * phase)
    else:       # somme d'harmoniques, sans repliement
        for k in range(1, int(20000 / top) + 1):
            if kind == W:
                out += (2 / np.pi) * (-1) ** (k + 1) * np.sin(2 * np.pi * k * phase) / k
            elif k % 2:
                out += (8 / np.pi ** 2) * (-1) ** (k // 2) * np.sin(2 * np.pi * k * phase) / k ** 2
    rise = int(.008 * RATE)
    env = np.concatenate([np.linspace(.001, volume, rise), sweep(volume, .001, n - rise)])
    return out * env


def biquad(x, cut, band=False):
    """Filtre RBJ recalculé à chaque échantillon ; Q de 1 dB, ou 1 en passe-bande."""
    w = 2 * np.pi * cut / RATE
    a = np.sin(w) / (2 * (1 if band else 10 ** (1 / 20)))
    c = np.cos(w)
    y = np.zeros(len(x))
    x1 = x2 = y1 = y2 = 0.
    for i, v in enumerate(x):
        b0, b1, b2 = (a[i], 0, -a[i]) if band else ((1 - c[i]) / 2, 1 - c[i], (1 - c[i]) / 2)
        o = (b0 * v + b1 * x1 + b2 * x2 + 2 * c[i] * y1 - (1 - a[i]) * y2) / (1 + a[i])
        x1, x2, y1, y2 = v, x1, o, y1
        y[i] = o
    return y


def percussion(first, last, length, volume, _):
    n = int(length * RATE)
    return biquad(NOISE[:n], sweep(first, last, n)) * sweep(volume, .001, n)


def gust():
    n = int(2.4 * RATE)
    a, b = int(.65 * RATE), int(.55 * RATE)
    cut = np.concatenate([sweep(220, 850, a), sweep(850, 320, n - a)])
    env = np.concatenate([np.linspace(0, .17, b), np.linspace(.17, 0, n - b)])
    return biquad(rng.uniform(-1, 1, n), cut, True) * env


def render(name):
    parts = [(tone(*t), t[-1]) for t in TONES[name]] + [(percussion(*p), p[-1]) for p in NOISES.get(name, [])]
    if name == 'wind':
        parts.append((gust(), 0))
    out = np.zeros(max(int(d * RATE) + len(p) for p, d in parts) + 64)
    for p, d in parts:
        at = int(d * RATE)
        out[at:at + len(p)] += p
    return out


for name in TONES:
    a = render(name)
    assert abs(a).max() < 1, name
    with wave.open(f'{sys.argv[1]}/{name}.wav', 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes((a * 32767).round().astype('<i2').tobytes())
    print(f'{name:15s} {len(a) / RATE:.2f} s  pic {abs(a).max():.2f}')
