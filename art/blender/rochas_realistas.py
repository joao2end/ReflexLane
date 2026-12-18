"""Realistic rocks pipeline (D-154): scanned Poly Haven rocks (CC0) for the open world.

Reads the models already downloaded in art/vendor/polyhaven/models (glTF 1K with diff, nor_gl and
arm/rough maps; files renamed with a trailing "_" so Godot does not import them: they are copied to a
temporary folder with the right names before the import; nothing is downloaded). For every piece
(node of the glTF) listed in MODELS:
  1. separates the piece, applies its transforms and scales it to the nominal height of its kind;
  2. reduces a copy with the DECIMATE modifier (Collapse: the UV of the scan is kept) to the budget;
  3. bakes the NORMAL of the original (high, with its own normal map) into the reduced copy
     (bpy.ops.object.bake, selected to active, tangent space, OpenGL convention) in 1024 px; the
     pieces of one source share one baked map (each piece fills its own UV islands);
  4. centers the base: lowest point at y = 0 and the center of the box in XZ at the origin;
  5. one material "rr_scan_rock" (stone family of the D-119/D-151) with the scanned albedo, the
     baked normal and the ARM/roughness; metallic 0, roughness factor 1, no emission;
  6. exports game/assets/rochas_realistas/<id>.glb (textures referenced, not embedded: they live in
     game/assets/rochas_realistas/texturas/) and writes manifest.json and CREDITOS.md.
The game draws them with the rock shader of the D-151 mixed with these maps (RockTexture.scan_material).

Run (headless, never a window):
    blender -b --factory-startup --python-exit-code 1 -P art/blender/rochas_realistas.py -- [--only rr_id]
Contract: game/tests/CONTRATO_rochas_d154.md.
"""
import argparse
import json
import os
import shutil
import sys
import tempfile

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCE_DIR = "art/vendor/polyhaven/models"
OUT_REL = "game/assets/rochas_realistas"
OUT_DIR = os.path.join(ROOT, *OUT_REL.split("/"))
TEX_DIR = os.path.join(OUT_DIR, "texturas")
RES = "res://assets/rochas_realistas"
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
LICENSE = "CC0 (Poly Haven)"
BAKE_SIZE = 1024
MATERIAL = "rr_scan_rock"

## (id, source, glTF node, kind, nominal height m, target triangles). Kinds: "rocha" (outcrops,
## 400-2500 tris, 0.6-3.5 m), "penhasco" (border cliffs, 800-3000 tris, 2-8 m), "pedra" (small
## stones of the margins, beds and outcrop edges, 150-500 tris, 0.12-0.9 m). The game scales the
## blockers so their top stays low (camera), so the wide flat scans cover the most ground per draw;
## the flatter scans of the outcrops are "pedra" (fewer triangles: the Arena3D budget, D-002).
MODELS = [
    ("rr_rock_face_01", "rock_face_01", "rock_face_01", "penhasco", 2.4, 820),
    ("rr_rock_face_02", "rock_face_02", "rock_face_02", "penhasco", 2.4, 820),
    ("rr_boulder_01_penhasco", "boulder_01", "boulder_01", "penhasco", 2.2, 820),
    ("rr_boulder_01", "boulder_01", "boulder_01", "rocha", 1.0, 404),
    ("rr_namaqualand_boulders_01_a", "namaqualand_boulders_01", "namaqualand_rocks_01_a", "pedra", 0.7, 170),
    ("rr_namaqualand_boulders_01_b", "namaqualand_boulders_01", "namaqualand_rocks_01_b", "pedra", 0.7, 170),
    ("rr_rock_moss_set_01_rock01", "rock_moss_set_01", "rock_moss_set_01_rock01", "rocha", 1.4, 404),
    ("rr_rock_moss_set_01_rock03", "rock_moss_set_01", "rock_moss_set_01_rock03", "rocha", 1.1, 404),
    ("rr_rock_moss_set_01_rock06", "rock_moss_set_01", "rock_moss_set_01_rock06", "rocha", 1.2, 404),
    ("rr_rock_moss_set_02_rock10", "rock_moss_set_02", "rock_moss_set_02_rock10", "pedra", 0.75, 170),
    ("rr_rock_moss_set_02_rock12", "rock_moss_set_02", "rock_moss_set_02_rock12", "pedra", 0.75, 170),
    ("rr_rock_07", "rock_07", "rock_07", "pedra", 0.5, 200),
    ("rr_rock_09", "rock_09", "rock_09_LOD0", "pedra", 0.3, 200),
    ("rr_stone_01", "stone_01", "stone_01", "pedra", 0.4, 180),
    ("rr_namaqualand_rocks_01_a", "namaqualand_rocks_01", "namaqualand_rocks_02_a", "pedra", 0.4, 170),
    ("rr_namaqualand_rocks_01_b", "namaqualand_rocks_01", "namaqualand_rocks_02_b", "pedra", 0.25, 170),
    ("rr_namaqualand_rocks_01_c", "namaqualand_rocks_01", "namaqualand_rocks_02_c", "pedra", 0.25, 170),
    ("rr_namaqualand_stones_01_a", "namaqualand_stones_01", "namaqualand_stones_01_a", "pedra", 0.2, 160),
    ("rr_namaqualand_stones_01_b", "namaqualand_stones_01", "namaqualand_stones_01_b", "pedra", 0.25, 160),
    ("rr_namaqualand_stones_01_c", "namaqualand_stones_01", "namaqualand_stones_01_c", "pedra", 0.22, 160),
    ("rr_namaqualand_stones_01_e", "namaqualand_stones_01", "namaqualand_stones_01_e", "pedra", 0.25, 160),
]
MOSS_SOURCES = ("rock_moss_set_01", "rock_moss_set_02")


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--only", default="")
    return p.parse_args(argv)


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def author_of(src):
    with open(os.path.join(ROOT, SOURCE_DIR, src, "LICENSE.txt"), encoding="utf-8") as f:
        for line in f:
            if line.startswith("Autores:"):
                return line.split(":", 1)[1].strip()
    return ""


def stage_source(src):
    """Copies the vendor files of `src` (renamed with "_") to a temp folder; returns the .gltf path."""
    d = os.path.join(ROOT, SOURCE_DIR, src)
    tmp = tempfile.mkdtemp(prefix="rr_")
    for f in os.listdir(d):
        if f.endswith("_"):
            shutil.copy(os.path.join(d, f), os.path.join(tmp, f[:-1]))
    os.makedirs(os.path.join(tmp, "textures"), exist_ok=True)
    for f in os.listdir(os.path.join(d, "textures")):
        shutil.copy(os.path.join(d, "textures", f), os.path.join(tmp, "textures", f.rstrip("_")))
    return tmp, next(os.path.join(tmp, f) for f in os.listdir(tmp) if f.endswith(".gltf"))


def source_maps(src):
    """Copies the scanned albedo and ARM/roughness of `src` to texturas/ (real names): {kind: abs path}."""
    os.makedirs(TEX_DIR, exist_ok=True)
    vt = os.path.join(ROOT, SOURCE_DIR, src, "textures")
    out = {}
    for f in os.listdir(vt):
        name = f.rstrip("_")
        for key, kind in (("_diff_", "albedo"), ("_arm_", "arm"), ("_rough_", "roughness")):
            if key in name:
                dst = os.path.join(TEX_DIR, name)
                shutil.copy(os.path.join(vt, f), dst)
                out[kind] = dst
    return out


def mean_luma(path):
    """Mean luma (sRGB values) of the scanned albedo, without the empty (black) part of a set atlas."""
    import numpy as np
    img = bpy.data.images.load(path, check_existing=True)
    px = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(-1, img.channels)[:, :3]
    lum = px @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    lum = lum[lum > 0.02]
    return round(float(lum.mean()) if lum.size else 0.5, 4)


def write_import(path, normal):
    """Texture import settings (D-002: VRAM compressed with mipmaps; normal maps flagged)."""
    imp = path + ".import"
    want = {"compress/mode": "2", "compress/normal_map": "1" if normal else "2", "mipmaps/generate": "true",
            "detect_3d/compress_to": "0"}
    if os.path.exists(imp):
        # Keep Godot's file (uid), but make sure the settings are ours (an editor reimport may reset them).
        with open(imp, encoding="utf-8") as f:
            lines = f.read().split("\n")
        lines = [k + "=" + want[k] if "=" in ln and (k := ln.split("=", 1)[0]) in want else ln for ln in lines]
        with open(imp, "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines))
        return
    with open(imp, "w", encoding="utf-8", newline="\n") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n')
        f.write("compress/mode=2\ncompress/normal_map=%d\nmipmaps/generate=true\n" % (1 if normal else 2))
        f.write("detect_3d/compress_to=0\n")


def res_path(abs_path):
    rel = os.path.relpath(abs_path, OUT_DIR).replace("\\", "/")
    return RES + "/" + rel


def piece(node_name):
    """A copy of the glTF node `node_name` with its world transform applied (the original stays)."""
    src = bpy.data.objects[node_name]
    obj = src.copy()
    obj.data = src.data.copy()
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = None
    obj.matrix_world = src.matrix_world.copy()
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def scan_material(maps, normal_img):
    m = bpy.data.materials.new(MATERIAL)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 1.0
    alb = nt.nodes.new("ShaderNodeTexImage")
    alb.image = bpy.data.images.load(maps["albedo"], check_existing=True)
    nt.links.new(alb.outputs["Color"], bsdf.inputs["Base Color"])
    rough_path = maps.get("arm", maps.get("roughness"))
    rough = nt.nodes.new("ShaderNodeTexImage")
    rough.image = bpy.data.images.load(rough_path, check_existing=True)
    rough.image.colorspace_settings.name = "Non-Color"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(rough.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green" if "arm" in maps else "Red"], bsdf.inputs["Roughness"])
    nor = nt.nodes.new("ShaderNodeTexImage")
    nor.image = normal_img
    # The normal map is linked after the bake (the bake target cannot feed the shader it bakes).
    nt.nodes.active = nor
    return m


def link_normal(m):
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    nor = nt.nodes.active
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])


def build_source(src, entries):
    """Builds every piece of `src` in `entries`; returns the manifest entries."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    try:
        scene.render.engine = "CYCLES"
    except TypeError as e:
        raise SystemExit("Cycles indisponivel: %s" % e)
    scene.cycles.samples = 1
    scene.cycles.device = "CPU"
    tmp, gltf = stage_source(src)
    bpy.ops.import_scene.gltf(filepath=gltf)
    maps = source_maps(src)
    author = author_of(src)
    out = []
    # One baked normal map per source (each piece fills its own UV islands); a node used twice
    # (two sizes of one scan) gets its own map.
    images = {}
    nodes = [r[2] for r in entries]
    for (rid, _src, node, kind, height, target) in entries:
        key = src if nodes.count(node) == 1 else rid
        first_bake = key not in images
        if first_bake:
            img = bpy.data.images.new("%s_nor_gl" % key, BAKE_SIZE, BAKE_SIZE, alpha=False)
            img.colorspace_settings.name = "Non-Color"
            img.generated_color = (0.5, 0.5, 1.0, 1.0)
            images[key] = img
        img = images[key]
        high = piece(node)
        tris_original = tri_count(high)
        zs = [v.co.z for v in high.data.vertices]
        s = height / max(max(zs) - min(zs), 1e-6)
        high.data.transform(Matrix.Diagonal((s, s, s, 1.0)))
        xs = [v.co.x for v in high.data.vertices]
        ys = [v.co.y for v in high.data.vertices]
        zs = [v.co.z for v in high.data.vertices]
        high.data.transform(Matrix.Translation((-(min(xs) + max(xs)) * 0.5, -(min(ys) + max(ys)) * 0.5, -min(zs))))
        high.data.update()
        low = high.copy()
        low.data = high.data.copy()
        low.name = rid
        low.data.name = rid
        scene.collection.objects.link(low)
        bpy.ops.object.select_all(action="DESELECT")
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        # Split vertices (some scans are exported per face) stop the collapse: weld them first (the
        # UV stays per corner, so its seams survive).
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=0.0005 * height)
        bpy.ops.object.mode_set(mode="OBJECT")
        mod = low.modifiers.new("decimate", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = min(1.0, target / max(tris_original, 1))
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        tri_mod = low.modifiers.new("tri", "TRIANGULATE")
        bpy.ops.object.modifier_apply(modifier=tri_mod.name)
        # The reduced copy may lose a little of the base or the sides: recenter it the same way.
        xs = [v.co.x for v in low.data.vertices]
        ys = [v.co.y for v in low.data.vertices]
        zs = [v.co.z for v in low.data.vertices]
        shift = (-(min(xs) + max(xs)) * 0.5, -(min(ys) + max(ys)) * 0.5, -min(zs))
        low.data.transform(Matrix.Translation(shift))
        high.data.transform(Matrix.Translation(shift))
        for p in low.data.polygons:
            p.use_smooth = True
        low.data.materials.clear()
        low.data.materials.append(scan_material(maps, img))
        # NORMAL bake: original (selected) -> reduced (active), into the shared map of the source.
        bpy.ops.object.select_all(action="DESELECT")
        high.select_set(True)
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", use_selected_to_active=True,
                            cage_extrusion=0.04 * height, max_ray_distance=0.12 * height, margin=8,
                            use_clear=first_bake)
        link_normal(low.data.materials[0])
        dims = low.dimensions
        out.append({
            "name": rid, "file": rid + ".glb", "source": src, "source_node": node, "author": author,
            "url": "https://polyhaven.com/a/%s" % src, "kind": kind, "moss": src in MOSS_SOURCES,
            "tris": tri_count(low), "tris_original": tris_original, "surfaces": 1,
            "height": round(dims.z, 4), "footprint": [round(dims.x, 4), round(dims.y, 4)],
            "textures": {}, "_obj": low, "_nor": key,
        })
        bpy.data.objects.remove(high, do_unlink=True)
    nor_paths = {}
    for key, img in images.items():
        nor_paths[key] = os.path.join(TEX_DIR, "%s_nor_gl.png" % key)
        img.filepath_raw = nor_paths[key]
        img.file_format = "PNG"
        img.save()
        write_import(nor_paths[key], True)
    tex = {"albedo": res_path(maps["albedo"])}
    luma = mean_luma(maps["albedo"])
    write_import(maps["albedo"], False)
    for k in ("arm", "roughness"):
        if k in maps:
            tex[k] = res_path(maps[k])
            write_import(maps[k], False)
    # Export each piece alone (textures referenced from texturas/, not embedded).
    for e in out:
        low = e.pop("_obj")
        e["textures"] = dict(tex, normal=res_path(nor_paths[e.pop("_nor")]))
        e["albedo_luma"] = luma
        for o in list(scene.objects):
            o.select_set(o == low)
        bpy.context.view_layer.objects.active = low
        bpy.ops.export_scene.gltf(
            filepath=os.path.join(OUT_DIR, e["file"]), export_format="GLB", use_selection=True,
            export_apply=True, export_yup=True, export_animations=False, export_keep_originals=True,
            export_vertex_color="NONE", export_texcoords=True, export_normals=True, export_tangents=False,
        )
    shutil.rmtree(tmp, ignore_errors=True)
    return out


def write_manifest(manifest):
    head = {k: v for k, v in manifest.items() if k != "models"}
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(head, ensure_ascii=False)[:-1] + ', "models": [\n')
        f.write(",\n".join(json.dumps(m, ensure_ascii=False, separators=(",", ":")) for m in manifest["models"]))
        f.write("\n]}\n")


def write_credits(models):
    seen = {}
    for m in models:
        seen.setdefault(m["source"], m["author"])
    lines = ["# Rochas realistas (D-154)", "",
             "Modelos escaneados do Poly Haven, licenca CC0 (dominio publico), ja baixados em `%s`." % SOURCE_DIR,
             "Reduzidos e com o normal assado por `art/blender/rochas_realistas.py`.", ""]
    for src in sorted(seen):
        lines.append("- %s: %s, https://polyhaven.com/a/%s (CC0)" % (src, seen[src], src))
    with open(os.path.join(OUT_DIR, "CREDITOS.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def main():
    args = parse()
    os.makedirs(OUT_DIR, exist_ok=True)
    old = {}
    if os.path.exists(MANIFEST):
        with open(MANIFEST, encoding="utf-8") as f:
            old = {m["name"]: m for m in json.load(f).get("models", [])}
    by_src = {}
    for row in MODELS:
        by_src.setdefault(row[1], []).append(row)
    built = {}
    errors = []
    for src, rows in by_src.items():
        if args.only and not any(r[0] == args.only for r in rows):
            continue
        for e in build_source(src, rows):
            built[e["name"]] = e
    models = []
    for row in MODELS:
        e = built.get(row[0], old.get(row[0]))
        if e is None:
            continue
        lo, hi = {"rocha": (400, 2500), "penhasco": (800, 3000), "pedra": (150, 500)}[e["kind"]]
        if not lo <= e["tris"] <= hi:
            errors.append("%s: %d tris fora de [%d, %d]" % (e["name"], e["tris"], lo, hi))
        if e["tris_original"] < 4 * e["tris"]:
            errors.append("%s: reducao pequena (%d -> %d)" % (e["name"], e["tris_original"], e["tris"]))
        models.append(e)
    write_manifest({"script": "art/blender/rochas_realistas.py", "source_dir": SOURCE_DIR, "license": LICENSE,
                    "blender": bpy.app.version_string, "models": models})
    write_credits(models)
    for e in errors:
        print("ERRO:", e)
    print("rochas_realistas: %d modelos" % len(models))
    if errors:
        raise SystemExit(1)


main()
