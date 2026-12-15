"""Weapon and item pipeline (D-120): CC0 packs -> optimized .glb for the hand and the map.

Sources (the packs stay out of git, see art/vendor/quaternius/LEIA-ME.md):
  - Quaternius "Medieval Weapons Pack" FBX (bows, spear, round shield): --weapons-dir
  - Quaternius "Fantasy Props MegaKit" (Standard) glTF (potions, scroll): --megakit-dir
  - Kenney "Tower Defense Kit" glb (cannon, crystal): --kenney-dir
For each model: joins the meshes, merges the materials down to <= MAX_MATERIALS flat colors
(no textures or vertex colors, except the Kenney cannon, which keeps its small colormap),
keeps the ORIGINAL pack colors, all matte (metallic 0; no style recolor baked in, so a later
global style pass, A or B, can tint them; only the identity colors of the mapping are set:
blue/red potion, violet ribbon, water/frost/violet crystals), scales the longest side to SIZE meters with the long axis up (Blender Z = Godot Y)
and the origin at the bounding box center (the grip for the hand / the float point on the
map), and exports game/assets/<armas|itens>/<name>.glb plus a manifest.json (source, tris,
materials, size, colors). Edit the MODELS table here, never the .glb.

Run (headless, never a window):
    .\\scripts\\itens.ps1
or
    blender -b --factory-startup --python-exit-code 1 -P art/blender/itens.py -- \\
        [--weapons-dir D] [--megakit-dir D] [--kenney-dir D] [--only name]
"""
import argparse
import json
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
DEF_WEAPONS = "art/vendor/quaternius/medieval_weapons/pacote/FBX"
DEF_MEGAKIT = "art/vendor/quaternius/fantasy_props_megakit/pacote/Exports/glTF"
DEF_KENNEY = "art/vendor/kenney3d/tower-defense-kit"
OUT = {"armas": os.path.join(ROOT, "game", "assets", "armas"), "itens": os.path.join(ROOT, "game", "assets", "itens")}
PACKS = {
    "weapons": "Medieval Weapons (Quaternius, CC0)",
    "megakit": "Fantasy Props MegaKit (Quaternius, CC0)",
    "kenney": "Kenney Tower Defense Kit (CC0)",
}
MAX_TRIS = 2500
MAX_MATERIALS = 3

WOOD_D = "DarkWood"
WOOD_L = "LightWood"
STEEL_L = "LightSteel"
STEEL = "Steel"
## Medieval Weapons materials -> output material (name, sRGB color or None = original).
STEEL_TO_ONE = {STEEL_L: ("Steel", None), STEEL: ("Steel", None)}
FROST = (0.62, 0.84, 0.95)       # lanca_geada: steel head as frost ice
WATER = (0.25, 0.72, 0.95)       # cajado (jato_agua): water crystal on top
ORB = (0.62, 0.5, 0.98)          # orbe_ricochete: violet gem

## Identity colors of the items (sRGB); None in a cluster = the original vertex color.
POTION_BLUE = (0.16, 0.5, 0.95)
POTION_BLUE_LIGHT = (0.42, 0.72, 1.0)
POTION_RED = (0.86, 0.12, 0.1)
RIBBON = (0.55, 0.36, 0.92)

## name, out dir, pack, source file, size (m, longest side), options.
MODELS = [
    ("cajado_mare", "armas", "weapons", "Spear.fbx", 1.7, {
        "drop": [STEEL_L, STEEL], "crystal": ("kenney", "detail-crystal.glb", 0.32, WATER)}),
    ("bow_wooden", "armas", "weapons", "Bow_Wooden.fbx", 1.3, {}),
    ("bow_golden", "armas", "weapons", "Bow_Golden.fbx", 1.05, {}),
    ("cannon", "armas", "kenney", "weapon-cannon.glb", 0.6, {"keep_texture": True, "keep_axes": True}),
    ("shield_round", "armas", "weapons", "Shield_Round.fbx", 0.7, {"merge": STEEL_TO_ONE}),
    ("orb_crystal", "armas", "kenney", "detail-crystal.glb", 0.36, {"flat": ("Gem", ORB)}),
    ("spear_frost", "armas", "weapons", "Spear.fbx", 2.0, {"merge": {STEEL_L: ("Frost", FROST), STEEL: ("Frost", FROST)}}),
    ("potion_velocidade", "itens", "megakit", "Potion_1.gltf", 0.62, {"clusters": [
        ((0.19, 0.36, 0.08), "Liquid", POTION_BLUE),
        ((0.33, 0.47, 0.2), "LiquidLight", POTION_BLUE_LIGHT),
        ((0.25, 0.18, 0.08), "Cork", None)]}),
    ("potion_furia", "itens", "megakit", "Potion_2.gltf", 0.8, {"clusters": [
        ((0.39, 0.05, 0.0), "Liquid", POTION_RED),
        ((0.36, 0.27, 0.09), "Cork", None)]}),
    ("scroll_recarga", "itens", "megakit", "Scroll_1.gltf", 0.8, {"clusters": [
        ((0.76, 0.71, 0.65), "Paper", None),
        ((0.28, 0.46, 0.0), "Ribbon", RIBBON)], "keep_axes": True}),
]


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--weapons-dir", default=os.path.join(ROOT, DEF_WEAPONS))
    p.add_argument("--megakit-dir", default=os.path.join(ROOT, DEF_MEGAKIT))
    p.add_argument("--kenney-dir", default=os.path.join(ROOT, DEF_KENNEY))
    p.add_argument("--only", default="")
    return p.parse_args(argv)


def lin_to_srgb(c):
    return c * 12.92 if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_srgb(rgb):
    return "#%02x%02x%02x" % tuple(int(round(max(0.0, min(1.0, c)) * 255.0)) for c in rgb)


def principled(mat):
    if mat is None or mat.node_tree is None:
        return None
    return next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)


def flat_material(name, srgb, metallic=0.0, roughness=0.75):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = principled(m)
    b.inputs["Base Color"].default_value = (srgb_to_lin(srgb[0]), srgb_to_lin(srgb[1]), srgb_to_lin(srgb[2]), 1.0)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    m.use_backface_culling = True
    return m


def import_any(path):
    before = set(bpy.data.objects)
    if path.lower().endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    # Bake parents (glTF nodes, FBX armature-less empties) into the meshes, drop the rest.
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def bounds(obj):
    vs = [v.co for v in obj.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    return lo, hi


def remap_materials(obj, target_of):
    """target_of(slot_material, polygon) -> Material. Rebuilds the slots with the targets."""
    me = obj.data
    olds = [s.material for s in obj.material_slots]
    targets = []
    idx = []
    for p in me.polygons:
        src = olds[p.material_index] if p.material_index < len(olds) else None
        t = target_of(src, p)
        if t not in targets:
            targets.append(t)
        idx.append(targets.index(t))
    me.materials.clear()
    for t in targets:
        me.materials.append(t)
    for p, i in zip(me.polygons, idx):
        p.material_index = i


def drop_faces(obj, names):
    me = obj.data
    bad = {i for i, s in enumerate(obj.material_slots) if s.material and s.material.name.split(".")[0] in names}
    bm = bmesh.new()
    bm.from_mesh(me)
    faces = [f for f in bm.faces if f.material_index in bad]
    bmesh.ops.delete(bm, geom=faces, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(me)
    bm.free()


def weapons_materials(obj, name, merge):
    cache = {}

    def target(src, _p):
        base = src.name.split(".")[0] if src else "Default"
        out_name, color = merge.get(base, (base, None))
        if out_name not in cache:
            if color is None:
                b = principled(src)
                col = b.inputs["Base Color"].default_value if b else (0.5, 0.5, 0.5, 1.0)
                color = tuple(lin_to_srgb(max(0.0, min(1.0, c))) for c in col[:3])
            cache[out_name] = flat_material(f"{name}_{out_name}", color)
        return cache[out_name]

    remap_materials(obj, target)


def cluster_materials(obj, name, clusters):
    me = obj.data
    ca = me.color_attributes[0] if me.color_attributes else None
    mats = [flat_material(f"{name}_{cname}", col if col is not None else ref, 0.0, 0.6) for ref, cname, col in clusters]

    def target(_src, p):
        if ca is None:
            return mats[0]
        c = [0.0, 0.0, 0.0]
        for li in p.loop_indices:
            d = ca.data[li].color_srgb
            for i in range(3):
                c[i] += d[i]
        n = float(len(p.loop_indices))
        c = Vector((c[0] / n, c[1] / n, c[2] / n))
        best = min(range(len(clusters)), key=lambda k: (c - Vector(clusters[k][0])).length)
        return mats[best]

    remap_materials(obj, target)


def normalize(obj, size, keep_axes=False):
    """Longest side -> `size` m, long axis up (Z) unless keep_axes, origin at the box center."""
    lo, hi = bounds(obj)
    dims = hi - lo
    axis = 2 if keep_axes else max(range(3), key=lambda i: dims[i])
    me = obj.data
    if axis == 0:
        me.transform(Matrix.Rotation(1.5707963, 4, "Y"))
    elif axis == 1:
        me.transform(Matrix.Rotation(-1.5707963, 4, "X"))
    lo, hi = bounds(obj)
    center = (lo + hi) * 0.5
    me.transform(Matrix.Translation(-center))
    k = size / max(hi - lo)
    me.transform(Matrix.Scale(k, 4))
    me.update()


def add_crystal(obj, name, dirs, spec):
    pack, file, size, color = spec
    top = bounds(obj)[1].z
    crystal = import_any(os.path.join(dirs[pack], file))
    lo, hi = bounds(crystal)
    k = size / max(hi - lo)
    crystal.data.transform(Matrix.Translation(Vector((-(lo.x + hi.x) * 0.5, -(lo.y + hi.y) * 0.5, -lo.z))))
    crystal.data.transform(Matrix.Scale(k, 4))
    # Seat it a little into the shaft top.
    crystal.data.transform(Matrix.Translation(Vector((0.0, 0.0, top - size * 0.2))))
    mat = flat_material(f"{name}_Crystal", color, 0.0, 0.3)
    crystal.data.materials.clear()
    crystal.data.materials.append(mat)
    for p in crystal.data.polygons:
        p.material_index = 0
    bpy.ops.object.select_all(action="DESELECT")
    crystal.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()
    return bpy.context.view_layer.objects.active


def build_one(spec, dirs):
    name, out, pack, file, size, opt = spec
    bpy.ops.wm.read_factory_settings(use_empty=True)
    src = os.path.join(dirs[pack], file)
    obj = import_any(src)
    if "drop" in opt:
        drop_faces(obj, opt["drop"])
    if pack == "weapons":
        weapons_materials(obj, name, opt.get("merge", {}))
    elif "clusters" in opt:
        cluster_materials(obj, name, opt["clusters"])
    elif "flat" in opt:
        fname, col = opt["flat"]
        mat = flat_material(f"{name}_{fname}", col, 0.0, 0.3)
        remap_materials(obj, lambda _s, _p: mat)
    if "crystal" in opt:
        # Scale the shaft first so the crystal size is in meters.
        normalize(obj, size)
        lo, _hi = bounds(obj)
        obj.data.transform(Matrix.Translation(Vector((0.0, 0.0, -lo.z))))
        obj = add_crystal(obj, name, dirs, opt["crystal"])
    normalize(obj, size, opt.get("keep_axes", False))
    # Matte everywhere (the kept Kenney colormap too), so a later style pass can tint them.
    for s in obj.material_slots:
        b = principled(s.material)
        if b is not None:
            for link in list(b.inputs["Metallic"].links):
                s.material.node_tree.links.remove(link)
            b.inputs["Metallic"].default_value = 0.0
    if not opt.get("keep_texture"):
        for attr in list(obj.data.color_attributes):
            obj.data.color_attributes.remove(attr)
    tris = tri_count(obj)
    mats = len({s.material.name for s in obj.material_slots if s.material})
    lo, hi = bounds(obj)
    dims = [round(d, 3) for d in (hi - lo)]
    errors = []
    if tris > MAX_TRIS:
        errors.append(f"{name}: {tris} tris > {MAX_TRIS}")
    if mats > MAX_MATERIALS:
        errors.append(f"{name}: {mats} materiais > {MAX_MATERIALS}")
    os.makedirs(OUT[out], exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT[out], f"{name}.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_animations=False,
        export_vertex_color="NONE",
        use_selection=False,
    )
    colors = []
    for s in obj.material_slots:
        b = principled(s.material)
        if b is not None and not b.inputs["Base Color"].links:
            col = b.inputs["Base Color"].default_value
            colors.append({"material": s.material.name, "final": hex_srgb([lin_to_srgb(c) for c in col[:3]])})
    entry = {"name": name, "file": f"{out}/{name}.glb", "pack": PACKS[pack], "source": file,
             "tris": tris, "materials": mats, "size": dims, "colors": colors}
    if "crystal" in opt:
        entry["extra_source"] = f"{PACKS[opt['crystal'][0]]}: {opt['crystal'][1]}"
    return entry, errors


def main():
    args = parse()
    dirs = {"weapons": args.weapons_dir, "megakit": args.megakit_dir, "kenney": args.kenney_dir}
    manifest_path = os.path.join(ROOT, "game", "assets", "armas", "manifest.json")
    old = {}
    if os.path.exists(manifest_path):
        with open(manifest_path, encoding="utf-8") as f:
            old = {m["name"]: m for m in json.load(f).get("models", [])}
    models = []
    errors = []
    for spec in MODELS:
        if args.only and spec[0] != args.only:
            if spec[0] in old:
                models.append(old[spec[0]])
            continue
        entry, errs = build_one(spec, dirs)
        models.append(entry)
        errors += errs
        print("ITENS", json.dumps(entry))
    manifest = {"script": "art/blender/itens.py", "look": "original", "blender": bpy.app.version_string,
                "models": models}
    with open(manifest_path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")
    for e in errors:
        print("ITENS ERRO:", e)
    if errors:
        sys.exit(1)
    print(f"ITENS OK: {len(models)} modelos")


main()
