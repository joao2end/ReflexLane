"""Loot models of D-158 phase 3: chest, gold coin and the pouch of a passive item on the floor.

Source: Quaternius "Fantasy Props MegaKit" (Standard, CC0) glTF (Chest_Wood, Coin, Bag), the same
pack of the D-120 potions (art/vendor/quaternius/fantasy_props_megakit/pacote, not in git). Unlike
art/blender/itens.py these keep the pack's PBR trim textures (realistic wood, iron and leather),
downscaled to TEX_SIZE and saved as JPEG inside the .glb, so the loot reads as real objects in the
clearing (no flat neon colors). The chest is split in two nodes, "Base" and "Tampa" (the lid, with
its origin on the hinge, from the pack's rig), so the game opens it by turning "Tampa" around X;
its front faces Godot +Z. Each model is scaled so its longest side is SIZE m and sits on the
ground (origin at the bottom center; the lid at the hinge).

Run (headless, never a window):
    blender -b --factory-startup --python-exit-code 1 -P art/blender/loot.py -- [--megakit-dir D]
Writes game/assets/itens/{bau,moeda,bolsa}.glb and game/assets/itens/loot_manifest.json.
"""
import argparse
import json
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ROOT = os.path.dirname(ROOT) if os.path.basename(ROOT) == "art" else ROOT
DEF_MEGAKIT = "art/vendor/quaternius/fantasy_props_megakit/pacote/Exports/glTF"
OUT = os.path.join(ROOT, "game", "assets", "itens")
PACK = "Fantasy Props MegaKit (Quaternius, CC0)"
TEX_SIZE = 512
MAX_TRIS = 4000

## name, source, size (m, longest side).
MODELS = [
    ("bau", "Chest_Wood.gltf", 1.4),
    ("moeda", "Coin.gltf", 0.55),
    ("bolsa", "Bag.gltf", 0.6),
]


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--megakit-dir", default=os.path.join(ROOT, DEF_MEGAKIT))
    return p.parse_args(argv)


def import_gltf(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def bake_meshes(new):
    """Applies armatures (rest pose) and parents into the mesh data; returns the meshes and the
    world position of each bone head (name -> Vector)."""
    heads = {}
    for o in new:
        if o.type == "ARMATURE":
            for b in o.data.bones:
                heads[b.name] = o.matrix_world @ b.head_local
    meshes = [o for o in new if o.type == "MESH"]
    for o in meshes:
        for m in list(o.modifiers):
            o.modifiers.remove(m)
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        for g in list(o.vertex_groups):
            o.vertex_groups.remove(g)
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    return meshes, heads


def bounds_of(objs):
    vs = [v.co for o in objs for v in o.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    return lo, hi


def matte_materials():
    """Metallic 0 everywhere (the clearing has no reflections: metal reads black from the top
    camera); the roughness map stays."""
    for m in bpy.data.materials:
        if m.node_tree is None:
            continue
        for n in m.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                for link in list(n.inputs["Metallic"].links):
                    m.node_tree.links.remove(link)
                n.inputs["Metallic"].default_value = 0.0


def shrink_images():
    for img in bpy.data.images:
        if img.size[0] > TEX_SIZE or img.size[1] > TEX_SIZE:
            img.scale(TEX_SIZE, TEX_SIZE)


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    return o


def tris(objs):
    n = 0
    for o in objs:
        o.data.calc_loop_triangles()
        n += len(o.data.loop_triangles)
    return n


def build(name, src, size):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    new = import_gltf(src)
    meshes, heads = bake_meshes(new)
    lo, hi = bounds_of(meshes)
    k = size / max(hi - lo)
    # Bottom center to the origin, scaled to `size`.
    shift = Matrix.Scale(k, 4) @ Matrix.Translation(Vector((-(lo.x + hi.x) * 0.5, -(lo.y + hi.y) * 0.5, -lo.z)))
    for o in meshes:
        o.data.transform(shift)
    heads = {n: shift @ h for n, h in heads.items()}
    if name == "bau":
        lids = [o for o in meshes if "Lid" in o.name]
        bases = [o for o in meshes if o not in lids]
        base = join(bases, "Base")
        lid = join(lids, "Tampa")
        # Hinge: the lid bone head when the rig has one, else the back-bottom edge of the lid.
        llo, lhi = bounds_of([lid])
        hinge = heads.get("Chest_Top")
        if hinge is None:
            hinge = Vector((0.0, lhi.y, llo.z))
        # Front must face Blender -Y (Godot +Z): the lid's hinge sits at its back (+Y side).
        if hinge.y < (llo.y + lhi.y) * 0.5:
            flip = Matrix.Rotation(3.14159265, 4, "Z")
            for o in (base, lid):
                o.data.transform(flip)
            hinge = flip @ hinge
        lid.data.transform(Matrix.Translation(-hinge))
        lid.location = hinge
        meshes = [base, lid]
    else:
        meshes = [join(meshes, name.capitalize())]
    matte_materials()
    shrink_images()
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, f"{name}.glb"),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_animations=False,
        export_skins=False,
        export_image_format="JPEG",
        export_jpeg_quality=85,
        use_selection=False,
    )
    dlo, dhi = bounds_of(meshes)
    return {"name": name, "file": f"itens/{name}.glb", "pack": PACK, "source": os.path.basename(src),
            "tris": tris(meshes), "size": [round(d, 3) for d in (dhi - dlo)], "textures": TEX_SIZE}


def main():
    args = parse()
    out = []
    errors = []
    for name, file, size in MODELS:
        e = build(name, os.path.join(args.megakit_dir, file), size)
        if e["tris"] > MAX_TRIS:
            errors.append(f"{name}: {e['tris']} tris > {MAX_TRIS}")
        out.append(e)
        print("LOOT", json.dumps(e))
    with open(os.path.join(OUT, "loot_manifest.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"script": "art/blender/loot.py", "blender": bpy.app.version_string, "models": out}, f, indent=2,
                  ensure_ascii=False)
        f.write("\n")
    for e in errors:
        print("LOOT ERRO:", e)
    if errors:
        sys.exit(1)
    print(f"LOOT OK: {len(out)} modelos")


main()
