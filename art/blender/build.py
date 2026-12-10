"""Builds one asset headless, validates it, exports .glb + manifest.

blender -b --factory-startup --python-exit-code 1 -P art/blender/build.py -- \
    --asset calibracao --out game/assets/models [--preview out/previews] [--save-blend out/blend]

Exit code 1 if validation fails (budget, palette, scale, animations).
"""
import argparse
import importlib.util
import json
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "lib"))
import rl  # noqa: E402

REQUIRED_ANIMS = {
    "personagem": ["idle", "walk", "attack", "hit", "death"],
    "inimigo": ["idle", "walk", "attack", "hit", "death"],
    "minion": ["idle", "walk", "attack", "hit", "death"],
    "calibracao": ["idle", "attack"],
    "efeito": [],
}
PALETTE_RULE_OWN = "every material comes from rl.mat() with a base color inside art/palette.json"
PALETTE_RULE_VENDOR = ("D-042: vendor textures kept (each material tagged rl_vendor with an image base color); "
                       "team color comes from the blue/red ground ring drawn by the game with Palette.TIME_*")
DEFAULT_HEIGHT = {
    "personagem": [1.6, 2.4], "inimigo": [1.4, 2.6], "minion": [0.6, 1.1],
    "calibracao": [0.8, 2.0], "efeito": [0.05, 3.0],
}


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--asset", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--preview", default="")
    p.add_argument("--save-blend", default="")
    return p.parse_args(argv)


def load_asset(name):
    path = os.path.join(HERE, "assets", f"{name}.py")
    spec = importlib.util.spec_from_file_location(f"asset_{name}", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def mesh_objects():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def count_tris():
    dg = bpy.context.evaluated_depsgraph_get()
    total = 0
    for o in mesh_objects():
        m = o.evaluated_get(dg).to_mesh()
        m.calc_loop_triangles()
        total += len(m.loop_triangles)
        o.evaluated_get(dg).to_mesh_clear()
    return total


def bounds():
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in mesh_objects():
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def _vendor_textured(m):
    if m.node_tree is None:
        return False
    bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None or not bsdf.inputs["Base Color"].is_linked:
        return False
    stack = [l.from_node for l in bsdf.inputs["Base Color"].links]
    while stack:
        n = stack.pop()
        if n.type == "TEX_IMAGE" and n.image is not None:
            return True
        for i in n.inputs:
            stack.extend(l.from_node for l in i.links)
    return False


def check_palette(errors):
    tol = rl.PALETTE.get("tolerance", 0.06)
    used = set()
    for o in mesh_objects():
        for m in o.data.materials:
            if m is None:
                errors.append(f"{o.name}: slot de material vazio")
                continue
            used.add(m.name)
            if m.get("rl_vendor"):
                # D-042: vendor models keep their own textures; the palette (D-019) applies
                # to the team indicator (ground ring drawn by the game) and effects.
                # A vendor material passes when its base color comes from a vendor texture.
                if not _vendor_textured(m):
                    errors.append(f"material '{m.name}': vendor sem textura base (paleta)")
                continue
            key = m.get("rl_palette")
            if not key:
                errors.append(f"material '{m.name}' nao veio de rl.mat() (sem rl_palette)")
                continue
            bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            want = rl.palette_linear(key)
            got = tuple(bsdf.inputs["Base Color"].default_value)[:3]
            if max(abs(a - b) for a, b in zip(want, got)) > tol:
                errors.append(f"material '{m.name}': cor base fora da paleta '{key}'")
    return sorted(used)


def _uses_vendor_materials():
    return any(m is not None and m.get("rl_vendor") for o in mesh_objects() for m in o.data.materials)


def preview(out_dir, name):
    os.makedirs(out_dir, exist_ok=True)
    scn = bpy.context.scene
    try:
        scn.render.engine = "BLENDER_WORKBENCH"
    except TypeError as e:
        print("preview: workbench indisponivel:", e)
        return
    lo, hi = bounds()
    center = (lo + hi) / 2
    size = max((hi - lo).length, 1.0)
    cam_data = bpy.data.cameras.new("preview_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = size * 1.3
    cam = bpy.data.objects.new("preview_cam", cam_data)
    scn.collection.objects.link(cam)
    # Same angle as the game camera: 55 deg down, 45 deg yaw.
    pitch, yaw, dist = math.radians(55), math.radians(45), 20
    cam.location = center + Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch))) * dist
    cam.rotation_euler = (math.radians(90) - pitch, 0, yaw)
    scn.camera = cam
    scn.render.resolution_x = 512
    scn.render.resolution_y = 512
    scn.render.film_transparent = False
    world = bpy.data.worlds.new("preview_world")
    scn.world = world
    sh = scn.display.shading
    # 1) colored
    world.color = (0.02, 0.025, 0.04)
    sh.light = "STUDIO"
    sh.color_type = "MATERIAL"
    scn.render.filepath = os.path.join(out_dir, f"{name}.png")
    bpy.ops.render.render(write_still=True)
    # 2) silhouette (readability check: shape must read without color)
    world.color = (1, 1, 1)
    sh.light = "FLAT"
    sh.color_type = "SINGLE"
    sh.single_color = (0, 0, 0)
    scn.render.filepath = os.path.join(out_dir, f"{name}_silhueta.png")
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
    print(f"preview: {out_dir}")


def main():
    args = parse()
    rl.reset()
    mod = load_asset(args.asset)
    meta = mod.META
    mod.build(rl)
    bpy.context.view_layer.update()

    kind = meta["kind"]
    errors = []
    tris = count_tris()
    budget = meta["budget"]
    if tris > budget["tris"]:
        errors.append(f"tris {tris} > orcamento {budget['tris']}")
    arms = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
    bones = sum(len(a.data.bones) for a in arms)
    if bones > budget.get("bones", 0):
        errors.append(f"ossos {bones} > orcamento {budget.get('bones', 0)}")
    materials = check_palette(errors)
    if len(materials) > budget.get("materials", 3):
        errors.append(f"materiais {len(materials)} > orcamento {budget.get('materials', 3)}")
    # Measure the rest pose: with every NLA track active the evaluated pose is a blend of
    # all animations (e.g. death + idle), which shrinks the bounds.
    arms_pose = [(a, a.data.pose_position) for a in arms]
    for a, _ in arms_pose:
        a.data.pose_position = "REST"
    bpy.context.view_layer.update()
    lo, hi = bounds()
    for a, pp in arms_pose:
        a.data.pose_position = pp
    bpy.context.view_layer.update()
    height = hi.z - lo.z
    hmin, hmax = meta.get("height", DEFAULT_HEIGHT[kind])
    scale_ok = hmin <= height <= hmax and abs(lo.z) < 0.05
    if not scale_ok:
        errors.append(f"altura {height:.2f} m fora de [{hmin}, {hmax}] ou base fora do chao (z_min={lo.z:.2f})")
    anims = sorted({t.name for a in arms if a.animation_data for t in a.animation_data.nla_tracks})
    for req in REQUIRED_ANIMS[kind]:
        if req not in anims:
            errors.append(f"falta animacao '{req}'")
    if "attack" in anims and "hit" not in rl.EVENTS.get("attack", {}):
        errors.append("animacao 'attack' sem evento 'hit'")

    os.makedirs(args.out, exist_ok=True)
    glb = os.path.join(args.out, f"{meta['name']}.glb")
    bpy.ops.export_scene.gltf(
        filepath=glb,
        export_format="GLB",
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_apply=False,
        export_yup=True,
    )
    manifest = {
        "file": f"{meta['name']}.glb",
        "kind": kind,
        "tris": tris,
        "bones": bones,
        "materials": materials,
        "animations": anims,
        "events": rl.EVENTS,
        "fps": rl.FPS,
        "height": round(height, 3),
        "budget": budget,
        "palette_ok": not any("paleta" in e or "rl.mat" in e for e in errors),
        "palette_rule": PALETTE_RULE_VENDOR if _uses_vendor_materials() else PALETTE_RULE_OWN,
        "scale_ok": scale_ok,
        "errors": errors,
        "blender": bpy.app.version_string,
    }
    if meta.get("source"):
        manifest["source"] = meta["source"]
    with open(os.path.join(args.out, f"{meta['name']}.manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)

    if args.save_blend:
        os.makedirs(args.save_blend, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(args.save_blend, f"{meta['name']}.blend"))
    if args.preview:
        preview(args.preview, meta["name"])

    print(json.dumps({k: manifest[k] for k in ("file", "tris", "bones", "animations", "height", "errors")}, ensure_ascii=False))
    if errors:
        for e in errors:
            print("ASSET ERRO:", e)
        sys.exit(1)


main()
