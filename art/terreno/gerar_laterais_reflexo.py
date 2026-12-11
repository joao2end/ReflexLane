"""Generator of the Reflexo road sides (D-101): one strip that repeats every PERIOD meters.

Writes game/data/terreno/decoracao/reflexo_laterais.json, read by ReflexoTerrain (node
TerrenoDinamico/Laterais): items {m, side (-1/1), s (0..period, along the road), d (m past
the outer edge of the rails, to the nearest point of the model), rot, scale}. Low things
(grass, flowers, rocks, bushes, light posts) next to the rails, trees farther out, so nothing
covers the road on the screen (tests/CONTRATO_cenario_detalhes.md). Edit this script, not the
JSON, then run from the repository root:

    python art/terreno/gerar_laterais_reflexo.py

Deterministic.
"""
import json, os, random, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
out_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    ROOT, "game", "data", "terreno", "decoracao", "reflexo_laterais.json")
PERIOD = 24.0

## (s, model, d, scale) for one side; the other side uses the same rhythm shifted by half a
## period with its own models, so the two sides never mirror each other.
LEFT = [
    (0.5, "luz_poste", 0.35, 1.4), (2.8, "Grass_Short", 0.25, 1.2), (5.2, "Bush_2", 0.8, 0.9),
    (7.6, "Rock_3", 0.3, 1.0), (9.3, "PineTree_4", 4.0, 1.05), (10.6, "Flowers", 0.4, 1.15),
    (12.5, "luz_poste", 0.35, 1.4), (14.6, "deco_antena", 1.6, 0.9), (16.8, "Grass", 0.3, 1.0),
    (18.6, "CommonTree_3", 5.5, 1.2), (19.6, "Rock_Moss_2", 0.5, 0.85), (21.9, "Bush_2", 1.2, 1.15),
]
RIGHT = [
    (0.6, "luz_poste", 0.35, 1.4), (2.4, "Flowers", 0.35, 0.95), (4.4, "PineTree_4", 4.5, 1.2),
    (5.6, "Rock_Moss_2", 0.4, 1.1), (8.2, "Bush_2", 0.9, 1.05), (10.4, "Grass", 0.3, 1.15),
    (12.6, "luz_poste", 0.35, 1.4), (14.2, "Grass_Short", 0.25, 0.9), (16.0, "CommonTree_3", 5.0, 1.0),
    (16.9, "Rock_3", 0.35, 1.2), (18.8, "deco_antena", 1.6, 1.0), (21.2, "Flowers", 0.4, 1.25),
]

rng = random.Random(10101)
items = []
for side, rows in ((-1, LEFT), (1, RIGHT)):
    for s, m, d, sc in rows:
        items.append({"m": m, "side": side, "s": s, "d": d, "rot": round(rng.uniform(0, 360), 1), "scale": sc})

os.makedirs(os.path.dirname(out_path), exist_ok=True)
with open(out_path, "w", newline="\n") as f:
    f.write('{"id": "reflexo_laterais", "period": %.1f, "items": [\n' % PERIOD)
    f.write(",\n".join("  " + json.dumps(it) for it in items))
    f.write("\n]}\n")
print(len(items), "items, period", PERIOD)
