"""Generator of the Kiting decoration (D-101): nature + futuristic props around the map.

Writes game/data/terreno/decoracao/kiting_futurista.json, the data DecorationBuilder draws
(layer Decoracao3D of the Kiting, outside Arena3D). Edit this script, not the JSON, then run
from the repository root (after the nature pipeline, it reads the model radii from
game/assets/natureza/manifest.json):

    python art/terreno/gerar_decoracao_kiting.py

Rules (tests/CONTRATO_cenario_detalhes.md): nothing on a walkable point (outside the playable
rect, or on top of the 2x2 obstacle blocks of the layout as flower beds); tall things (trees)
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
TREE_TRIS_CAP = 60000     # trees in total (budget of the layer: 150k triangles, D-002)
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


# --- flower beds on top of the 2x2 obstacle blocks (inside the map, not walkable) ------
# Block cells (i0..i1, j0..j1) of gerar_kiting_futurista.py; items stay >= 1.4 m inside.
for (x0, z0) in [(22, 6), (-26, -10), (-10, 22)]:
    cx, cz = x0 + 2.0, z0 + 2.0
    bed = [("Flowers", -0.55, -0.45, 0.9), ("Grass_Short", 0.55, 0.5, 1.0), ("Plant_5", 0.4, -0.5, 0.75),
           ("Flowers", -0.45, 0.55, 0.8)]
    for m, dx, dz, s in bed:
        put(m, cx + dx, cz + dz, rng.uniform(0, 360), s, OB_TOP)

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
