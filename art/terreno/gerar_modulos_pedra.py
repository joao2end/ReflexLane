"""Generator of the stone terrain modules of the estilo B (D-104, ruinas bioluminescentes).

Writes the StonePiece wrapper scenes in game/assets/terreno/<module>.tscn: floors in dark
slab plates, chamfered stone walls with a cyan rune on top, low stone islands with violet
crystals and cyan glowing flowers, platforms, ramps and the old futuristic props redone as
ancient ruin pieces (rune pillars, stone lanterns, obelisks...). Module ids, footprints and
collision (the layout cells) stay the same. Edit this script, not the .tscn, then run from
the repository root:

    python art/terreno/gerar_modulos_pedra.py

Part fields (src/core/stone_piece.gd): shape (bloco, espinho, flor, coluna), role
(TerrainPiece role: laje, laje_clara, rejunte, pedra, runa, cristal, flor_rosa, junco), size,
pos (center of the base), rot (degrees), bevel, sides. Deterministic.
"""
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "assets", "terreno")

# --- dimensions (m) -------------------------------------------------------------------
CELL = 2.0
SLAB_T = 0.1              # floor slab thickness (its bottom stays within 0.15 m of the floor)
JOINT_DROP = 0.03         # joint (rejunte) top below the plates
PLATE = 1.94              # plate size inside a 2 m cell (the joint shows between plates)
PLATE_BEVEL = 0.035
WALL_H = 2.4              # tall far walls (-X, -Z)
WALL_BEVEL = 0.3
LOW_WALL_H = 1.1          # low near walls (+X, +Z): units stay visible from the camera
LOW_WALL_BEVEL = 0.25
ISLAND_H = 0.7            # inner islands: low stone (D-104: 0.45..1.2 m)
ISLAND_BEVEL = 0.2
RUNE = 0.55               # rune plate on top of a wall
RUNE_T = 0.05
RAMP_RISE = 1.0


def V(x, y, z):
    return "Vector3(%s, %s, %s)" % (_n(x), _n(y), _n(z))


def _n(v):
    s = ("%.4f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def part(shape, role, size, pos=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, sides=0):
    d = ['"shape": "%s"' % shape, '"role": "%s"' % role, '"size": %s' % V(*size), '"pos": %s' % V(*pos)]
    if any(rot):
        d.append('"rot": %s' % V(*rot))
    if bevel:
        d.append('"bevel": %s' % _n(bevel))
    if sides:
        d.append('"sides": %d' % sides)
    return "{" + ", ".join(d) + "}"


def write(name, parts, light=None):
    lines = [
        "[gd_scene format=3]",
        "",
        '[ext_resource type="Script" path="res://src/core/stone_piece.gd" id="1"]',
        "",
        '[node name="%s" type="Node3D"]' % name,
        'script = ExtResource("1")',
        "parts = [" + ", ".join(parts) + "]",
    ]
    if light:
        y, energy, rng = light
        lines += [
            "",
            '[node name="Luz" type="OmniLight3D" parent="."]',
            "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, %s, 0)" % _n(y),
            # agua_base #2fd6c8 (art/palette.json): the rune light.
            "light_color = Color(0.1843, 0.8392, 0.7843, 1)",
            "light_energy = %s" % _n(energy),
            "omni_range = %s" % _n(rng),
            "shadow_enabled = false",
        ]
    path = os.path.join(OUT, name + ".tscn")
    with open(path, "w", newline="\n", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", os.path.relpath(path, ROOT))


def floor(plate_role):
    return [
        part("bloco", "rejunte", (CELL, SLAB_T, CELL), (0, -SLAB_T - JOINT_DROP, 0)),
        part("bloco", plate_role, (PLATE, SLAB_T, PLATE), (0, -SLAB_T, 0), bevel=PLATE_BEVEL),
    ]


def wall(h, bevel):
    return [
        part("bloco", "pedra", (CELL, h, CELL), bevel=bevel),
        part("bloco", "runa", (RUNE, RUNE_T, RUNE), (0, h, 0), bevel=0.015),
    ]


# --- floors (walkable) -------------------------------------------------------------------
write("piso_liso", floor("laje"))
write("piso_painel", floor("laje_clara"))
write("piso_neon", floor("laje_clara"))
write("piso_fundo", [part("bloco", "rejunte", (CELL, SLAB_T, CELL), (0, -SLAB_T, 0))])
write("plataforma_bloco", [
    part("bloco", "pedra", (CELL, RAMP_RISE - SLAB_T, CELL), (0, -RAMP_RISE, 0)),
    part("bloco", "laje_clara", (CELL, SLAB_T, CELL), (0, -SLAB_T, 0), bevel=0.05),
])
# Ramp: a slab tilted up toward local +X (TerrainModule.rise), its top on the ground line.
ang = math.atan2(RAMP_RISE, CELL)
length = math.hypot(CELL, RAMP_RISE)
off = (SLAB_T * math.sin(ang), RAMP_RISE * 0.5 - SLAB_T * math.cos(ang), 0.0)
write("rampa_neon", [part("bloco", "laje", (length, SLAB_T, CELL), off, (0, 0, math.degrees(ang)))])

# --- D-107: floors of the semantic map (the blended ground Chao3D draws their top) ---------
# Same cells, heights, ramps and collision (TerrainMap reads the layout), no tiles on top.
SKIRT = 0.25              # Chao3D drops a rim this deep around a raised floor
FOOTING = 0.25            # buried footing slab: the floor's thickness at the outer map edge
footing = [part("bloco", "rejunte", (CELL, FOOTING, CELL), (0, -SKIRT - FOOTING, 0))]
write("chao_misturado", footing)
write("plataforma_base", [part("bloco", "pedra", (CELL, RAMP_RISE - SKIRT, CELL), (0, -RAMP_RISE, 0))])
write("rampa_base", footing)

# --- walls and islands (blocked cells) -----------------------------------------------------
write("parede_bloco", wall(WALL_H, WALL_BEVEL))
write("muro_pedra_baixo", wall(LOW_WALL_H, LOW_WALL_BEVEL))
top = ISLAND_H
write("ilha_pedra", [
    part("bloco", "pedra", (CELL, ISLAND_H, CELL), bevel=ISLAND_BEVEL),
    # One or two violet crystals at the back corner (D-104).
    part("espinho", "cristal", (0.17, 0.95, 0), (0.42, top - 0.05, -0.42), (8, 0, -10), sides=5),
    part("espinho", "cristal", (0.11, 0.55, 0), (0.66, top - 0.05, -0.12), (-6, 0, 16), sides=5),
    # Cyan glowing flowers along the front edges.
    part("flor", "runa", (0.075, 0, 0), (-0.52, top + 0.09, 0.55)),
    part("flor", "runa", (0.06, 0, 0), (-0.3, top + 0.07, 0.68)),
    part("flor", "runa", (0.07, 0, 0), (0.55, top + 0.08, 0.5)),
    part("flor", "runa", (0.065, 0, 0), (-0.64, top + 0.08, -0.48)),
    part("flor", "runa", (0.055, 0, 0), (0.12, top + 0.06, 0.7)),
])

# --- ruin props (outside the map; old futuristic ids kept) -----------------------------------
write("deco_hangar", [   # 2x2 cells: a ruined gate
    part("bloco", "pedra", (0.8, 3.0, 0.8), (-1.3, 0, 0), bevel=0.1),
    part("bloco", "pedra", (0.8, 3.0, 0.8), (1.3, 0, 0), bevel=0.1),
    part("bloco", "pedra", (3.7, 0.5, 0.95), (0, 3.0, 0), bevel=0.12),
    part("bloco", "runa", (0.5, 0.32, 0.04), (0, 3.08, 0.48)),
    part("bloco", "pedra", (0.9, 0.5, 0.7), (1.1, 0, 1.3), (0, 24, 0), bevel=0.1),
    part("bloco", "pedra", (0.6, 0.35, 0.5), (-1.2, 0, -1.4), (0, -15, 0), bevel=0.08),
])
write("deco_antena", [   # obelisk
    part("bloco", "pedra", (1.5, 0.3, 1.5), bevel=0.06),
    part("bloco", "pedra", (0.85, 2.7, 0.85), (0, 0.3, 0), bevel=0.38),
    part("bloco", "runa", (0.3, 0.7, 0.04), (0, 1.3, 0.43)),
])
write("deco_gerador", [  # stone lantern
    part("bloco", "pedra", (1.2, 0.4, 1.2), bevel=0.1),
    part("coluna", "pedra", (0.24, 1.0, 0), (0, 0.4, 0), sides=6),
    part("bloco", "pedra", (0.8, 0.1, 0.8), (0, 1.4, 0), bevel=0.03),
    part("bloco", "runa", (0.36, 0.38, 0.36), (0, 1.5, 0)),
    part("bloco", "pedra", (1.0, 0.36, 1.0), (0, 1.88, 0), bevel=0.3),
])
write("deco_barris", [   # stone urns and rubble
    part("coluna", "pedra", (0.36, 0.8, 0), (-0.4, 0, 0.2), sides=8),
    part("coluna", "pedra", (0.28, 0.6, 0), (0.45, 0, -0.3), sides=8),
    part("bloco", "pedra", (0.5, 0.3, 0.4), (0.3, 0, 0.55), (0, 30, 0), bevel=0.08),
])
write("deco_cano", [     # fallen column and its stump
    part("coluna", "pedra", (0.33, 1.7, 0), (0.75, 0.33, 0.2), (0, 0, 90), sides=8),
    part("coluna", "pedra", (0.36, 0.75, 0), (-0.55, 0, -0.45), sides=8),
])
write("luz_pilar", [     # rune pillar with its light
    part("bloco", "pedra", (0.8, 3.2, 0.8), bevel=0.15),
    part("bloco", "runa", (0.84, 0.12, 0.84), (0, 2.55, 0)),
    part("bloco", "runa", (0.3, RUNE_T, 0.3), (0, 3.2, 0)),
], light=(3.5, 1.2, 7.0))
# --- D-107: asset modules of the semantic map (scenery, placed by SemanticMapGenerator) ----
reeds = []
REEDS = [(0.0, 0.0, 1.15, 4, -3), (0.16, 0.08, 0.95, -6, 5), (-0.14, 0.1, 1.05, 5, 8),
         (0.08, -0.17, 0.85, -8, -4), (-0.2, -0.1, 0.75, 7, -9), (0.25, -0.05, 0.7, -4, 10),
         (-0.05, 0.24, 0.9, 9, 2), (0.1, 0.22, 0.65, -10, -6), (-0.24, 0.18, 0.6, 3, 12)]
for (x, z, h, rx, rz) in REEDS:
    reeds.append(part("espinho", "junco", (0.03, h, 0), (x, 0, z), (rx, 0, rz), sides=4))
write("junco", reeds)
write("cristal_violeta", [   # violet crystal cluster on a stone shard
    part("bloco", "pedra", (0.6, 0.16, 0.5), (0, 0, 0), (0, 18, 0), bevel=0.06),
    part("espinho", "cristal", (0.13, 0.9, 0), (0.04, 0.12, 0), (6, 0, -8), sides=5),
    part("espinho", "cristal", (0.09, 0.6, 0), (-0.18, 0.1, 0.1), (-10, 0, 16), sides=5),
    part("espinho", "cristal", (0.07, 0.45, 0), (0.16, 0.1, 0.15), (14, 0, 10), sides=5),
])
write("ruina_coluna", [      # broken column on its plinth, a fallen drum
    part("bloco", "pedra", (0.9, 0.22, 0.9), bevel=0.06),
    part("coluna", "pedra", (0.3, 1.35, 0), (0, 0.22, 0), sides=8),
    part("bloco", "pedra", (0.5, 0.2, 0.45), (0.05, 1.57, 0.02), (0, 25, 9), bevel=0.06),
    part("coluna", "pedra", (0.27, 0.6, 0), (0.85, 0.27, 0.35), (0, 30, 90), sides=8),
])
write("ruina_arco", [        # a small ruined gate with a rune on its lintel
    part("bloco", "pedra", (0.45, 2.0, 0.45), (-0.85, 0, 0), bevel=0.08),
    part("bloco", "pedra", (0.45, 1.3, 0.45), (0.85, 0, 0), bevel=0.08),
    part("bloco", "pedra", (2.3, 0.35, 0.55), (-0.25, 2.0, 0), (0, 0, -6), bevel=0.1),
    part("bloco", "runa", (0.3, 0.18, 0.04), (-0.3, 2.06, 0.28)),
    part("bloco", "pedra", (0.5, 0.3, 0.4), (0.9, 0, 0.7), (0, 35, 0), bevel=0.08),
])
write("poste_runa", [        # rune post along the trail
    part("bloco", "pedra", (0.42, 0.2, 0.42), bevel=0.05),
    part("coluna", "pedra", (0.12, 1.3, 0), (0, 0.2, 0), sides=6),
    part("bloco", "runa", (0.27, 0.07, 0.27), (0, 1.12, 0)),
    part("bloco", "pedra", (0.34, 0.12, 0.34), (0, 1.5, 0), bevel=0.05),
])
write("luz_poste", [     # stone lantern post
    part("coluna", "pedra", (0.12, 1.4, 0), sides=6),
    part("bloco", "runa", (0.26, 0.26, 0.26), (0, 1.4, 0)),
    part("bloco", "pedra", (0.42, 0.12, 0.42), (0, 1.66, 0), bevel=0.1),
])
