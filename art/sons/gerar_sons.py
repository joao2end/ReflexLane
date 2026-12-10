"""Gera os sons da v1 (D-034, D-046) por sintese simples, so com a biblioteca padrao.

Uso (na raiz do repositorio):
    python art/sons/gerar_sons.py

Saida: game/assets/sons/<evento>.wav (16-bit, mono, 22050 Hz), todos originais.
Deterministico: o ruido usa semente fixa, entao rodar de novo gera os mesmos bytes.
Sons discretos (D-013): pico em -9 dBFS e duracao abaixo de 0,6 s.
"""

import math
import os
import random
import struct
import wave

RATE = 22050
PEAK = 0.35  # ~ -9 dBFS
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "sons")
TAU = 2.0 * math.pi


def _n(seconds):
    return int(RATE * seconds)


def env_perc(i, n, attack=0.004, curve=5.0):
    """Ataque curto e queda exponencial."""
    t = i / RATE
    a = min(1.0, t / attack) if attack > 0 else 1.0
    return a * math.exp(-curve * i / n)


def tone(freqs, seconds, curve=5.0, attack=0.004, sweep=None):
    """Soma de senoides com envelope percussivo. sweep=(f0, f1) varre a 1a frequencia."""
    n = _n(seconds)
    out = [0.0] * n
    phases = [0.0] * len(freqs)
    for i in range(n):
        k = i / n
        s = 0.0
        for j, f in enumerate(freqs):
            if sweep is not None and j == 0:
                f = sweep[0] * (sweep[1] / sweep[0]) ** k
            phases[j] += TAU * f / RATE
            s += math.sin(phases[j]) / (j + 1)
        out[i] = s * env_perc(i, n, attack, curve)
    return out


def noise(seconds, seed, curve=6.0, attack=0.003, smooth=0.5, smooth_end=None):
    """Ruido filtrado (passa-baixas de 1 polo). smooth_end varia o filtro (efeito de varredura)."""
    rng = random.Random(seed)
    n = _n(seconds)
    out = [0.0] * n
    y = 0.0
    for i in range(n):
        k = i / n
        a = smooth if smooth_end is None else smooth + (smooth_end - smooth) * k
        y = a * y + (1.0 - a) * rng.uniform(-1.0, 1.0)
        out[i] = y * env_perc(i, n, attack, curve)
    return out


def seq(*parts, gap=0.0):
    """Concatena partes, com sobreposicao negativa (gap < 0) opcional."""
    out = []
    for p in parts:
        if out and gap < 0:
            ov = min(_n(-gap), len(out), len(p))
            start = len(out) - ov
            for i in range(ov):
                out[start + i] += p[i]
            out.extend(p[ov:])
        else:
            out.extend(p)
    return out


def mix(*parts):
    """Soma partes; cada parte e uma lista ou (lista, ganho)."""
    pairs = [p if isinstance(p, tuple) else (p, 1.0) for p in parts]
    out = [0.0] * max(len(p) for p, _ in pairs)
    for p, g in pairs:
        for i, v in enumerate(p):
            out[i] += v * g
    return out


def finish(samples):
    """Normaliza para PEAK e aplica fade de 5 ms nas pontas (sem estalos)."""
    peak = max(abs(v) for v in samples) or 1.0
    g = PEAK / peak
    n = len(samples)
    fade = min(_n(0.005), n // 2)
    out = []
    for i, v in enumerate(samples):
        f = 1.0
        if i < fade:
            f = i / fade
        elif i >= n - fade:
            f = (n - 1 - i) / fade
        out.append(v * g * f)
    return out


def write(name, samples):
    path = os.path.join(OUT_DIR, name + ".wav")
    data = finish(samples)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767)) for v in data))
    print("%-16s %.3f s" % (name + ".wav", len(data) / RATE))


SOUNDS = {
    # clique suave + baque curto: ataque basico que acerta
    "player_attack": lambda: mix(noise(0.09, 1, curve=9.0, smooth=0.6), (tone([180.0], 0.09, curve=8.0), 0.6)),
    # baque grave com pitch caindo: jogador leva acerto
    "player_hit": lambda: mix(tone([140.0], 0.18, curve=6.0, sweep=(140.0, 70.0)), (noise(0.12, 2, curve=8.0, smooth=0.8), 0.5)),
    # tilintar de duas notas subindo: last hit
    "last_hit": lambda: seq(tone([1320.0, 2640.0], 0.08, curve=4.0), tone([1760.0, 3520.0], 0.26, curve=5.0), gap=-0.01),
    # duas notas suaves subindo: inicio de fase
    "phase_start": lambda: seq(tone([523.25, 1046.5], 0.16, curve=3.0, attack=0.01),
                               tone([783.99, 1567.98], 0.3, curve=4.0, attack=0.01), gap=-0.03),
    # arpejo de tres notas: fase limpa
    "phase_cleared": lambda: seq(tone([523.25, 1046.5], 0.12, curve=3.0), tone([659.25, 1318.5], 0.12, curve=3.0),
                                 tone([783.99, 1567.98], 0.32, curve=4.0), gap=-0.02),
    # acorde que abre e se apaga: fim da partida
    "match_end": lambda: mix(tone([392.0], 0.56, curve=3.5, attack=0.03), (tone([523.25], 0.56, curve=3.5, attack=0.03), 0.8),
                             (tone([659.25], 0.56, curve=3.5, attack=0.03), 0.7)),
    # sopro com filtro abrindo: Q (deslize)
    "ability_q": lambda: noise(0.24, 3, curve=3.0, attack=0.06, smooth=0.95, smooth_end=0.55),
    # gota/lanca d'agua: varredura descendente
    "ability_e": lambda: mix(tone([900.0], 0.2, curve=6.0, sweep=(900.0, 280.0)), (noise(0.1, 4, curve=9.0, smooth=0.7), 0.3)),
    # onda grave que cresce: R
    "ability_r": lambda: mix(tone([220.0], 0.5, curve=3.0, attack=0.12), (tone([330.0], 0.5, curve=3.5, attack=0.12), 0.7),
                             (noise(0.5, 5, curve=3.0, attack=0.15, smooth=0.97), 0.8)),
    # zap curto subindo: Flash
    "flash": lambda: tone([600.0, 1200.0], 0.14, curve=5.0, sweep=(600.0, 2400.0)),
    # brilho suave com tremolo: Curar
    "heal": lambda: [v * (0.75 + 0.25 * math.sin(TAU * 14.0 * i / RATE))
                     for i, v in enumerate(mix(tone([659.25], 0.42, curve=3.5, attack=0.03),
                                               (tone([987.77], 0.42, curve=4.0, attack=0.05), 0.8)))],
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, make in SOUNDS.items():
        write(name, make())


if __name__ == "__main__":
    main()
