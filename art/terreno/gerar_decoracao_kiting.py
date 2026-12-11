"""Generator of the Kiting decoration (D-101): nature + futuristic props around the map.

Writes game/data/terreno/decoracao/kiting_futurista.json, the data DecorationBuilder draws
(layer Decoracao3D of the Kiting, outside Arena3D). Edit this script, not the JSON, then run
from the repository root (after the nature pipeline, it reads the model radii from
game/assets/natureza/manifest.json):

    python art/terreno/gerar_decoracao_kiting.py

Rules (tests/CONTRATO_cenario_detalhes.md): nothing on a walkable point (outside the playable
rect, or inside the obstacle blocks of the layout as planters, D-103: the nature the game
camera sees from the route midpoints and the platform ramps); tall things (trees)
only away from the +X/+Z sides, the ones near the camera (pitch -55, yaw 45); no light
neon/cyan props near the map (readability); variety of scale and yaw. Deterministic.
"""
import json, math, os, random, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
out_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    ROOT, "game", "data", "terreno", "decoracao", "kiting_futurista.json")
manifest = json.load(open(os.path.join(ROOT, "game", "assets", "natureza", "manifest.json"), encoding="utf-8"))
NAT = {m["name"]: m for m in manifest["models"]}

HALF = 32.0               # playable rect [-32, 32]^2 (layout bounds)
WALL = 34.3               # border walls fill [32, 34]: nothing low inside this square
TALL_NEAR = 37.8          # near sides (+X, +Z): tall things start this far out
OUTER = 49.0              # outer floor ring ends at 50 m
OB_TOP = 1.6              # top of obstaculo_baixo (flower beds on the 2x2 blocks)
TALL_H = 1.5              # taller than this counts as tall (trees)
TREE_TRIS_CAP = 46000     # trees in total (budget of the layer: 150k triangles, D-002)
## Futuristic props (library modules, no cyan neon near the map) and their ground radius.
PROP_R = {"luz_poste": 0.45, "deco_antena": 1.2, "deco_cano": 1.25}
## Models with shadows (the trees: few surfaces, the rest stays shadowless, D-002 budget).
SHADOWS = ["CommonTree_1", "CommonTree_3", "PineTree_2", "PineTree_4"]

## Cluster themes: (model, weight).
THEMES = {
    "bosque": [("CommonTree_3", 3), ("PineTree_2", 3), ("PineTree_4", 2), ("CommonTree_1", 2),
               ("Bush_1", 2), ("Bush_2", 2), ("BushBerries_1", 1), ("Rock_Moss_2", 1), ("Grass", 2)],
    "canteiro": [("Flowers", 4), ("Plant_5", 2), ("Grass_Short", 3), ("Grass", 2), ("Rock_1", 1), ("Bush_2", 1)],
    "pedras": [("Rock_3", 3), ("Rock_1", 2), ("Rock_Moss_2", 2), ("Grass_Short", 2), ("TreeStump_Moss", 1), ("Bush_1", 1)],
}
## Near sides: low things only up to TALL_NEAR.
LOW_THEMES = {
    "canteiro": THEMES["canteiro"],
    "pedras": [("Rock_3", 3), ("Rock_1", 2), ("Rock_Moss_2", 2), ("Grass_Short", 3), ("TreeStump_Moss", 1)],
    "moita": [("Bush_1", 2), ("Bush_2", 3), ("BushBerries_1", 1), ("Grass", 2), ("Flowers", 1)],
}

rng = random.Random(101)
items = []
taken = []                # (x, z, r)
# Props of the layout (kiting_futurista.json "deco" cells), as rects to keep clear.
LAYOUT_DECO = [(-21, -6, 2), (-6, -21, 2), (-21, 8, 2), (-19, 3, 1), (6, -19, 1), (-19, -12, 1), (-12, -19, 1),
               (-19, 14, 1), (14, -19, 1), (-19, -2, 1), (1, -19, 1), (-19, -16, 1), (17, 4, 1), (4, 17, 1),
               (17, -10, 1), (-10, 17, 1), (17, 10, 1), (10, 17, 1), (17, -4, 1), (-4, 17, 1)]
for i, j, f in LAYOUT_DECO:
    taken.append((2 * i + f, 2 * j + f, f * 1.45))


def radius(m, s):
    return (NAT[m]["radius"] if m in NAT else PROP_R[m]) * s


def height(m, s):
    return NAT[m]["height"] * s if m in NAT else 2.0


def clear(x, z, r):
    for (a, b, q) in taken:
        if (x - a) ** 2 + (z - b) ** 2 < (r + q) ** 2:
            return False
    return True


def allowed(x, z, r, tall):
    """Outside the walls (square test), and tall things away from the near sides."""
    if abs(x) > OUTER - r * 0.5 or abs(z) > OUTER - r * 0.5:
        return False
    lo_x, hi_x, lo_z, hi_z = x - r, x + r, z - r, z + r
    inside_walls = hi_x > -WALL and lo_x < WALL and hi_z > -WALL and lo_z < WALL
    if inside_walls:
        return False
    if tall:
        near = hi_x > -WALL and lo_x < TALL_NEAR and hi_z > -WALL and lo_z < TALL_NEAR
        if near:
            return False
    return True


def put(m, x, z, rot, s, y=0.0):
    it = {"m": m, "x": round(x, 2), "z": round(z, 2), "rot": round(rot, 1), "scale": round(s, 3)}
    if y:
        it["y"] = round(y, 3)
    items.append(it)
    taken.append((x, z, radius(m, s) * 0.8))


def tree_tris():
    return sum(NAT[it["m"]]["tris"] for it in items if NAT.get(it["m"], {}).get("kind") == "arvore")


def pick(theme):
    tot = sum(w for _, w in theme)
    k = rng.uniform(0, tot)
    for m, w in theme:
        k -= w
        if k <= 0:
            return m
    return theme[-1][0]


def scale_for(m):
    if NAT.get(m, {}).get("kind") == "arvore":
        return rng.uniform(0.85, 1.3)
    return rng.uniform(0.75, 1.25)


def cluster(cx, cz, spread, n, theme, low_only=False):
    placed = 0
    for _ in range(n * 12):
        if placed >= n:
            break
        m = pick(theme)
        s = scale_for(m)
        a = rng.uniform(0, math.tau)
        d = spread * math.sqrt(rng.random())
        x, z = cx + d * math.cos(a), cz + d * math.sin(a)
        r = radius(m, s)
        tall = height(m, s) > TALL_H
        if NAT.get(m, {}).get("kind") == "arvore" and tree_tris() + NAT[m]["tris"] > TREE_TRIS_CAP:
            continue
        if low_only and tall:
            continue
        if not allowed(x, z, r, tall) or not clear(x, z, r * 0.8):
            continue
        y = -0.08 if NAT.get(m, {}).get("kind") == "pedra" else 0.0
        put(m, x, z, rng.uniform(0, 360), s, y)
        placed += 1


# --- planters on the obstacles inside the map (D-103: nature seen by the game camera) ----
# Every obstacle block of gerar_kiting_futurista.py near a typical heroine spot (route
# midpoints, platform ramps) becomes a raised planter: low trees, bushes, rocks, grass and
# flowers on its top (y = OB_TOP). The items hug the face that looks at the spot (the fog
# keeps a blocked cell clear only near the face the heroine sees) and their whole footprint
# (model radius x scale) stays on the block plus the non-walkable band around it (BAND).
# Trees go on blocks whose camera side (+X/+Z) is not a walkway, or deep enough on the top,
# so they never hide the ground from the camera.
BAND = 0.3                # TerrainMap.MARGIN (0.4) minus a safety gap


## The obstacle is an open frame (rim at OB_TOP, hollow inside): the plants grow from inside
## it, sunk so only the crown shows above the rim (fraction SHOW of the height), the low trees
## stand on the ground inside. Per kind: scale boost of the recipe and visible fraction.
BOOST = {"arvore": 1.0, "arbusto": 1.35, "flor": 1.3, "grama": 1.35, "pedra": 1.1, "planta": 1.2}
SHOW = {"arbusto": 0.7, "flor": 0.8, "grama": 0.8, "pedra": 0.6, "planta": 0.8}
TREE_Y = 0.15


def planter(x0, z0, x1, z1, face, recipe):
    """Block [x0, x1] x [z0, z1] (m); face in -x/+x/-z/+z (side toward the spot); recipe
    (model, u, depth, scale): u in 0..1 along the face, depth (m) in from the face. Items
    are nudged inward so their footprint stays on the block plus BAND."""
    for m, u, depth, s in recipe:
        kind = NAT[m]["kind"]
        s *= BOOST[kind]
        if face in ("-x", "+x"):
            z = z0 + u * (z1 - z0)
            x = x0 + depth if face == "-x" else x1 - depth
        else:
            x = x0 + u * (x1 - x0)
            z = z0 + depth if face == "-z" else z1 - depth
        r = NAT[m]["radius"] * s
        lo_x, hi_x, lo_z, hi_z = x0 - BAND + r, x1 + BAND - r, z0 - BAND + r, z1 + BAND - r
        if lo_x > hi_x or lo_z > hi_z:
            raise SystemExit("planter item %s (r %.2f) does not fit its block" % (m, r))
        x, z = min(max(x, lo_x), hi_x), min(max(z, lo_z), hi_z)
        y = TREE_Y if kind == "arvore" else max(0.0, OB_TOP - SHOW[kind] * NAT[m]["height"] * s)
        put(m, x, z, rng.uniform(0, 360), s, y)

TREE_S = 0.62             # low trees on the planters ("arvores baixas", D-103)
# East route midpoint (24, 0): 2x2 block at x 22..26, z 6..10 and the bar at x 26..30, z -6..-4.
planter(22, 6, 26, 10, "-z", [("CommonTree_3", 0.62, 1.2, TREE_S), ("Bush_2", 0.25, 0.9, 0.75),
        ("Flowers", 0.1, 0.55, 0.85), ("Rock_Moss_2", 0.88, 0.5, 0.9), ("Grass_Short", 0.42, 0.45, 1.0),
        ("Flowers", 0.85, 2.6, 0.8), ("Grass", 0.3, 2.9, 0.9)])
planter(26, -6, 30, -4, "+z", [("Bush_1", 0.22, 0.95, 0.75), ("Flowers", 0.5, 0.6, 0.9),
        ("Rock_3", 0.72, 0.75, 0.8), ("Grass_Short", 0.9, 0.5, 1.1), ("Plant_5", 0.48, 1.4, 0.6)])
# West route midpoint (-24, 0): 2x2 block at x -26..-22, z -10..-6 and the bar at x -24..-20, z 8..10.
planter(-26, -10, -22, -6, "+z", [("PineTree_4", 0.4, 1.3, TREE_S), ("Bush_2", 0.78, 0.9, 0.8),
        ("Flowers", 0.12, 0.55, 0.85), ("Rock_1", 0.95, 0.4, 1.1), ("Grass_Short", 0.6, 0.45, 1.0),
        ("Grass", 0.12, 2.8, 0.9)])
planter(-24, 8, -20, 10, "-z", [("Flowers", 0.2, 0.6, 0.85), ("Rock_Moss_2", 0.45, 0.6, 0.85),
        ("Bush_1", 0.75, 0.95, 0.7), ("Grass_Short", 0.92, 0.5, 1.0), ("Grass", 0.35, 1.4, 0.8)])
# South route midpoint (0, 24): 2x2 block at x -10..-6, z 22..26 (east face) and the pillar at x 4..6, z 26..30.
planter(-10, 22, -6, 26, "+x", [("CommonTree_3", 0.55, 1.25, TREE_S), ("Bush_2", 0.18, 0.9, 0.75),
        ("Flowers", 0.88, 0.55, 0.85), ("Rock_3", 0.35, 0.5, 0.75), ("Grass_Short", 0.75, 0.5, 1.0)])
planter(4, 26, 6, 30, "-x", [("Flowers", 0.15, 0.6, 0.8), ("Rock_Moss_2", 0.4, 0.55, 0.85),
        ("Bush_1", 0.65, 1.0, 0.7), ("Grass_Short", 0.88, 0.5, 1.0)])
# Near the platform P2 (-15, 21): west face of the same 2x2 block, and the ramp blocks at
# x -18..-16, z 18..20 and z 22..24 (their east faces look at the spot).
planter(-10, 22, -6, 26, "-x", [("Flowers", 0.2, 0.55, 0.8), ("Grass", 0.5, 0.5, 0.9), ("Rock_1", 0.82, 0.45, 1.0),
        ("Bush_1", 0.65, 1.0, 0.65)])
planter(-18, 18, -16, 20, "+x", [("Bush_1", 0.35, 0.95, 0.7), ("Flowers", 0.78, 0.55, 0.8), ("Grass_Short", 0.2, 1.5, 1.0)])
planter(-18, 22, -16, 24, "+x", [("PineTree_4", 0.5, 1.0, TREE_S), ("Rock_Moss_2", 0.15, 0.45, 0.8),
        ("Flowers", 0.85, 0.5, 0.75)])
# North route midpoint (0, -24): the L block at x 6..12, z -24..-22 (west face) and the pillars at x -12..-10, z -28..-24.
planter(6, -24, 12, -22, "-x", [("CommonTree_3", 0.5, 1.15, TREE_S), ("Flowers", 0.12, 0.5, 0.8),
        ("Bush_2", 0.72, 1.6, 0.65), ("Grass_Short", 0.86, 0.45, 1.0), ("Rock_Moss_2", 0.3, 0.4, 0.7)])
planter(-12, -28, -10, -24, "+x", [("Bush_1", 0.3, 0.95, 0.7), ("Flowers", 0.62, 0.55, 0.85),
        ("Rock_1", 0.88, 0.45, 1.0), ("Grass", 0.12, 0.5, 0.9), ("Grass_Short", 0.45, 0.4, 1.0),
        ("Rock_3", 0.78, 0.95, 0.7)])
# Near the platform P1 (15, -23): ramp blocks at x 16..18 (z -26..-24, z -22..-20; west
# faces) and the east faces of the L block (x 12, z -24..-22 and x 10..12, z -22..-20).
planter(16, -26, 18, -24, "-x", [("Bush_2", 0.35, 0.9, 0.7), ("Flowers", 0.8, 0.5, 0.8), ("Grass", 0.15, 1.5, 0.85)])
planter(16, -22, 18, -20, "-x", [("PineTree_4", 0.55, 1.0, TREE_S), ("Rock_Moss_2", 0.12, 0.45, 0.8),
        ("Flowers", 0.85, 0.45, 0.75)])
planter(10, -24, 12, -22, "+x", [("Grass_Short", 0.3, 0.5, 1.0), ("Flowers", 0.7, 0.5, 0.75)])
planter(10, -22, 12, -20, "+x", [("Bush_1", 0.5, 0.95, 0.7), ("Rock_1", 0.15, 0.4, 1.0)])

# Every other obstacle cell inside the map is a planter too (the obstacles read as one
# family): a shrub fills each cell that has no planter item near its centre yet.
layout = json.load(open(os.path.join(ROOT, "game", "data", "terreno", "layouts", "kiting_futurista.json"), encoding="utf-8"))
CELL = 2.0
FILL = ["Bush_2", "Bush_1"]
for c in layout["cells"]:
    if c["m"] != "obstaculo_baixo":
        continue
    cx, cz = (c["x"] + 0.5) * CELL, (c["z"] + 0.5) * CELL
    if abs(cx) > HALF or abs(cz) > HALF:
        continue                      # the low border walls (+X, +Z) stay plain
    if any((it["x"] - cx) ** 2 + (it["z"] - cz) ** 2 < 0.8 ** 2 for it in items if it["m"] in NAT):
        continue
    m = FILL[(c["x"] + c["z"]) % 2]
    planter(cx - 1.0, cz - 1.0, cx + 1.0, cz + 1.0, "-x", [(m, 0.5, 1.0, rng.uniform(0.85, 0.95))])

# --- futuristic props along the borders -------------------------------------------------
# Low light posts just outside the near walls (+X, +Z) and the far walls (-X, -Z).
for k in (-22.0, -6.0, 10.0, 26.0):
    put("luz_poste", 35.3, k, rng.uniform(0, 360), rng.uniform(1.2, 1.5))
    put("luz_poste", k + 2.0, 35.3, rng.uniform(0, 360), rng.uniform(1.2, 1.5))
for k in (-28.0, 20.0):
    put("luz_poste", -35.3, k, rng.uniform(0, 360), 1.4)
for (x, z) in [(-40.0, -30.0), (-30.0, -41.0), (43.0, -40.0)]:
    put("deco_antena", x, z, rng.uniform(0, 360), rng.uniform(1.0, 1.3))
for (x, z) in [(-44.0, 26.0), (24.0, -44.0), (41.5, 30.0)]:
    put("deco_cano", x, z, rng.uniform(0, 360), 1.0)

# --- nature clusters ----------------------------------------------------------------------
# Far sides (-X, -Z): woods right behind the tall walls, rocks and flower beds between.
for k in range(-44, 46, 11):
    cluster(-38.5 + rng.uniform(-1, 1), k + rng.uniform(-2, 2), 3.2, 4, THEMES["bosque"])
    cluster(k + rng.uniform(-2, 2), -38.5 + rng.uniform(-1, 1), 3.2, 4, THEMES["bosque"])
for k in range(-40, 44, 16):
    cluster(-45.0, k + rng.uniform(-3, 3), 3.0, 3, THEMES["bosque"])
    cluster(k + rng.uniform(-3, 3), -45.0, 3.0, 3, THEMES["bosque"])
for k in range(-30, 34, 15):
    cluster(-35.6, k + 4.0, 1.2, 3, THEMES["canteiro"], low_only=True)
    cluster(k + 4.0, -35.6, 1.2, 3, THEMES["pedras"], low_only=True)
# Near sides (+X, +Z): low beds by the walls, trees only farther out.
for k in range(-30, 34, 8):
    th = ["canteiro", "pedras", "moita"][(k // 8) % 3]
    cluster(36.0, k + 2.0, 1.5, 3, LOW_THEMES[th], low_only=True)
    cluster(k + 2.0, 36.0, 1.5, 3, LOW_THEMES[th], low_only=True)
for k in range(-34, 46, 13):
    cluster(43.5, k + rng.uniform(-2, 2), 3.5, 3, THEMES["bosque"])
    cluster(k + rng.uniform(-2, 2), 43.5, 3.5, 3, THEMES["bosque"])

# Ground cover: a band of grass tufts, flowers and pebbles hugging the walls on every side.
COVER = [("Grass_Short", 4), ("Grass", 3), ("Grass_2", 2), ("Flowers", 2), ("Plant_1", 1), ("Rock_1", 1)]
for side in range(4):
    for k in range(-33, 34, 3):
        t = k + rng.uniform(-0.8, 0.8)
        o = rng.uniform(34.9, 35.8)
        x, z = [(-o, t), (t, -o), (o, t), (t, o)][side]
        m = pick(COVER)
        sc = rng.uniform(0.9, 1.4)
        r = radius(m, sc)
        if allowed(x, z, r, False) and clear(x, z, r * 0.6):
            put(m, x, z, rng.uniform(0, 360), sc)

data = {"id": "kiting_futurista", "layout": "kiting_futurista", "shadows": SHADOWS, "items": items}
os.makedirs(os.path.dirname(out_path), exist_ok=True)
with open(out_path, "w", newline="\n") as f:
    f.write('{"id": "kiting_futurista", "layout": "kiting_futurista",\n')
    f.write(' "shadows": %s,\n "items": [\n' % json.dumps(SHADOWS))
    f.write(",\n".join("  " + json.dumps(it) for it in items))
    f.write("\n]}\n")
nat = sum(1 for it in items if it["m"] in NAT)
tris = sum(NAT[it["m"]]["tris"] for it in items if it["m"] in NAT)
print(len(items), "items,", nat, "nature,", len(items) - nat, "props,", tris, "nature tris")
