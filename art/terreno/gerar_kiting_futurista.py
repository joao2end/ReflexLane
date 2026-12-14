"""Generator of the Kiting futuristic explorable map layout (D-070, D-074).

Writes game/data/terreno/layouts/kiting_futurista.json (layout cell = 2 m), the data
TerrainBuilder draws and TerrainMap walks. Edit this script, not the JSON, then run
from the repository root:

    python art/terreno/gerar_kiting_futurista.py

An optional argument overrides the output path. Output is deterministic.
"""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
out_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    ROOT, "game", "data", "terreno", "layouts", "kiting_futurista.json")
N0, N1 = -16, 15          # interior cells (playable 64 x 64 m)
cells = {}                # (i, j) -> (module, rot, y)


def put(i, j, m, rot=0, y=0.0):
    cells[(i, j)] = (m, rot, y)


# --- floors -------------------------------------------------------------------
for i in range(N0, N1 + 1):
    for j in range(N0, N1 + 1):
        in_clear = -8 <= i <= 7 and -8 <= j <= 7
        lane = (i in (-1, 0)) or (j in (-1, 0))
        if in_clear:
            ring = i in (-8, 7) or j in (-8, 7)
            put(i, j, "piso_neon" if ring else "piso_painel")
        elif lane:
            put(i, j, "piso_painel")
        else:
            # Smooth outer zones; a darker gutter along the border walls frames the map.
            # D-104: the outer slabs mix two plate tones (deterministic hash), the subtle
            # plates of the ancient stone floor.
            gutter = i in (N0, N1) or j in (N0, N1)
            light = ((i * 7 + j * 13) ^ (i * j)) % 5 == 0
            put(i, j, "piso_fundo" if gutter else ("piso_painel" if light else "piso_liso"))

# --- raised platforms (y = 1 m) with ramps -------------------------------------
PLAT_Y = 1.0
def platform(i0, i1, j0, j1):
    for i in range(i0, i1 + 1):
        for j in range(j0, j1 + 1):
            put(i, j, "plataforma_bloco", 0, PLAT_Y)

# D-104: inner obstacles are low stone islands; the low near border walls are their own
# module (stone wall with a rune), so the two roles never share a module id.
OB = "ilha_pedra"
LOW_WALL = "muro_pedra_baixo"
# P1: x 18..26, z -26..-18; ramps from the west (high +X) and from the north (high -Z).
platform(9, 12, -13, -10)
put(8, -12, "rampa_neon", 0); put(8, -13, OB); put(8, -11, OB)
put(10, -9, "rampa_neon", 90); put(9, -9, OB); put(11, -9, OB)
# P2: x -26..-18, z 18..26; ramp from the east (high -X).
platform(-13, -10, 9, 12)
put(-9, 10, "rampa_neon", 180); put(-9, 9, OB); put(-9, 11, OB)
# P3 (small lookout): x -26..-22, z -26..-22; ramp from the south (high -Z... from +z side).
platform(-13, -12, -13, -12)
put(-12, -11, "rampa_neon", 90); put(-13, -11, OB); put(-11, -11, OB)

# --- obstacles (cover for kiting, walls for the E) --------------------------------
def block(i0, i1, j0, j1):
    for i in range(i0, i1 + 1):
        for j in range(j0, j1 + 1):
            put(i, j, OB)

block(11, 12, 3, 4)        # 2x2 east
block(-13, -12, -5, -4)    # 2x2 west
block(3, 5, -12, -12)      # L south-ish
block(5, 5, -11, -11)
block(-5, -4, 11, 12)      # 2x2 north
block(9, 9, 9, 11)         # bar near +x+z
block(11, 12, 12, 12)
block(-12, -11, 4, 4)      # bar west
block(13, 14, -6, -6)      # corridor east
block(13, 14, -3, -3)
block(-6, -6, -14, -13)    # pillars south
block(2, 2, 13, 14)        # pillar north

# --- border walls (outside the playable rect) ---------------------------------
for k in range(N0 - 1, N1 + 2):
    put(N0 - 1, k, "parede_bloco")   # far side (-X): tall
    put(k, N0 - 1, "parede_bloco")   # far side (-Z): tall
    put(N1 + 1, k, LOW_WALL)         # near side (+X): low, keeps units visible
    put(k, N1 + 1, LOW_WALL)         # near side (+Z)

# --- outer ground ring + decoration (all outside the playable rect) ------------------
for i in range(N0 - 9, N1 + 10):
    for j in range(N0 - 9, N1 + 10):
        if (i, j) in cells:
            continue
        if N0 - 1 <= i <= N1 + 1 and N0 - 1 <= j <= N1 + 1:
            continue
        put(i, j, "piso_fundo")

deco = [
    ("deco_hangar", -21, -6, 90), ("deco_hangar", -6, -21, 0), ("deco_hangar", -21, 8, 90),
    ("deco_antena", -19, 3, 0), ("deco_antena", 6, -19, 90),
    ("luz_pilar", -19, -12, 0), ("luz_pilar", -12, -19, 0), ("luz_pilar", -19, 14, 0), ("luz_pilar", 14, -19, 0),
    ("deco_gerador", -19, -2, 90), ("deco_gerador", 1, -19, 0), ("deco_gerador", -19, -16, 0),
    ("deco_barris", 17, 4, 90), ("deco_barris", 4, 17, 0), ("deco_barris", 17, -10, 90), ("deco_barris", -10, 17, 0),
    ("deco_cano", 17, 10, 0), ("deco_cano", 10, 17, 90), ("deco_cano", 17, -4, 0), ("deco_cano", -4, 17, 90),
]
out = []
for (i, j) in sorted(cells):
    m, rot, y = cells[(i, j)]
    c = {"m": m, "x": i, "z": j, "rot": rot}
    if y:
        c["y"] = y
    out.append(c)
# Decoration stands on the outer ground (extra cells on top of the floor ring).
for m, i, j, rot in deco:
    out.append({"m": m, "x": i, "z": j, "rot": rot})

lines = ['{"id": "kiting_futurista", "style": "futurista", "bounds": [-32, -32, 64, 64], "cells": [']
lines.append(",\n".join(json.dumps(c) for c in out))
lines.append("]}")
open(out_path, "w", newline="\n").write("\n".join(lines) + "\n")
print(len(out), "cells")
