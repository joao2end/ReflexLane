"""Nature pipeline (D-084, D-101): Ultimate Nature (Quaternius, CC0) FBX -> optimized .glb.

Reads the chosen FBX from art/vendor/quaternius/nature/fbx, and for each model: joins the
meshes, normalizes the scale (meters, base at y = 0), decimates when over the budget of its
kind, retints the materials for the reading of the game (D-019: slightly desaturated, cool
friendly, nothing near the enemy/damage red, no very light color) and, D-104 (estilo B,
ruinas bioluminescentes), recolors them to moonlight: foliage (green) x MOON_FOLIAGE_V of its
value with the hue pulled toward petrol blue, the rest darker. Exports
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
    ("Bush_1", "arbusto", 1.0),
    ("Bush_2", "arbusto", 1.0),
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

## Retint (sRGB, the values Godot shows as albedo_color). Enemy/damage red sits at hue ~0;
## the test keeps saturated colors >= 0.1 of hue away: everything within RED_BAND of red moves.
RED_BAND = 0.135
WOOD_HUE = 0.135         # brown -> olive tan (dark reds/browns: bark, stumps, mushrooms)
WOOD_MAX_SAT = 0.32
PETAL_HUE = 0.76         # bright reds/pinks (berries, petals) -> violet
YELLOW_HUE = 0.14        # bright orange-yellows (petals, wheat) -> golden yellow
SAT_SCALE = 0.85         # slightly desaturated (calm background, D-019)
GREEN_HUE_SHIFT = 0.025  # greens lean a little to teal (cool lighting friendly)
MAX_LUMA = 0.62          # nothing near the light floor marks / effects
## D-104 moonlight recolor (manifest "look": "luar"). Foliage = original hue in
## [FOLIAGE_HUE_LO, FOLIAGE_HUE_HI] with saturation >= FOLIAGE_MIN_SAT.
LOOK = "luar"
FOLIAGE_HUE_LO = 0.17
FOLIAGE_HUE_HI = 0.45
FOLIAGE_MIN_SAT = 0.2
MOON_FOLIAGE_V = 0.58    # foliage value x this (D-104: green x 0.45..0.7)
MOON_TEAL_SHIFT = 0.1    # foliage hue pulled toward petrol blue...
MOON_MAX_HUE = 0.55      # ...never past this hue
MOON_V = 0.72            # everything else (bark, rocks, petals): darker under the moon
MOON_SAT = 0.9           # and a bit less saturated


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


def retint(rgb_linear):
    """Linear FBX color -> (linear final color, original sRGB hex, final sRGB hex)."""
    r, g, b = (lin_to_srgb(max(0.0, min(1.0, c))) for c in rgb_linear)
    original = hex_srgb(r, g, b)
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    oh, os_, ov = h, s, v
    foliage = os_ >= FOLIAGE_MIN_SAT and FOLIAGE_HUE_LO <= oh <= FOLIAGE_HUE_HI
    red_gap = min(h, 1.0 - h)
    if s >= 0.15 and red_gap < RED_BAND:
        if v < 0.6:
            h, s = WOOD_HUE, min(s, WOOD_MAX_SAT)
        elif 0.06 <= h < 0.5:
            h = YELLOW_HUE
        else:
            h = PETAL_HUE
    elif 0.18 <= h <= 0.42:
        h += GREEN_HUE_SHIFT
    s *= SAT_SCALE * MOON_SAT
    # D-104 moonlight: foliage darker and toward petrol blue, the rest just darker.
    if foliage:
        h = min(oh + MOON_TEAL_SHIFT, MOON_MAX_HUE)
        v = ov * MOON_FOLIAGE_V
    else:
        v *= MOON_V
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


def build_one(name, kind, scale):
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
    budget = BUDGET[kind]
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
            lin, original, final = retint(col[:3])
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


def main():
    args = parse()
    old = {}
    if os.path.exists(MANIFEST):
        with open(MANIFEST, encoding="utf-8") as f:
            old = {m["name"]: m for m in json.load(f).get("models", [])}
    models = []
    errors = []
    for name, kind, scale in MODELS:
        if args.only and name != args.only:
            if name in old:
                models.append(old[name])
            continue
        entry, errs = build_one(name, kind, scale)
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
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")
    for e in errors:
        print("NATUREZA ERRO:", e)
    if errors:
        sys.exit(1)
    print(f"NATUREZA OK: {len(models)} modelos -> {os.path.relpath(MANIFEST, ROOT)}")


main()
