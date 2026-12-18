"""Nature pipeline (D-084, D-101): Ultimate Nature (Quaternius, CC0) FBX -> optimized .glb.

Reads the chosen FBX from art/vendor/quaternius/nature/fbx, and for each model: joins the
meshes, normalizes the scale (meters, base at y = 0), decimates when over the budget of its
kind, retints the materials to the estilo A "Clareira low-poly" (D-125, D-119 complemento de
2026-12-18: natural greens, light gray stone, brown wood toward yellow, no cyan/violet, nothing
near the enemy/damage red, no very light color; matte, no emission). Exports
game/assets/natureza/<name>.glb plus game/assets/natureza/manifest.json (look, source, kind,
triangles, materials, height, budget, and the color audit of every material: original FBX
color and final .glb color, sRGB). Edit the MODELS table here, never the .glb.

Run (headless, never a window):
    .\\scripts\\natureza.ps1
or
    blender -b --factory-startup --python-exit-code 1 -P art/blender/natureza.py -- [--only Name]
"""
import argparse
import colorsys
import json
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCE_DIR = "art/vendor/quaternius/nature/fbx"
OUT_DIR = os.path.join(ROOT, "game", "assets", "natureza")
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
LICENSE = "CC0 (Quaternius, Ultimate Nature)"

## Triangle budget per kind (docs/arte.md, row "Natureza (Ultimate Nature, D-101)").
BUDGET = {"arvore": 2000, "arbusto": 800, "pedra": 200, "grama": 300, "flor": 500, "planta": 800}
MAX_MATERIALS = 4
CLOSED_KINDS = ("arvore", "pedra", "arbusto")
## Decimate target: this fraction of the budget (room for the triangulation of the export).
DECIMATE_TARGET = 0.92

## name, kind, scale (FBX units -> m). Trees a bit bigger than the kit (cartoon, readable
## from the isometric camera), the rest as in the kit.
MODELS = [
    ("CommonTree_1", "arvore", 1.35),   # 2888 tris in the kit: decimated
    ("CommonTree_3", "arvore", 1.3),
    ("CommonTree_4", "arvore", 1.35),
    ("PineTree_2", "arvore", 1.3),
    ("PineTree_4", "arvore", 1.35),
    ("BirchTree_2", "arvore", 1.2),
    ("Bush_1", "arbusto", 1.0, 150),    # D-119: blockers of the groves, drawn by the hundreds
    ("Bush_2", "arbusto", 1.0, 120),
    ("BushBerries_1", "arbusto", 1.0),  # 892 tris: decimated
    ("Rock_1", "pedra", 1.0),
    ("Rock_3", "pedra", 1.1),
    ("Rock_5", "pedra", 1.1),
    ("Rock_Moss_2", "pedra", 1.1),
    ("Grass", "grama", 1.0),
    ("Grass_2", "grama", 1.0),
    ("Grass_Short", "grama", 1.2),
    ("Flowers", "flor", 1.0),
    ("Plant_5", "flor", 0.8),           # 620 tris: decimated
    ("Plant_1", "planta", 1.0),
    ("Plant_3", "planta", 1.0),
    ("TreeStump_Moss", "planta", 1.0),
    ("WoodLog", "planta", 0.9),
]

## Retint (sRGB, the values Godot shows as albedo_color) to the estilo A "Clareira low-poly"
## (D-125; the D-104 moonlight recolor "luar" left with it): by the family of the material name
## (same families as tests/_support/obstaculos.gd). Foliage = natural green, a bit brighter than the
## kit; stone = light warm gray; wood/earth = brown pulled toward yellow (hue >= WOOD_HUE_MIN, far
## from the enemy/damage red); the rest (petals, berries, birch bark) keeps its value, never cyan
## or violet, never near the red, never too light.
LOOK = "clareira"
FOLIAGE_V_GAIN = 1.2
FOLIAGE_V = (0.34, 0.7)
FOLIAGE_SAT = (0.3, 0.6)
STONE = (0.12, 0.06, 0.64)       # hue, saturation, value
WOOD_HUE = 0.13
WOOD_HUE_MIN = 0.12
WOOD_SAT = (0.25, 0.45)
WOOD_V = (0.36, 0.66)
PETAL_HUE = 0.13                 # berries, pink and cyan petals -> warm yellow / cream
PETAL_SAT = (0.3, 0.5)
RED_GAP = 0.12                   # saturated colors keep this hue gap from red
VIVID_SAT = 0.3                  # cyan/violet at or above this saturation turn into petals
MAX_LUMA = 0.74


def family(mat_name):
    low = mat_name.lower()
    for k in ("fall", "autumn", "snow", "dead"):
        if k in low:
            return "outro"
    for k in ("leaf", "green", "grass", "plant", "bush", "moss"):
        if k in low:
            return "folhagem"
    for k in ("stone", "rock", "cliff"):
        if k in low:
            return "pedra"
    for k in ("wood", "bark", "dirt", "stump", "log", "trunk"):
        if k in low:
            return "madeira"
    return "outro"


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--only", default="")
    return p.parse_args(argv)


def lin_to_srgb(c):
    return c * 12.92 if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def luma(r, g, b):
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def hex_srgb(r, g, b):
    return "#%02x%02x%02x" % tuple(int(round(max(0.0, min(1.0, c)) * 255.0)) for c in (r, g, b))


def clamp(x, lo_hi):
    return max(lo_hi[0], min(lo_hi[1], x))


def retint(rgb_linear, mat_name):
    """Linear FBX color -> (linear final color, original sRGB hex, final sRGB hex)."""
    r, g, b = (lin_to_srgb(max(0.0, min(1.0, c))) for c in rgb_linear)
    original = hex_srgb(r, g, b)
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    fam = family(mat_name)
    if fam == "folhagem":
        h = clamp(h, (0.2, 0.36))
        s = clamp(s * 1.15, FOLIAGE_SAT)
        v = clamp(v * FOLIAGE_V_GAIN, FOLIAGE_V)
    elif fam == "pedra":
        h, s, v = STONE
    elif fam == "madeira" or "mushroom" in mat_name.lower():
        h = WOOD_HUE if min(h, 1.0 - h) < WOOD_HUE_MIN or h > 0.17 else max(h, WOOD_HUE_MIN)
        s = clamp(s, WOOD_SAT)
        v = clamp(v, WOOD_V)
    else:
        vivid = s >= VIVID_SAT and (0.45 <= h <= 0.56 or 0.68 <= h <= 0.86)
        if vivid or (s >= 0.15 and min(h, 1.0 - h) < RED_GAP) or h > 0.86:
            h = PETAL_HUE
            s = clamp(s, PETAL_SAT)
            v = max(v, 0.7)
    r, g, b = colorsys.hsv_to_rgb(h, s, v)
    lum = luma(r, g, b)
    if lum > MAX_LUMA:
        k = MAX_LUMA / lum
        r, g, b = r * k, g * k, b * k
    # The final color is quantized to what the manifest records (sRGB 8 bits).
    final = hex_srgb(r, g, b)
    r, g, b = (int(final[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
    return [srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b)], original, final


def principled(mat):
    if mat is None or mat.node_tree is None:
        return None
    return next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)


def mesh_objects():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def build_one(name, kind, scale, max_tris=0):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    src_rel = f"{SOURCE_DIR}/{name}.fbx"
    bpy.ops.import_scene.fbx(filepath=os.path.join(ROOT, src_rel))
    meshes = mesh_objects()
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.parent = None
    obj.scale = obj.scale * scale
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # Base at z = 0 (Blender up), origin on the trunk/center of the kit.
    zmin = min((obj.matrix_world @ Vector(v)).z for v in obj.bound_box)
    obj.data.transform(__import__("mathutils").Matrix.Translation((0.0, 0.0, -zmin)))
    # No vertex colors (the game reads albedo: legibility rule of the decoration tests).
    for attr in list(obj.data.color_attributes):
        obj.data.color_attributes.remove(attr)
    budget = min(BUDGET[kind], max_tris) if max_tris else BUDGET[kind]
    tris = tri_count(obj)
    if tris > budget:
        mod = obj.modifiers.new("decimate", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = budget * DECIMATE_TARGET / tris
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        tris = tri_count(obj)
    # Materials: retint each one (one copy per model, named after it).
    used = []
    colors = []
    for slot in obj.material_slots:
        m = slot.material
        if m is None:
            continue
        m = m.copy()
        m.name = f"{name}_{slot.material.name.split('.')[0]}"
        b = principled(m)
        if b is not None:
            col = b.inputs["Base Color"].default_value
            lin, original, final = retint(col[:3], slot.material.name.split('.')[0])
            col[0], col[1], col[2] = lin
            col[3] = 1.0
            if m.name not in [c["material"] for c in colors]:
                colors.append({"material": m.name, "original": original, "final": final})
            b.inputs["Roughness"].default_value = 0.85
            b.inputs["Metallic"].default_value = 0.0
            # The FBX comes with alpha 0 (exported as alpha blend): opaque, no sorting cost.
            b.inputs["Alpha"].default_value = 1.0
            for link in list(b.inputs["Alpha"].links):
                m.node_tree.links.remove(link)
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = "DITHERED"
        if hasattr(m, "blend_method"):
            m.blend_method = "OPAQUE"
        # Closed volumes (trunks, crowns, rocks) cull back faces; thin cards (grass,
        # flowers, leaves of plants) stay double sided.
        m.use_backface_culling = kind in CLOSED_KINDS
        slot.material = m
        used.append(m.name)
    height = max(v.co.z for v in obj.data.vertices) - min(v.co.z for v in obj.data.vertices)
    # Ground radius: farthest corner (XY of Blender = XZ of the game) of the box from the
    # origin; the decoration generators keep this clear of the walkable ground.
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    radius = max(Vector((x, y)).length for x in (min(xs), max(xs)) for y in (min(ys), max(ys)))
    errors = []
    if tris > budget:
        errors.append(f"{name}: {tris} tris > {budget}")
    if len(set(used)) > MAX_MATERIALS:
        errors.append(f"{name}: {len(set(used))} materiais > {MAX_MATERIALS}")
    if not (0.05 <= height <= 7.0):
        errors.append(f"{name}: altura {height:.2f}")
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, f"{name}.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_animations=False,
        export_vertex_color="NONE",
        use_selection=False,
    )
    entry = {
        "name": name, "file": f"{name}.glb", "kind": kind, "source": src_rel,
        "tris": tris, "materials": len(set(used)), "height": round(height, 3), "radius": round(radius, 3),
        "scale": scale, "budget": {"tris": budget}, "colors": colors,
    }
    return entry, errors


def write_manifest(f, manifest):
    """Compact manifest (one model per line): the tests parse it once per model id they check."""
    head = {k: v for k, v in manifest.items() if k != "models"}
    f.write(json.dumps(head, ensure_ascii=False)[:-1] + ', "models": [\n')
    f.write(",\n".join(json.dumps(m, ensure_ascii=False, separators=(",", ":")) for m in manifest["models"]))
    f.write("\n]}\n")


def main():
    args = parse()
    old = {}
    if os.path.exists(MANIFEST):
        with open(MANIFEST, encoding="utf-8") as f:
            old = {m["name"]: m for m in json.load(f).get("models", [])}
    models = []
    errors = []
    for spec in MODELS:
        name, kind, scale = spec[:3]
        if args.only and name != args.only:
            if name in old:
                models.append(old[name])
            continue
        entry, errs = build_one(name, kind, scale, spec[3] if len(spec) > 3 else 0)
        models.append(entry)
        errors += errs
        print("NATUREZA", json.dumps(entry))
    manifest = {
        "script": "art/blender/natureza.py",
        "look": LOOK,
        "source_dir": SOURCE_DIR,
        "license": LICENSE,
        "blender": bpy.app.version_string,
        "models": models,
    }
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        write_manifest(f, manifest)
    for e in errors:
        print("NATUREZA ERRO:", e)
    if errors:
        sys.exit(1)
    print(f"NATUREZA OK: {len(models)} modelos -> {os.path.relpath(MANIFEST, ROOT)}")


main()
