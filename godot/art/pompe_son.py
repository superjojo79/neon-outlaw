"""Monte les deux contacts du fusil à pompe depuis les bruitages du jeu.

Lancer avec FFmpeg dans le PATH : python godot/art/pompe_son.py
Le jeu place chaque contact sur sa propre image d'animation.
"""

from pathlib import Path
from subprocess import run


SONS = Path(__file__).resolve().parents[1] / "assets" / "sons"
SHUCK = (
    "[0:a]atrim=end=0.024,highpass=f=950,lowpass=f=3300,volume=1.0[slide];"
    "[0:a]atrim=end=0.031,asetrate=40000,aresample=48000,highpass=f=460,"
    "lowpass=f=4100,volume=1.55,adelay=14[click];"
    "[1:a]atrim=end=0.027,highpass=f=240,lowpass=f=2100,volume=1.25,adelay=12[stop];"
    "[slide][click][stop]amix=inputs=3:normalize=0,afade=t=out:st=0.040:d=0.013"
)
CLOSE = (
    "[0:a]atrim=end=0.040,asetrate=33000,aresample=48000,highpass=f=540,"
    "lowpass=f=3000,volume=1.45[bolt];"
    "[1:a]atrim=end=0.055,asetrate=37000,aresample=48000,highpass=f=160,"
    "lowpass=f=1850,volume=2.1,adelay=5[stop];"
    "[0:a]atrim=start=0.012:end=0.035,asetpts=PTS-STARTPTS,highpass=f=2500,"
    "lowpass=f=6500,volume=0.8,adelay=10[spring];"
    "[bolt][stop][spring]amix=inputs=3:normalize=0,afade=t=out:st=0.055:d=0.021"
)


if __name__ == "__main__":
    for name, mix in [("pump", SHUCK), ("pump_close", CLOSE)]:
        run(
            [
                "ffmpeg", "-v", "error", "-y",
                "-i", str(SONS / "metal.wav"), "-i", str(SONS / "wood.wav"),
                "-filter_complex", mix, "-ac", "1", "-ar", "48000",
                "-c:a", "pcm_s16le", str(SONS / f"{name}.wav"),
            ],
            check=True,
        )
