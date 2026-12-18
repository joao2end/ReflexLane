"""Kenney Nature Kit pipeline (D-119 + complemento de 2026-12-18, estilo A da D-125).

Reads the chosen .glb of art/vendor/kenney3d/nature-kit (CC0, already in the repository: nothing
is downloaded) and, for each model: joins the meshes, scales it to meters (the kit is 1 unit =
1 tile), centers it on its footprint with the base at y = 0, merges the kit materials into a few
roles (one surface per role: fewer draws) and paints each role with the colors of the estilo A
"Clareira low-poly" (natural greens, light gray stone, yellowish brown wood far from the enemy
red; matte, no emission, no vertex colors). Exports game/assets/natureza_kenney/<name>.glb plus
game/assets/natureza_kenney/manifest.json (same format as the Quaternius manifest: look, source,
kind, triangles, materials, height, radius, scale and the color audit of every material).
Edit the MODELS / ROLE tables here, never the .glb.

Run (headless, never a window):
    .\\scripts\\natureza.ps1 -Pack kenney
or
    blender -b --factory-startup --python-exit-code 1 -P art/blender/natureza_kenney.py -- [--only name]
"""
import argparse
import colorsys
import json
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCE_DIR = "art/vendor/kenney3d/nature-kit"
OUT_DIR = os.path.join(ROOT, "game", "assets", "natureza_kenney")
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
LICENSE = "CC0 (Kenney, Nature Kit)"
LOOK = "clareira"
MAX_TRIS = 2000
MAX_MATERIALS = 3

## Estilo A colors per role (sRGB). Families follow tests/_support/obstaculos.gd: "stone"/"rock"
## = pedra (light gray), "moss"/"leaf" = folhagem (natural green), "wood"/"bark" = madeira
## (brown toward yellow, hue >= 0.115), "petal" = outro (warm yellow).
ROLE_COLORS = {
    "stone": "#a6a49b",
    "rock": "#9b9990",
    "ruinstone": "#b3ad9f",
    "stonedark": "#8c8980",
    "moss": "#6f9446",
    "leaf": "#5f8f3e",
    "leafdark": "#4f7d3a",
    "bark": "#7d6c42",
    "wood": "#9a8650",
    "woodinner": "#b0a06a",
    "petal": "#d0b848",
}
## Kenney material -> role, per kind ("*" = default of the kind). Roles of one model that share a
## name become one surface. _defaultMat joins the first role of the model.
KIND_ROLES = {
    "rocha": {"*": "rock", "grass": "moss"},
    "pedra": {"*": "stone"},
    "ruina": {"*": "ruinstone"},
    "penhasco": {"*": "rock"},
    "vau": {"*": "stone"},
    "ponte": {"*": "stone", "stoneDark": "stonedark", "wood": "wood", "woodBark": "bark", "woodBarkDark": "bark"},
    "arbusto": {"*": "leaf"},
    "toco": {"*": "bark", "woodInner": "woodinner", "grass": "moss"},
    "arvore": {"*": "leaf", "woodBark": "bark", "woodBarkDark": "bark", "leafsDark": "leafdark"},
    "planta": {"*": "leaf"},
    "flor": {"*": "leaf", "colorYellow": "petal"},
}
## Kinds whose faces stay double sided (thin plant cards and the leaf cards of the bushes); the
## closed volumes (rocks, statues, cliffs, bridges, trunks) cull back faces.
OPEN_KINDS = ("planta", "flor", "arbusto")

## name, kind, scale (kit units -> m; a 3-tuple is X (length), Y (width), Z (height) of Blender)
## and, optionally, the most triangles (decimated above it: blockers drawn by the hundreds).
## Bridges: X runs along the crossing; they are baked as wide as the crossing (crossing_width).
BRIDGE = (2.0, 6.0, 2.0)
MODELS = [
    # Rock outcrops (rocha).
    ("rock_largeA", "rocha", 2.4),
    ("rock_tallA", "rocha", 2.0, 84),
    ("stone_largeA", "pedra", 2.4),
    ("stone_largeB", "pedra", 2.4),
    ("stone_largeC", "pedra", 2.4),
    ("stone_tallA", "pedra", 2.0, 84),
    ("stone_tallB", "pedra", 2.2, 90),
    ("stone_tallC", "pedra", 2.4),
    # Ruins (statues).
    ("statue_column", "ruina", 2.2),
    ("statue_columnDamaged", "ruina", 2.2),
    ("statue_obelisk", "ruina", 2.2),
    # Border cliffs.
    ("cliff_large_stone", "penhasco", 2.4),
    ("cliff_stone", "penhasco", 2.4),
    ("cliff_half_stone", "penhasco", 2.4),
    ("cliff_top_stone", "penhasco", 2.4),
    # Bridges (end pieces "side", middle pieces "center", one-piece "bridge_<x>").
    ("bridge_side_stone", "ponte", BRIDGE),
    ("bridge_center_stone", "ponte", BRIDGE),
    ("bridge_side_wood", "ponte", BRIDGE),
    ("bridge_center_wood", "ponte", BRIDGE),
    # Fords (stepping stones).
    ("path_stone", "vau", 1.6),
    ("path_stoneCircle", "vau", 1.6),
    ("stone_smallFlatA", "vau", 2.6),
    ("stone_smallFlatB", "vau", 2.6),
    ("stone_smallFlatC", "vau", 2.6),
    # Groves, beds and the wet margins.
    ("plant_bushLarge", "arbusto", 3.0),
    ("plant_bush", "arbusto", 3.0),
    ("stump_oldTall", "toco", 2.2),
    ("grass_leafsLarge", "planta", 2.6, 56),
    ("plant_flatTall", "planta", 2.6),
]

## Style A limits (same as tests/_support/obstaculos.gd), checked here before exporting.
FAMILY = {"stone": "pedra", "rock": "pedra", "ruinstone": "pedra", "stonedark": "pedra", "moss": "folhagem", "leaf": "folhagem",
          "leafdark": "folhagem", "bark": "madeira", "wood": "madeira", "woodinner": "madeira", "petal": "outro"}


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--only", default="")
    return p.parse_args(argv)


def lin_to_srgb(c):
    return c * 12.92 if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_srgb(r, g, b):
    return "#%02x%02x%02x" % tuple(int(round(max(0.0, min(1.0, c)) * 255.0)) for c in (r, g, b))


def rgb_of(hexs):
    return tuple(int(hexs[i:i + 2], 16) / 255.0 for i in (1, 3, 5))


def style_errors(role, hexs):
    r, g, b = rgb_of(hexs)
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    errs = []
    if s >= 0.35 and (0.45 <= h <= 0.56 or 0.68 <= h <= 0.86):
        errs.append("ciano/violeta")
    if lum > 0.8 or s > 0.85:
        errs.append("clara/saturada")
    if s >= 0.15 and min(h, 1.0 - h) < 0.11:
        errs.append("perto do vermelho")
    fam = FAMILY[role]
    if fam == "folhagem" and not (0.17 <= h <= 0.42 and 0.2 <= s <= 0.75 and 0.3 <= v <= 0.8):
        errs.append("folhagem")
    if fam == "pedra" and not (s <= 0.2 and 0.45 <= v <= 0.85):
        errs.append("pedra")
    if fam == "madeira" and not (0.115 <= h <= 0.17 and 0.15 <= s <= 0.6 and 0.3 <= v <= 0.75):
        errs.append("madeira")
    return errs


def principled(mat):
    if mat is None or mat.node_tree is None:
        return None
    return next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)


def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def role_material(name, role, cull):
    m = bpy.data.materials.new(f"{name}_{role}")
    m.use_nodes = True
    b = principled(m)
    r, g, bb = rgb_of(ROLE_COLORS[role])
    b.inputs["Base Color"].default_value = (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(bb), 1.0)
    b.inputs["Roughness"].default_value = 0.85
    b.inputs["Metallic"].default_value = 0.0
    for key in ("Emission Strength",):
        if key in b.inputs:
            b.inputs[key].default_value = 0.0
    m.use_backface_culling = cull
    return m


def build_one(name, kind, scale, max_tris=0):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    src_rel = f"{SOURCE_DIR}/{name}.glb"
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, src_rel))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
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
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    sx, sy, sz = scale if isinstance(scale, tuple) else (scale, scale, scale)
    obj.data.transform(Matrix.Diagonal((sx, sy, sz, 1.0)))
    # Footprint centered on the origin (XY of Blender = XZ of the game), base at z = 0.
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    obj.data.transform(Matrix.Translation((-(min(xs) + max(xs)) * 0.5, -(min(ys) + max(ys)) * 0.5, -min(zs))))
    for attr in list(obj.data.color_attributes):
        obj.data.color_attributes.remove(attr)
    # Materials -> roles (one material per role).
    roles_of = KIND_ROLES[kind]
    slot_role = []
    colors = []
    for slot in obj.material_slots:
        src = slot.material.name.split(".")[0] if slot.material else "_defaultMat"
        role = roles_of.get(src, roles_of["*"]) if not src.startswith("_") else None
        slot_role.append((role, src, slot.material))
    first = next((r for r, _, _ in slot_role if r is not None), roles_of["*"])
    order = []
    for i, (role, src, mat) in enumerate(slot_role):
        role = role or first
        slot_role[i] = (role, src, mat)
        if role not in order:
            order.append(role)
    new_index = [order.index(r) for r, _, _ in slot_role]
    for p in obj.data.polygons:
        p.material_index = new_index[p.material_index] if p.material_index < len(new_index) else 0
    obj.data.materials.clear()
    cull = kind not in OPEN_KINDS
    for role in order:
        m = role_material(name, role, cull)
        obj.data.materials.append(m)
        original = "#000000"
        for r, src, mat in slot_role:
            b = principled(mat)
            if r == role and b is not None and not src.startswith("_"):
                c = b.inputs["Base Color"].default_value
                original = hex_srgb(*(lin_to_srgb(max(0.0, min(1.0, x))) for x in c[:3]))
                break
        colors.append({"material": m.name, "original": original, "final": ROLE_COLORS[role]})
    tris = tri_count(obj)
    # Models drawn by the hundreds as blockers: fewer triangles (D-002, Arena3D triangle budget).
    if max_tris and tris > max_tris:
        mod = obj.modifiers.new("decimate", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max_tris / tris
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        tris = tri_count(obj)
    height = max(zs) - min(zs)
    height = max(v.co.z for v in obj.data.vertices)
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    radius = max(Vector((x, y)).length for x in (min(xs), max(xs)) for y in (min(ys), max(ys)))
    errors = []
    if tris > MAX_TRIS:
        errors.append(f"{name}: {tris} tris > {MAX_TRIS}")
    if len(order) > MAX_MATERIALS:
        errors.append(f"{name}: {len(order)} materiais > {MAX_MATERIALS}")
    for role in order:
        for e in style_errors(role, ROLE_COLORS[role]):
            errors.append(f"{name}/{role}: cor fora do estilo A ({e})")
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
        "tris": tris, "materials": len(order), "height": round(height, 3), "radius": round(radius, 3),
        "scale": list(scale) if isinstance(scale, tuple) else scale, "colors": colors,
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
        print("KENNEY", json.dumps(entry))
    manifest = {
        "script": "art/blender/natureza_kenney.py",
        "look": LOOK,
        "source_dir": SOURCE_DIR,
        "license": LICENSE,
        "blender": bpy.app.version_string,
        "models": models,
    }
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        write_manifest(f, manifest)
    for e in errors:
        print("KENNEY ERRO:", e)
    if errors:
        sys.exit(1)
    print(f"KENNEY OK: {len(models)} modelos -> {os.path.relpath(MANIFEST, ROOT)}")


main()
