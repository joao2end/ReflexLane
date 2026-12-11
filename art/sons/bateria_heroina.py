"""D-081: soft electronic drum elements for the hero's attack and abilities.

Assets are code: this script writes game/assets/sons/hero_*.wav. Each element is a
synthesized drum body tuned to C (the Sfx autoload pitches it onto the chord of the
soundtrack, D-080) layered with a short transient taken from a Kenney CC0 recording
vendored in art/vendor/kenney/ (credits: game/assets/sons/CREDITOS.md).

Run from the repository root:  python art/sons/bateria_heroina.py
Needs only the Python standard library plus ffmpeg on PATH (or FFMPEG_BIN) to decode
the Kenney .ogg files. Deterministic: same input, same bytes.
"""

import math
import os
import random
import shutil
import struct
import subprocess
import sys
import wave

RATE = 44100
PEAK = 0.7  # -3 dBFS: soft elements, the mix level comes from data/sons.tres
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
KENNEY = os.path.join(ROOT, "art", "vendor", "kenney")
OUT = os.path.join(ROOT, "game", "assets", "sons")
C3, C4, C5 = 130.81, 261.63, 523.25


# --- io ------------------------------------------------------------------------------

def ffmpeg_bin():
    b = os.environ.get("FFMPEG_BIN") or shutil.which("ffmpeg")
    if not b:
        sys.exit("ffmpeg not found: put it on PATH or set FFMPEG_BIN")
    return b


def kenney(pack, name, start=0.0, seconds=None):
    """Mono float samples of a Kenney recording (art/vendor/kenney/<pack>/Audio/<name>)."""
    path = os.path.join(KENNEY, pack, "Audio", name)
    raw = subprocess.run([ffmpeg_bin(), "-v", "error", "-i", path, "-f", "f32le", "-ac", "1",
                          "-ar", str(RATE), "-"], check=True, capture_output=True).stdout
    x = list(struct.unpack("<%df" % (len(raw) // 4), raw))
    a = int(start * RATE)
    b = len(x) if seconds is None else min(len(x), a + int(seconds * RATE))
    return x[a:b]


def write_wav(name, x):
    peak = max(1e-9, max(abs(v) for v in x))
    x = [v * PEAK / peak for v in x]
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(round(max(-1.0, min(1.0, v)) * 32767))) for v in x))
    print("wrote", os.path.relpath(path, ROOT), "%.3f s" % (len(x) / RATE))


# --- dsp -----------------------------------------------------------------------------

def n_of(seconds):
    return int(seconds * RATE)


def zeros(seconds):
    return [0.0] * n_of(seconds)


def lowpass(x, hz):
    a = 1.0 - math.exp(-2.0 * math.pi * hz / RATE)
    y, out = 0.0, []
    for v in x:
        y += a * (v - y)
        out.append(y)
    return out


def highpass(x, hz):
    lp = lowpass(x, hz)
    return [v - l for v, l in zip(x, lp)]


def noise(seconds, seed):
    r = random.Random(seed)
    return [r.uniform(-1.0, 1.0) for _ in range(n_of(seconds))]


def env_exp(n, tau, attack=0.002):
    a = max(1, n_of(attack))
    return [min(1.0, i / a) * math.exp(-i / RATE / tau) for i in range(n)]


def fades(x, attack=0.002, release=0.01):
    n = len(x)
    a, r = max(1, n_of(attack)), max(1, n_of(release))
    return [v * min(1.0, i / a) * min(1.0, (n - 1 - i) / r) for i, v in enumerate(x)]


def mul(x, e):
    return [a * b for a, b in zip(x, e)]


def mix(*layers):
    """(gain, samples) pairs summed; length of the longest."""
    n = max(len(s) for _, s in layers)
    out = [0.0] * n
    for g, s in layers:
        for i, v in enumerate(s):
            out[i] += g * v
    return out


def sweep_sine(seconds, f0, f1, tau):
    """Sine whose pitch glides from f0 to f1 with time constant tau."""
    ph, out = 0.0, []
    for i in range(n_of(seconds)):
        t = i / RATE
        ph += 2.0 * math.pi * (f1 + (f0 - f1) * math.exp(-t / tau)) / RATE
        out.append(math.sin(ph))
    return out


def tone(seconds, f, partials=((1.0, 1.0),)):
    """Sum of sine partials (ratio, gain) at base frequency f."""
    return [sum(g * math.sin(2.0 * math.pi * f * r * i / RATE) for r, g in partials)
            for i in range(n_of(seconds))]


def transient(x, seconds, hp_hz=300.0):
    """First `seconds` of a recording, high-passed and faded: just the attack."""
    x = highpass(x[:n_of(seconds)], hp_hz)
    return fades(x, 0.001, seconds * 0.6)


# --- elements (one per hero event, D-081) ----------------------------------------------------

def rimshot():  # basic attack
    n = n_of(0.16)
    body = mul(tone(0.16, C5, ((1.0, 1.0), (2.76, 0.35))), env_exp(n, 0.035))
    click = transient(kenney("impact-sounds", "impactGeneric_light_000.ogg"), 0.03, 800.0)
    return fades(mix((1.0, body), (0.5, click)))


def closed_hat():  # hero projectile
    n = n_of(0.09)
    hiss = mul(lowpass(highpass(noise(0.09, 11), 6000.0), 11000.0), env_exp(n, 0.02))
    tick = transient(kenney("impact-sounds", "impactGlass_light_000.ogg"), 0.04, 3000.0)
    ring = mul(tone(0.09, C5 * 4), env_exp(n, 0.012))
    return fades(mix((1.0, hiss), (0.45, tick), (0.12, ring)))


def soft_clap():  # Q
    n = n_of(0.26)
    band = lowpass(highpass(noise(0.26, 23), 900.0), 3500.0)
    e = []
    for i in range(n):
        t = i / RATE
        v = 0.5 * math.exp(-t / 0.07)
        for b in (0.0, 0.012, 0.024):
            if t >= b:
                v += math.exp(-(t - b) / 0.005)
        e.append(min(1.0, i / n_of(0.001)) * v)
    clap = mul(band, e)
    body = mul(tone(0.26, C4, ((1.0, 1.0), (1.5, 0.3))), env_exp(n, 0.05))
    step = transient(kenney("impact-sounds", "footstep_concrete_000.ogg"), 0.05, 400.0)
    return fades(mix((1.0, clap), (0.35, body), (0.4, step)))


def brush():  # Q dash
    n = n_of(0.22)
    swish = lowpass(highpass(noise(0.22, 37), 2000.0), 7000.0)
    e = [math.sin(math.pi * min(1.0, i / n)) ** 2 for i in range(n)]
    cloth = transient(kenney("rpg-audio", "cloth4.ogg"), 0.22, 1500.0)
    tick = mul(tone(0.22, C5 * 2), env_exp(n, 0.015))
    return fades(mix((1.0, mul(swish, e)), (0.6, cloth), (0.1, tick)), 0.004, 0.02)


def shaker_swell():  # W
    n = n_of(0.36)
    grains = lowpass(highpass(noise(0.36, 41), 4000.0), 9000.0)
    e = [(i / n) ** 1.8 * math.exp(-max(0.0, i / RATE - 0.28) / 0.02) for i in range(n)]
    coins = transient(kenney("rpg-audio", "handleCoins.ogg"), 0.3, 3000.0)
    shimmer = mul(tone(0.36, C5 * 2, ((1.0, 1.0), (1.5, 0.5))), e)
    return fades(mix((1.0, mul(grains, e)), (0.2, coins), (0.08, shimmer)), 0.004, 0.03)


def electro_tom():  # E
    n = n_of(0.45)
    body = mul(sweep_sine(0.45, C3 * 1.6, C3, 0.05), env_exp(n, 0.16, 0.003))
    knock = transient(kenney("impact-sounds", "impactGeneric_light_001.ogg"), 0.04, 600.0)
    return fades(mix((1.0, body), (0.3, knock)), 0.002, 0.03)


# R swell length: the reverse crash peaks at its end, so it stays short enough for the peak
# to land right after the command (bug "habilidades sem som": at 0.8 s the peak came late).
CRASH_SECONDS = 0.5


def reverse_crash():  # R
    n = n_of(CRASH_SECONDS)
    wash = lowpass(highpass(noise(CRASH_SECONDS, 53), 3000.0), 10000.0)
    e = [(math.exp(3.5 * i / n) - 1.0) / (math.exp(3.5) - 1.0) for i in range(n)]
    metal = kenney("sci-fi-sounds", "impactMetal_000.ogg", 0.0, CRASH_SECONDS)
    metal = highpass(metal[::-1], 2500.0)
    metal = metal + [0.0] * (n - len(metal))
    pad = mul(tone(CRASH_SECONDS, C4, ((1.0, 1.0), (1.5, 0.5), (2.0, 0.3))), e)
    return fades(mix((1.0, mul(wash, e)), (0.25, mul(metal, e)), (0.12, pad)), 0.01, 0.03)


def zap_tom():  # Flash
    n = n_of(0.24)
    body = mul(sweep_sine(0.24, C5 * 2.0, C4, 0.025), env_exp(n, 0.07, 0.001))
    field = transient(kenney("sci-fi-sounds", "forceField_000.ogg"), 0.08, 2000.0)
    return fades(mix((1.0, body), (0.25, field)), 0.001, 0.02)


def soft_bell():  # Heal
    n = n_of(0.9)
    out = []
    for i in range(n):
        t = i / RATE
        mod = 1.2 * math.exp(-t / 0.25) * math.sin(2.0 * math.pi * C5 * 3.5 * t)
        out.append(math.sin(2.0 * math.pi * C5 * t + mod))
    bell = mul(out, env_exp(n, 0.3, 0.003))
    low = mul(tone(0.9, C4), env_exp(n, 0.2, 0.004))
    ting = transient(kenney("impact-sounds", "impactBell_heavy_000.ogg"), 0.02, 2000.0)
    return fades(mix((1.0, bell), (0.3, low), (0.15, ting)), 0.003, 0.05)


ELEMENTS = {
    "hero_rim.wav": rimshot,
    "hero_hat.wav": closed_hat,
    "hero_clap.wav": soft_clap,
    "hero_brush.wav": brush,
    "hero_shaker.wav": shaker_swell,
    "hero_tom.wav": electro_tom,
    "hero_crash.wav": reverse_crash,
    "hero_zap.wav": zap_tom,
    "hero_bell.wav": soft_bell,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    for name, fn in ELEMENTS.items():
        if only and name not in only:
            continue
        write_wav(name, fn())


if __name__ == "__main__":
    main()
