"""Realistic vegetation of the open world (D-152), from the Poly Haven models and textures (CC0)
already in art/vendor/polyhaven (nothing is downloaded).

Sources (art/vendor/polyhaven/models/<id>): fern_02, shrub_03, shrub_04, shrub_sorrel_01,
weed_plant_02, nettle_plant, grass_medium_02, pine_sapling_small, fir_sapling, tree_stump_01,
tree_stump_02, dead_tree_trunk_02 (pine_roots stays unused); bark textures
(art/vendor/polyhaven/<id>): bark_brown_02, knotted_pine_bark (moss_wood stays unused).
The vendor files end in "_" (*.gltf_, *.bin_, *.jpg_) so Godot never imports them: they are
copied, without the "_", to out/vegetacao_realista/src first.

Technique (game camera is high and ~20 m away; the photo and the cut-out sell the realism, not
the mesh density):
- "cartas": the original model is rendered orthographically (Cycles, emission only, transparent
  film) from the side (two azimuths per variant) and from the top, giving its albedo and its
  camera-space normal (= tangent-space normal of a card facing the camera). The renders are
  packed into one atlas (color with alpha + normal), the transparent texels are filled with the
  nearest leaf color (no dark fringe in the mipmaps) and the color is graded toward the
  photographic ground (D-149). The game mesh is a clump of crossed vertical cards plus a top card
  per member, one surface, alpha scissor, both faces.
- "tronco_e_copa" (trees): the same cards for the crown (the sapling scaled to a young conifer)
  plus a thin six-sided trunk whose bark photo lives in the same atlas: one surface (one draw per
  MultiMesh, shadows on).
- "malha_reduzida" (stumps and logs): the scan is decimated to the budget and the normal of the
  original is baked (Cycles, selected to active) onto the reduced mesh; the photo albedo is the
  original one.
Outputs game/assets/vegetacao_realista/<id>.glb, manifest.json and CREDITOS.md.

Run (headless, never a window):
    .\\scripts\\vegetacao.ps1 [-Only veg_grama_a]
or
    blender -b --factory-startup --python-exit-code 1 -P art/blender/vegetacao_realista.py -- [--only id]
"""
import argparse
import colorsys
import json
import math
import os
import random
import shutil
import struct
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
VENDOR = "art/vendor/polyhaven"
# Leaf scans of ambientCG (CC0 1.0, already in the repository): photographed leaves and sprigs
# (Color, NormalGL, Opacity) on small quads clustered around the Poly Haven models before they are
# rendered into the cards: LeafSet019 (pine needles) in the conifer crowns, LeafSet024 (beech) and
# LeafSet005 (twig with leaves) in the broadleaf bush, LeafSet016 (oak) in the low bush,
# LeafSet020 (dandelion) in the weeds and LeafSet026 (foliage) in the clearing sorrel. They are
# textures of the cards, not "sources" of the models (manifest field "textures").
LEAF_VENDOR = "art/vendor/ambientcg"
LEAF_LICENSE = "CC0 1.0 (ambientCG)"
OUT_DIR = os.path.join(ROOT, "game", "assets", "vegetacao_realista")
WORK = os.path.join(ROOT, "out", "vegetacao_realista")
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
LICENSE = "CC0 (Poly Haven)"
LOOK = "realista"
SCRIPT = "art/blender/vegetacao_realista.py"

ATLAS = 1024
GRID = 4
CELL = ATLAS // GRID
SUPERSAMPLE = 2
SAMPLES = 24
ALPHA_CUTOFF = 0.4
ROUGHNESS = 0.92
# Stumps are small on screen: 512 px photo albedo and baked normal (PNG: JPEG chroma shifts the hue of
# the grayish wood toward red).
STUMP_TEX = 512
BARK_GUTTER = 32
# Lean of the side cards of bushes, plants and grass (deg from vertical).
CARD_TILT = 32.0
# Lowest hue of any texel (yellowish brown: >= 0.1 from the enemy red and the damage color after
# GPU compression); per-texel saturation cap.
WARM_FLOOR = 0.15
# Darkest value of a texel: pure black has no stable hue after GPU compression.
V_FLOOR = 0.05
SAT_CAP = 0.7
WARM_GRAY_HUE = 0.16
WARM_GRAY_SAT = 0.07
TRIS_MAX = {"arvore": 700, "arbusto": 96, "grama": 32, "junco": 32, "flor": 96, "planta": 160, "toco": 400}

# Color grade toward the photographic ground (D-149: walkable ground luma 0.20-0.36, saturation
# 0.12-0.38): every atlas is brought to a target mean luma ("luma") with the saturation of its
# mean color capped ("sat_max"); foliage a bit darker than the ground, never cartoon green.
# "alpha_ramp" maps the rendered coverage to the card alpha (thin blades stay solid when cut).
GRADE_FOLIAGE = {"luma": 0.27, "sat_max": 0.40, "contrast": 1.4, "alpha_grow": 1}
GRADE_GRASS = {"luma": 0.30, "sat_max": 0.38, "contrast": 1.2, "alpha_grow": 1, "alpha_ramp": (0.08, 0.5)}
GRADE_TREE = {"luma": 0.21, "sat_max": 0.38, "contrast": 1.6}

# Card models. "members": (render set, x, y, scale, yaw deg) in source meters; the whole clump
# is then scaled so its top is at "height" m. A render set is a variant of the source (object
# suffix, "" = all) or a "groups" entry: a tight tuft of variants (variant, x, y, yaw, scale)
# rendered together (denser cards). "top": a top card per member at this fraction of the member
# height (None = none). "stretch": extra vertical scale of the cards.
_TUFT_A = [("c", 0.0, 0.0, 0, 1.0), ("d", 0.04, 0.02, 70, 0.9), ("b", -0.04, 0.02, 140, 1.0),
           ("e", 0.0, -0.04, 210, 0.85), ("a", 0.03, -0.02, 280, 1.1), ("b", -0.02, -0.03, 20, 0.9),
           ("c", 0.02, 0.04, 330, 0.8), ("a", -0.03, 0.0, 100, 1.2)]
_TUFT_B = [("d", 0.0, 0.0, 30, 1.0), ("e", -0.04, 0.02, 100, 0.8), ("c", 0.03, 0.03, 170, 0.9),
           ("b", 0.02, -0.04, 250, 1.0), ("a", -0.03, -0.02, 320, 1.2), ("c", 0.0, 0.03, 60, 0.8),
           ("d", 0.04, -0.01, 200, 0.85)]
_TUFT_C = [("e", 0.0, 0.0, 0, 1.0), ("e", 0.03, 0.02, 120, 0.9), ("d", -0.03, 0.02, 240, 0.9),
           ("c", 0.01, -0.03, 60, 0.85), ("e", -0.02, -0.02, 180, 0.95), ("d", 0.02, 0.0, 300, 0.9),
           ("e", 0.0, 0.03, 90, 0.85)]
CARDS = {
    "veg_arbusto_a": {"kind": "arbusto", "src": "shrub_03", "height": 1.15, "top": 0.6, "grade": dict(GRADE_FOLIAGE, contrast=1.9),
                      "groups": {"moita_a": [("a", 0.0, 0.0, 0, 1.0), ("b", 0.05, 0.03, 50, 1.0), ("c", -0.05, 0.03, 100, 1.1),
                                             ("d", 0.0, -0.05, 150, 1.2), ("a", 0.04, -0.04, 200, 0.9), ("b", -0.04, -0.03, 250, 0.95),
                                             ("c", 0.02, 0.06, 300, 1.0), ("d", -0.06, 0.0, 330, 1.1), ("a", 0.07, 0.0, 20, 0.85),
                                             {"leaves": "LeafSet024", "center": (0.0, 0.0, 0.15), "radii": (0.14, 0.14, 0.12),
                                              "n": 120, "size": 0.06, "seed": 11},
                                             {"leaves": "LeafSet005", "center": (0.0, 0.0, 0.17), "radii": (0.15, 0.15, 0.13),
                                              "n": 40, "size": 0.08, "seed": 12}],
                                 "moita_b": [("d", 0.0, 0.0, 20, 1.2), ("c", 0.05, 0.02, 80, 1.1), ("b", -0.04, 0.04, 140, 1.0),
                                             ("a", 0.01, -0.05, 200, 1.0), ("d", 0.05, -0.03, 260, 1.0), ("c", -0.05, -0.02, 320, 1.0),
                                             ("b", 0.0, 0.06, 10, 0.9),
                                             {"leaves": "LeafSet024", "center": (0.0, 0.0, 0.14), "radii": (0.13, 0.13, 0.11),
                                              "n": 110, "size": 0.06, "seed": 21},
                                             {"leaves": "LeafSet005", "center": (0.0, 0.0, 0.16), "radii": (0.14, 0.14, 0.12),
                                              "n": 35, "size": 0.08, "seed": 22}]},
                      "members": [("moita_a", 0.0, 0.0, 1.0, 0), ("moita_b", 0.09, 0.04, 0.85, 50), ("moita_a", -0.08, 0.05, 0.8, 110),
                                  ("moita_b", 0.0, -0.09, 0.85, 170), ("moita_a", 0.06, -0.06, 0.75, 240)]},
    "veg_arbusto_b": {"kind": "arbusto", "src": "shrub_04", "height": 0.95, "top": 0.6, "grade": dict(GRADE_FOLIAGE, contrast=2.0),
                      "groups": {"moita": [("", 0.0, 0.0, 0, 1.0), ("", 0.0, 0.0, 60, 0.95), ("", 0.0, 0.0, 120, 0.9),
                                          {"leaves": "LeafSet016", "center": (0.0, 0.0, 0.09), "radii": (0.22, 0.22, 0.09),
                                           "n": 90, "size": 0.07, "seed": 31}]},
                      "members": [("moita", 0.0, 0.0, 1.0, 0), ("moita", 0.10, 0.06, 0.8, 35), ("moita", -0.09, -0.05, 0.8, 95),
                                  ("moita", 0.0, 0.11, 0.75, 155)]},
    "veg_grama_a": {"kind": "grama", "src": "grass_medium_02", "height": 0.42, "top": None, "grade": GRADE_GRASS,
                    "groups": {"tufo_a": _TUFT_A, "tufo_b": _TUFT_B},
                    "members": [("tufo_a", 0.0, 0.0, 1.0, 0), ("tufo_b", 0.08, 0.05, 0.9, 60), ("tufo_a", -0.08, 0.04, 0.85, 120)]},
    "veg_grama_b": {"kind": "grama", "src": "grass_medium_02", "height": 0.32, "top": None, "grade": GRADE_GRASS,
                    "groups": {"tufo_b": _TUFT_B, "tufo_c": _TUFT_C},
                    "members": [("tufo_b", 0.0, 0.0, 1.0, 20), ("tufo_c", 0.10, -0.03, 0.9, 80), ("tufo_b", -0.09, 0.05, 0.85, 140)]},
    "veg_junco": {"kind": "junco", "src": "grass_medium_02", "height": 1.25, "top": None, "stretch": 2.6, "tilt": 12.0,
                  "grade": {"luma": 0.28, "sat_max": 0.38, "contrast": 1.2, "alpha_grow": 2, "alpha_ramp": (0.08, 0.45)},
                  "groups": {"tufo_c": _TUFT_C},
                  "members": [("tufo_c", 0.0, 0.0, 1.0, 0), ("tufo_c", 0.06, 0.04, 0.85, 60), ("tufo_c", -0.05, 0.03, 0.8, 120)]},
    "veg_azedinha": {"kind": "flor", "src": "shrub_sorrel_01", "height": 0.38, "top": 0.5, "grade": dict(GRADE_FOLIAGE, alpha_grow=2),
                     "groups": {"touceira_a": [("d", 0.0, 0.0, 0, 1.0), ("a", 0.05, 0.02, 60, 1.0), ("b", -0.05, 0.03, 130, 1.0),
                                               ("e", 0.01, -0.05, 200, 1.0),
                                               {"leaves": "LeafSet026", "center": (0.0, 0.0, 0.012), "radii": (0.08, 0.08, 0.015),
                                                "n": 22, "size": 0.045, "seed": 41}],
                                "touceira_b": [("k", 0.0, 0.0, 0, 1.2), ("f", 0.04, 0.03, 90, 1.0), ("e", -0.04, 0.02, 180, 1.0),
                                               ("b", 0.0, -0.04, 270, 0.9),
                                               {"leaves": "LeafSet026", "center": (0.0, 0.0, 0.012), "radii": (0.08, 0.08, 0.015),
                                                "n": 22, "size": 0.045, "seed": 42}]},
                     "members": [("touceira_a", 0.0, 0.0, 1.0, 0), ("touceira_b", 0.06, 0.03, 0.9, 70),
                                 ("touceira_a", -0.05, 0.04, 0.85, 150), ("touceira_b", 0.0, -0.06, 0.9, 230)]},
    "veg_erva": {"kind": "flor", "src": "weed_plant_02", "height": 0.45, "top": 0.5, "grade": GRADE_FOLIAGE,
                 "groups": {"erva_a": [("a", 0.0, 0.0, 0, 1.0), ("d", 0.08, 0.03, 120, 1.0),
                                       {"leaves": "LeafSet020", "center": (0.03, 0.0, 0.015), "radii": (0.12, 0.1, 0.02),
                                        "n": 30, "size": 0.06, "seed": 51}],
                            "erva_b": [("b", 0.0, 0.0, 40, 1.0), ("e", -0.07, 0.04, 200, 1.0),
                                       {"leaves": "LeafSet020", "center": (-0.03, 0.0, 0.015), "radii": (0.11, 0.1, 0.02),
                                        "n": 28, "size": 0.06, "seed": 52}]},
                 "members": [("erva_a", 0.0, 0.0, 1.0, 0), ("erva_b", 0.12, 0.05, 1.0, 70), ("erva_a", -0.11, 0.06, 0.9, 160),
                             ("erva_b", 0.02, -0.12, 0.9, 240)]},
    "veg_samambaia": {"kind": "planta", "src": "fern_02", "height": 0.75, "top": 0.55, "grade": dict(GRADE_FOLIAGE, contrast=1.8),
                      "members": [("b", 0.0, 0.0, 1.0, 0), ("c", 0.0, 0.0, 0.85, 75), ("a", 0.0, 0.0, 1.1, 150),
                                  ("d", 0.0, 0.0, 1.1, 230)]},
    "veg_urtiga": {"kind": "planta", "src": "nettle_plant", "height": 0.85, "top": 0.55, "grade": GRADE_FOLIAGE,
                   "members": [("tall_a", 0.0, 0.0, 1.0, 0), ("tall_b", 0.07, 0.05, 1.0, 60), ("medium_a", -0.07, 0.05, 1.0, 120),
                               ("medium_b", 0.0, -0.07, 1.0, 180), ("small_a", 0.08, -0.06, 1.0, 240), ("tall_a", -0.06, -0.06, 0.9, 300)]},
}

# Trees: crown cards of a sapling variant + bark trunk (same atlas, one surface). NEEDLES: ambientCG
# pine sprigs in a cone inside the crown (cone = radius as a fraction of the sapling width, z0/z1 as
# fractions of its height; size as a fraction of the height) rendered with the sapling.
NEEDLES = [{"leaves": "LeafSet019", "cone": (0.5, 0.12, 0.97), "n": 320, "size": 0.085, "seed": 7}]
TREES = {
    "veg_pinheiro_a": {"src": "pine_sapling_small", "variant": "a", "bark": "bark_brown_02", "height": 4.6,
                       "trunk": (0.10, 0.62), "grade": GRADE_TREE, "crown_leaves": NEEDLES},
    "veg_abeto_a": {"src": "fir_sapling", "variant": "a", "bark": "knotted_pine_bark", "height": 4.2,
                    "trunk": (0.10, 0.6), "grade": GRADE_TREE, "crown_leaves": NEEDLES},
    "veg_abeto_b": {"src": "fir_sapling", "variant": "b", "bark": "knotted_pine_bark", "height": 3.5,
                    "trunk": (0.09, 0.55), "grade": GRADE_TREE, "crown_leaves": NEEDLES},
}

# Stumps and logs: reduced mesh + baked normal. "lift": base raised so the bottom is near y = 0.
STUMPS = {
    "veg_toco_a": {"src": "tree_stump_01", "budget": 380, "scale": 1.0},
    "veg_toco_b": {"src": "tree_stump_02", "budget": 380, "scale": 1.0},
    "veg_tronco_caido": {"src": "dead_tree_trunk_02", "budget": 390, "scale": 0.8},
}


# --- helpers -----------------------------------------------------------------------------------

def log(*a):
    print("[vegetacao]", *a, flush=True)


def vendor_dir(sid):
    for rel in (os.path.join(VENDOR, "models", sid), os.path.join(VENDOR, sid)):
        p = os.path.join(ROOT, rel)
        if os.path.isfile(os.path.join(p, "LICENSE.txt")):
            return p
    raise RuntimeError("origem sem LICENSE.txt: " + sid)


def copy_source(sid):
    """Copies art/vendor/polyhaven/[models/]<sid> to WORK/src/<sid> without the trailing '_'."""
    src = vendor_dir(sid)
    dst = os.path.join(WORK, "src", sid)
    for r, _, fs in os.walk(src):
        for f in fs:
            rel = os.path.relpath(os.path.join(r, f), src)
            out = os.path.join(dst, rel[:-1] if rel.endswith("_") else rel)
            os.makedirs(os.path.dirname(out), exist_ok=True)
            if not os.path.exists(out) or os.path.getsize(out) != os.path.getsize(os.path.join(r, f)):
                shutil.copyfile(os.path.join(r, f), out)
    return dst


def authors(sid):
    for line in open(os.path.join(vendor_dir(sid), "LICENSE.txt"), encoding="utf-8"):
        if line.startswith("Autores:"):
            return [a.strip() for a in line[len("Autores:"):].split(",") if a.strip()]
    return []


def title(sid):
    return open(os.path.join(vendor_dir(sid), "LICENSE.txt"), encoding="utf-8").readline().split(" - ")[0].strip()


def reset():
    _LEAF_MATS.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_source(sid):
    d = copy_source(sid)
    g = [f for f in os.listdir(d) if f.endswith(".gltf")][0]
    bpy.ops.import_scene.gltf(filepath=os.path.join(d, g))
    return [o for o in bpy.data.objects if o.type == "MESH"]


def tri_count(objs):
    n = 0
    for o in objs:
        for p in o.data.polygons:
            n += len(p.vertices) - 2
    return n


def world_verts(objs):
    pts = []
    for o in objs:
        m = o.matrix_world
        co = np.empty(len(o.data.vertices) * 3, dtype=np.float32)
        o.data.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        R = np.array(m.to_3x3())
        T = np.array(m.translation)
        pts.append(co @ R.T + T)
    return np.concatenate(pts) if pts else np.zeros((0, 3))


def srgb(x):
    x = np.clip(x, 0.0, 1.0)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(x, 1.0 / 2.4) - 0.055)


def lin(x):
    x = np.clip(x, 0.0, 1.0)
    return np.where(x <= 0.04045, x / 12.92, np.power((x + 0.055) / 1.055, 2.4))


# --- render setup ------------------------------------------------------------------------------

def setup_render():
    sc = bpy.context.scene
    try:
        sc.render.engine = "CYCLES"
    except TypeError as e:
        raise RuntimeError(str(e))
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = False
    sc.cycles.use_adaptive_sampling = False
    sc.cycles.max_bounces = 0
    sc.cycles.transparent_max_bounces = 128
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "32"
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_percentage = 100
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[1].default_value = 0.0
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def bake_materials(objs, out=None):
    """Adds to every material an albedo and a normal emission branch; returns {mat: (out, a, n)}
    (the materials already in `out` are kept as they are)."""
    out = {} if out is None else out
    for o in objs:
        for m in o.data.materials:
            if m is None or m in out:
                continue
            nt = m.node_tree
            bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
            mo = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")

            def src(ident):
                s = next(i for i in bsdf.inputs if i.identifier == ident)
                return s.links[0].from_socket if s.is_linked else None, s

            col, col_s = src("Base Color")
            alp, alp_s = src("Alpha")
            nor, _ = src("Normal")
            transp = nt.nodes.new("ShaderNodeBsdfTransparent")
            em_a = nt.nodes.new("ShaderNodeEmission")
            if col is not None:
                nt.links.new(col, em_a.inputs[0])
            else:
                em_a.inputs[0].default_value = col_s.default_value
            mix_a = nt.nodes.new("ShaderNodeMixShader")
            mix_n = nt.nodes.new("ShaderNodeMixShader")
            for mix in (mix_a, mix_n):
                if alp is not None:
                    nt.links.new(alp, mix.inputs[0])
                else:
                    mix.inputs[0].default_value = alp_s.default_value
                nt.links.new(transp.outputs[0], mix.inputs[1])
            nt.links.new(em_a.outputs[0], mix_a.inputs[2])
            if nor is None:
                geo = nt.nodes.new("ShaderNodeNewGeometry")
                nor = geo.outputs["Normal"]
            vt = nt.nodes.new("ShaderNodeVectorTransform")
            vt.vector_type = "NORMAL"
            vt.convert_from = "WORLD"
            vt.convert_to = "CAMERA"
            nt.links.new(nor, vt.inputs[0])
            ma = nt.nodes.new("ShaderNodeVectorMath")
            ma.operation = "MULTIPLY_ADD"
            nt.links.new(vt.outputs[0], ma.inputs[0])
            ma.inputs[1].default_value = (0.5, 0.5, 0.5)
            ma.inputs[2].default_value = (0.5, 0.5, 0.5)
            em_n = nt.nodes.new("ShaderNodeEmission")
            nt.links.new(ma.outputs[0], em_n.inputs[0])
            nt.links.new(em_n.outputs[0], mix_n.inputs[2])
            out[m] = (mo, mix_a, mix_n)
    return out


def set_pass(mats, which):
    for m, (mo, mix_a, mix_n) in mats.items():
        nt = m.node_tree
        nt.links.new((mix_a if which == "albedo" else mix_n).outputs[0], mo.inputs["Surface"])


def render_exr(path, w, h):
    sc = bpy.context.scene
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path, check_existing=False)
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]  # top row first
    bpy.data.images.remove(img)
    return px


def view_frame(pts, view, aspect, ground):
    """Camera axes and the framed rectangle of the points for a view.
    view: ("side", azimuth deg) or ("top",). Returns dict with right, up, fwd (toward camera),
    center (3D), w, h (world size of the frame)."""
    if view[0] == "top":
        right = np.array([1.0, 0.0, 0.0])
        up = np.array([0.0, 1.0, 0.0])
        fwd = np.array([0.0, 0.0, 1.0])
    else:
        a = math.radians(view[1])
        fwd = np.array([math.sin(a), -math.cos(a), 0.0])  # camera sits at -Y for azimuth 0
        right = np.array([math.cos(a), math.sin(a), 0.0])
        up = np.array([0.0, 0.0, 1.0])
    pr = pts @ right
    pu = pts @ up
    pf = pts @ fwd
    r0, r1 = float(pr.min()), float(pr.max())
    u0, u1 = float(pu.min()), float(pu.max())
    if view[0] != "top" and ground is not None:
        u0 = ground
    pad = 0.02 * max(r1 - r0, u1 - u0)
    r0 -= pad
    r1 += pad
    u1 += pad
    if view[0] == "top":
        u0 -= pad
    w, h = r1 - r0, u1 - u0
    if w / h > aspect:
        nh = w / aspect
        if view[0] == "top":
            u0 -= (nh - h) * 0.5
        u1 = u0 + nh
        h = nh
    else:
        nw = h * aspect
        rc = (r0 + r1) * 0.5
        r0, r1 = rc - nw * 0.5, rc + nw * 0.5
        w = nw
    fc = float((pf.min() + pf.max()) * 0.5)
    center = right * (r0 + r1) * 0.5 + up * (u0 + u1) * 0.5 + fwd * fc
    return {"right": right, "up": up, "fwd": fwd, "center": center, "w": w, "h": h,
            "depth": float(pf.max() - pf.min()) + 1.0}


def render_view(cam, mats, objs, view, wpx, hpx, tag, ground):
    pts = world_verts(objs)
    f = view_frame(pts, view, wpx / hpx, ground)
    cam.data.ortho_scale = max(f["w"], f["h"])
    cam.data.clip_start = 0.01
    cam.data.clip_end = f["depth"] * 4 + 10
    pos = f["center"] + f["fwd"] * (f["depth"] + 2.0)
    cam.location = Vector(pos.tolist())
    # Camera looks along -Z local: local Z = fwd, local Y = up, local X = right.
    from mathutils import Matrix
    m = Matrix((f["right"].tolist(), f["up"].tolist(), f["fwd"].tolist())).transposed()
    cam.rotation_euler = m.to_euler()
    W, H = wpx * SUPERSAMPLE, hpx * SUPERSAMPLE
    set_pass(mats, "albedo")
    a = render_exr(os.path.join(WORK, "r", tag + "_a.exr"), W, H)
    set_pass(mats, "normal")
    n = render_exr(os.path.join(WORK, "r", tag + "_n.exr"), W, H)
    # Down-sample (box) to the cell.
    def down(x):
        return x.reshape(hpx, SUPERSAMPLE, wpx, SUPERSAMPLE, 4).mean(axis=(1, 3))
    a = down(a)
    n = down(n)
    alpha = a[..., 3:4]
    safe = np.maximum(alpha, 1e-4)
    col = np.where(alpha > 1e-4, a[..., :3] / safe, 0.0)
    nor = np.where(alpha > 1e-4, n[..., :3] / safe, 0.5)
    nv = nor * 2.0 - 1.0
    nv[..., 2] = np.abs(nv[..., 2])  # back faces of leaves: toward the card front
    nv /= np.maximum(np.linalg.norm(nv, axis=-1, keepdims=True), 1e-4)
    return {"col": col, "alpha": alpha[..., 0], "nor": nv, "frame": f}


# --- atlas -------------------------------------------------------------------------------------

def dilate(rgb, alpha, iters=24):
    """Fills the RGB of the transparent texels with the mean of their filled neighbours."""
    rgb = rgb.copy()
    known = alpha > 0.35
    for _ in range(iters):
        if known.all():
            break
        acc = np.zeros_like(rgb)
        cnt = np.zeros(alpha.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
            k = np.roll(np.roll(known, dy, 0), dx, 1)
            v = np.roll(np.roll(rgb, dy, 0), dx, 1)
            acc += v * k[..., None]
            cnt += k
        new = (~known) & (cnt > 0)
        rgb[new] = acc[new] / cnt[new][:, None]
        known = known | new
    if not known.all() and known.any():
        rgb[~known] = rgb[known].mean(axis=0)
    return rgb


def grade(rgb_srgb, alpha, g):
    """Value gain, saturation scale and hue shift (sRGB in, sRGB out) of the opaque texels."""
    flat = rgb_srgb.reshape(-1, 3)
    out = np.empty_like(flat)
    mx = flat.max(axis=1)
    mn = flat.min(axis=1)
    v = mx
    s = np.where(mx > 1e-5, (mx - mn) / np.maximum(mx, 1e-5), 0.0)
    # hue
    rc = (mx - flat[:, 0]) / np.maximum(mx - mn, 1e-5)
    gc = (mx - flat[:, 1]) / np.maximum(mx - mn, 1e-5)
    bc = (mx - flat[:, 2]) / np.maximum(mx - mn, 1e-5)
    h = np.where(flat[:, 0] == mx, bc - gc, np.where(flat[:, 1] == mx, 2.0 + rc - bc, 4.0 + gc - rc))
    h = (h / 6.0) % 1.0
    h = (h + g.get("hue_shift", 0.0)) % 1.0
    # Dry pinkish/red blades and reddish bark of the scans read as straw / yellowish wood, never
    # pink or red: hues below the warm floor go to it (D-125: nothing violet or pink; D-101/D-119:
    # far from the enemy red and the damage color).
    floor = g.get("warm_floor", WARM_FLOOR)
    h = np.where((h < floor) | (h > 0.75), floor, h)
    s = np.clip(s * g.get("sat", 1.0), 0, SAT_CAP)
    v = v * g.get("gain", 1.0)
    k = g.get("contrast", 1.0)
    if k != 1.0:
        vm = g.get("v_mean", float(v.mean()))
        v = vm + (v - vm) * k
    v = np.clip(v, V_FLOOR, 1)
    # Browns (bark, wood, dry blades) stay grayish: below WARM_GRAY_HUE the saturation is capped so the
    # GPU/JPEG compression can not push them toward the enemy red (D-101 reads s >= 0.15 as a hue).
    s = np.where(h < WARM_GRAY_HUE, np.minimum(s, np.where(v < 0.35, WARM_GRAY_SAT * 0.5, WARM_GRAY_SAT)), s)
    # Near-black texels carry no hue: desaturated (no saturated black-green specks).
    s = s * np.clip((v - 0.02) / 0.12, 0.0, 1.0)
    i = np.floor(h * 6.0).astype(int) % 6
    f = h * 6.0 - np.floor(h * 6.0)
    p = v * (1 - s)
    q = v * (1 - s * f)
    t = v * (1 - s * (1 - f))
    for k, (r_, g_, b_) in enumerate(((v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q))):
        sel = i == k
        out[sel, 0] = r_[sel]
        out[sel, 1] = g_[sel]
        out[sel, 2] = b_[sel]
    return out.reshape(rgb_srgb.shape)


class Atlas:
    def __init__(self, rows=GRID):
        self.H = rows * CELL
        self.col = np.zeros((self.H, ATLAS, 3), dtype=np.float32)
        self.alpha = np.zeros((self.H, ATLAS), dtype=np.float32)
        self.nor = np.zeros((self.H, ATLAS, 3), dtype=np.float32)
        self.nor[..., 2] = 1.0

    def put(self, cell, r):
        """cell = (col, row, wcells, hcells); r = render_view result. Returns UV rect (u0, v0, u1, v1)
        with v up (glTF/Blender UV: v = 0 at the bottom of the image)."""
        c, rw, wc, hc = cell
        x0, y0 = c * CELL, rw * CELL
        h, w = r["alpha"].shape
        self.col[y0:y0 + h, x0:x0 + w] = r["col"]
        self.alpha[y0:y0 + h, x0:x0 + w] = r["alpha"]
        self.nor[y0:y0 + h, x0:x0 + w] = r["nor"]
        inset = 0.5 / min(ATLAS, self.H)
        return (x0 / ATLAS + inset, 1.0 - (y0 + h) / self.H + inset, (x0 + w) / ATLAS - inset, 1.0 - y0 / self.H - inset)

    def put_opaque(self, cell, rgb_srgb, nor):
        c, rw, wc, hc = cell
        # Opaque photo strip: a transparent gutter on its left keeps it out of the cut-out card
        # next to it at the far mip levels.
        x0, y0 = c * CELL + BARK_GUTTER, rw * CELL
        h, w = rgb_srgb.shape[:2]
        self.col[y0:y0 + h, x0:x0 + w] = lin(rgb_srgb)
        self.alpha[y0:y0 + h, x0:x0 + w] = 1.0
        self.nor[y0:y0 + h, x0:x0 + w] = nor
        inset = 0.5 / min(ATLAS, self.H)
        return (x0 / ATLAS + inset, 1.0 - (y0 + h) / self.H + inset, (x0 + w) / ATLAS - inset, 1.0 - y0 / self.H - inset)

    def save(self, name, g):
        s0 = dilate(srgb(self.col), self.alpha)
        lo, hi = g.get("alpha_ramp", (0.12, 0.6))
        a = self.alpha
        for _ in range(g.get("alpha_grow", 0)):
            # 3x3 max: thin blades and stems keep a solid core when cut and mip-mapped.
            m = a.copy()
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                m = np.maximum(m, np.roll(np.roll(a, dy, 0), dx, 1))
            a = m
        a = np.clip((a - lo) / (hi - lo), 0.0, 1.0)
        op = a > 0.35
        # Grade toward the target luma / saturation of the kind (a few fixed-point steps).
        gain, sat = 1.0, 1.0
        s = s0
        for _ in range(4):
            # Every texel (the filled transparent ones too: they show in the mip levels). Photo
            # contrast of the value kept after darkening (the light/shadow of the leaves reads at 20 m).
            vm = float(s0[op].max(axis=1).mean()) * gain if op.any() else 0.5
            s = grade(s0, None, {"gain": gain, "sat": sat, "warm_floor": g.get("warm_floor", WARM_FLOOR),
                                 "contrast": g.get("contrast", 1.0), "v_mean": vm})
            st = color_stats(s, a)
            gain *= g["luma"] / max(st["luma"], 1e-3)
            if st["s"] > g["sat_max"]:
                sat *= g["sat_max"] / st["s"]
        n = dilate(self.nor * 0.5 + 0.5, a)
        stats = color_stats(s, a)
        stats["gain"] = round(gain, 3)
        stats["sat_scale"] = round(sat, 3)
        col_path = os.path.join(WORK, "tex", name + "_albedo.png")
        nor_path = os.path.join(WORK, "tex", name + "_normal.png")
        write_png(col_path, np.dstack([s, a]), alpha=True)
        write_png(nor_path, np.dstack([n, np.ones_like(a)]), alpha=False)
        return col_path, nor_path, stats


def color_stats(s, a):
    op = a >= 0.5
    c = s[op].mean(axis=0) if op.any() else np.zeros(3)
    l = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    h, sat, v = colorsys.rgb_to_hsv(*c.tolist())
    k = max(1, a.shape[1] // 128)
    a8 = a[::k, ::k]
    lum = 0.2126 * s[..., 0] + 0.7152 * s[..., 1] + 0.0722 * s[..., 2]
    return {"mean": [round(float(x), 3) for x in c], "luma": round(float(l), 3), "h": round(h, 3), "s": round(sat, 3),
            "clear": round(float((a8 < 0.1).mean()), 3), "solid": round(float((a8 > 0.9).mean()), 3),
            "std": round(float(lum[::k, ::k][a8 >= 0.5].std()) if (a8 >= 0.5).any() else 0.0, 3)}


def write_png(path, rgba, alpha):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=alpha)
    img.pixels[:] = np.clip(rgba[::-1], 0, 1).astype(np.float32).ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def load_rgb(path, size):
    img = bpy.data.images.load(path, check_existing=False)
    img.scale(size[0], size[1])
    px = np.array(img.pixels[:], dtype=np.float32).reshape(size[1], size[0], 4)[::-1]
    bpy.data.images.remove(img)
    return px[..., :3]


# --- card meshes -------------------------------------------------------------------------------

class MeshBuilder:
    def __init__(self):
        self.verts = []
        self.faces = []
        self.uvs = []

    def quad(self, corners, uv):
        """corners: bottom-left, bottom-right, top-right, top-left (3D); uv rect (u0, v0, u1, v1)."""
        b = len(self.verts)
        self.verts += [tuple(map(float, c)) for c in corners]
        self.faces.append((b, b + 1, b + 2, b + 3))
        u0, v0, u1, v1 = uv
        self.uvs += [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]

    def tris(self):
        return 2 * len(self.faces)

    def object(self, name, mat):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        uvl = me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            for li in poly.loop_indices:
                uvl.data[li].uv = self.uvs[me.loops[li].vertex_index]
        me.materials.append(mat)
        me.update()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def card_corners(frame, origin, scale, yaw, offset, stretch=1.0, at=None, tilt=0.0):
    """Corners of the card of `frame` (render frame in the source space, relative to `origin`),
    scaled, turned `yaw` deg about Z and moved by `offset`. `at`: height of a top card."""
    r, u, c = frame["right"], frame["up"], frame["center"] - origin
    hw, hh = frame["w"] * 0.5, frame["h"] * 0.5
    if at is not None:
        c = np.array([c[0], c[1], at])
    else:
        c = np.array([c[0], c[1], c[2]])
    cs = [c - r * hw - u * hh, c + r * hw - u * hh, c + r * hw + u * hh, c - r * hw + u * hh]
    if tilt and at is None:
        # Side card leaned back about its bottom edge (a fan): from the high game camera it shows a
        # face instead of a dark edge-on line.
        t = math.radians(tilt)
        lift = np.array(frame["fwd"]) * (2 * hh * math.sin(t)) - u * (2 * hh * (1.0 - math.cos(t)))
        cs[2] = cs[2] + lift
        cs[3] = cs[3] + lift
    ya = math.radians(yaw)
    cy, sy = math.cos(ya), math.sin(ya)
    out = []
    for p in cs:
        p = np.array([p[0] * scale, p[1] * scale, p[2] * scale * stretch])
        out.append(np.array([p[0] * cy - p[1] * sy + offset[0], p[0] * sy + p[1] * cy + offset[1], p[2]]))
    return out


def card_material(name, col_path, nor_path, cutout):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = not cutout
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = bpy.data.images.load(col_path, check_existing=True)
    nt.links.new(ti.outputs["Color"], next(i for i in bsdf.inputs if i.identifier == "Base Color"))
    if cutout:
        nt.links.new(ti.outputs["Alpha"], next(i for i in bsdf.inputs if i.identifier == "Alpha"))
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = bpy.data.images.load(nor_path, check_existing=True)
    tn.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], next(i for i in bsdf.inputs if i.identifier == "Normal"))
    next(i for i in bsdf.inputs if i.identifier == "Roughness").default_value = ROUGHNESS
    next(i for i in bsdf.inputs if i.identifier == "Metallic").default_value = 0.0
    return m


def export_glb(name, cutout):
    path = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True,
                              export_animations=False, export_tangents=True, export_vertex_color="NONE",
                              use_selection=False, export_cameras=False, export_lights=False,
                              export_image_format="AUTO")
    patch_glb(path, cutout)
    return path


def patch_glb(path, cutout):
    """Material flags of the exported glb: alpha MASK (scissor) + double sided for cards, OPAQUE and
    single sided otherwise; matte (no metal/roughness texture: factors only), no emission."""
    data = open(path, "rb").read()
    magic, ver, _ = struct.unpack_from("<III", data, 0)
    jlen, jtype = struct.unpack_from("<II", data, 12)
    js = json.loads(data[20:20 + jlen].decode("utf-8"))
    rest = data[20 + jlen:]
    for m in js.get("materials", []):
        pbr = m.setdefault("pbrMetallicRoughness", {})
        pbr.pop("metallicRoughnessTexture", None)
        pbr["metallicFactor"] = 0.0
        pbr["roughnessFactor"] = ROUGHNESS
        pbr["baseColorFactor"] = [1.0, 1.0, 1.0, 1.0]
        m.pop("emissiveTexture", None)
        m.pop("emissiveFactor", None)
        m.pop("occlusionTexture", None)
        if cutout:
            m["alphaMode"] = "MASK"
            m["alphaCutoff"] = ALPHA_CUTOFF
            m["doubleSided"] = True
        else:
            m["alphaMode"] = "OPAQUE"
            m.pop("alphaCutoff", None)
            m["doubleSided"] = False
    jb = json.dumps(js, separators=(",", ":")).encode("utf-8")
    jb += b" " * ((4 - len(jb) % 4) % 4)
    total = 12 + 8 + len(jb) + len(rest)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", magic, ver, total))
        f.write(struct.pack("<II", len(jb), jtype))
        f.write(jb)
        f.write(rest)


# --- builders ----------------------------------------------------------------------------------

def variant_objects(objs, suffix):
    if suffix == "":
        return objs
    out = [o for o in objs if o.name.replace("_LOD0", "").endswith("_" + suffix)]
    if not out:
        raise RuntimeError("variante '%s' nao encontrada em %s" % (suffix, [o.name for o in objs]))
    return out


_LEAF_MATS = {}


def leaf_material(set_id):
    """Principled material of an ambientCG leaf set (color, opacity as alpha, OpenGL normal)."""
    if set_id in _LEAF_MATS:
        return _LEAF_MATS[set_id]
    d = os.path.join(ROOT, LEAF_VENDOR, set_id)
    m = bpy.data.materials.new("leaf_" + set_id)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(kind, data):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.join(d, "%s_2K-JPG_%s.jpg" % (set_id, kind)), check_existing=True)
        if data:
            t.image.colorspace_settings.name = "Non-Color"
        return t
    nt.links.new(tex("Color", False).outputs["Color"], next(i for i in bsdf.inputs if i.identifier == "Base Color"))
    nt.links.new(tex("Opacity", True).outputs["Color"], next(i for i in bsdf.inputs if i.identifier == "Alpha"))
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("NormalGL", True).outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], next(i for i in bsdf.inputs if i.identifier == "Normal"))
    _LEAF_MATS[set_id] = m
    return m


def leaf_cluster(spec):
    """One object of `n` leaf quads of an ambientCG set, deterministic (seed): in an ellipsoid shell
    (center, radii) or a cone ("cone": (radius, z0, z1)), facing mostly outward, leaf size `size`
    (source meters), random roll."""
    rng = random.Random(spec.get("seed", 1))
    verts, faces, uvs = [], [], []
    n = spec["n"]
    size = spec["size"]
    for i in range(n):
        if "cone" in spec:
            r0, z0, z1 = spec["cone"]
            t = rng.random() ** 0.8
            z = z0 + (z1 - z0) * t
            ang = rng.random() * 2 * math.pi
            rad = r0 * (1.0 - t) * (0.55 + 0.45 * rng.random() ** 0.5)
            c = Vector((math.cos(ang) * rad, math.sin(ang) * rad, z))
            out = Vector((math.cos(ang), math.sin(ang), 0.6)).normalized()
        else:
            cx, cy, cz = spec["center"]
            rx, ry, rz = spec["radii"]
            while True:
                d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
                if 0.05 < d.length <= 1.0:
                    break
            d = d.normalized() * (0.55 + 0.45 * rng.random() ** 0.4)
            c = Vector((cx + d.x * rx, cy + d.y * ry, max(cz + d.z * rz, size * 0.3)))
            out = Vector((d.x / rx, d.y / ry, d.z / rz + 0.4)).normalized()
        nrm = (out + Vector((rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6)))).normalized()
        a = nrm.orthogonal().normalized()
        b = nrm.cross(a).normalized()
        roll = rng.random() * 2 * math.pi
        u = a * math.cos(roll) + b * math.sin(roll)
        v = nrm.cross(u).normalized()
        h = size * (0.7 + 0.6 * rng.random()) * 0.5
        base = len(verts)
        for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            verts.append(tuple(c + u * (su * h) + v * (sv * h)))
        faces.append((base, base + 1, base + 2, base + 3))
        uvs += [(0, 0), (1, 0), (1, 1), (0, 1)]
    me = bpy.data.meshes.new("folhas_" + spec["leaves"])
    me.from_pydata(verts, [], faces)
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            uvl.data[li].uv = uvs[me.loops[li].vertex_index]
    me.materials.append(leaf_material(spec["leaves"]))
    me.update()
    ob = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def tuft(objs, parts):
    """Linked copies of source variants packed into one tuft: (variant, x, y, yaw deg, scale), each
    variant centered on its footprint with its base at z = 0 first; a dict part is an ambientCG
    leaf cluster (leaf_cluster) in the same tuft space."""
    from mathutils import Matrix
    out = []
    for part in parts:
        if isinstance(part, dict):
            out.append(leaf_cluster(part))
            continue
        v, x, y, yaw, s = part
        vo = variant_objects(objs, v)
        pts = world_verts(vo)
        c = Vector(((pts[:, 0].min() + pts[:, 0].max()) * 0.5, (pts[:, 1].min() + pts[:, 1].max()) * 0.5, pts[:, 2].min()))
        m = Matrix.Translation((x, y, 0.0)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(s, 4) @ Matrix.Translation(-c)
        for o in vo:
            d = o.copy()
            bpy.context.scene.collection.objects.link(d)
            d.matrix_world = m @ o.matrix_world
            out.append(d)
    bpy.context.view_layer.update()
    return out


def isolate(objs, keep):
    for o in objs:
        o.hide_render = o not in keep


def build_cards(name, spec):
    reset()
    objs = import_source(spec["src"])
    src_tris = tri_count(objs)
    cam = setup_render()
    mats = bake_materials(objs)
    variants = []
    for v in [m[0] for m in spec["members"]]:
        if v not in variants:
            variants.append(v)
    ncells = len(variants) * (3 if spec["top"] is not None else 2)
    if ncells > GRID * GRID:
        raise RuntimeError(name + ": atlas cheio")
    atlas = Atlas(rows=(ncells + GRID - 1) // GRID)
    cells = [(i % GRID, i // GRID, 1, 1) for i in range(GRID * GRID)]
    ci = 0
    views = {}
    groups = spec.get("groups", {})
    for v in variants:
        vo = tuft(objs, groups[v]) if v in groups else variant_objects(objs, v)
        bake_materials(vo, mats)
        isolate([o for o in bpy.data.objects if o.type == "MESH"], vo)
        pts = world_verts(vo)
        ground = float(pts[:, 2].min())
        origin = np.array([(pts[:, 0].min() + pts[:, 0].max()) * 0.5, (pts[:, 1].min() + pts[:, 1].max()) * 0.5, ground])
        rec = {"origin": origin, "height": float(pts[:, 2].max() - ground)}
        for key, view in (("s0", ("side", 0.0)), ("s90", ("side", 90.0))) + ((("top", ("top",)),) if spec["top"] is not None else ()):
            r = render_view(cam, mats, vo, view, CELL, CELL, "%s_%s_%s" % (name, v or "x", key), ground)
            rec[key] = (r["frame"], atlas.put(cells[ci], r))
            ci += 1
        views[v] = rec
    col_path, nor_path, stats = atlas.save(name, spec["grade"])
    # Mesh in source meters, then scaled to the target height.
    mb = MeshBuilder()
    stretch = spec.get("stretch", 1.0)
    for v, x, y, s, yaw in spec["members"]:
        rec = views[v]
        for key in ("s0", "s90"):
            fr, uv = rec[key]
            mb.quad(card_corners(fr, rec["origin"], s, yaw, (x, y), stretch, tilt=spec.get("tilt", CARD_TILT)), uv)
        if spec["top"] is not None:
            fr, uv = rec["top"]
            mb.quad(card_corners(fr, rec["origin"], s, yaw, (x, y), 1.0, at=rec["height"] * spec["top"] * s * stretch / s), uv)
    return finish_cards(name, spec, mb, col_path, nor_path, stats, src_tris, [spec["src"]])


def leaf_textures(spec):
    """ambientCG leaf sets used by a card model: [{id, source, license, url}]."""
    ids = []
    for parts in spec.get("groups", {}).values():
        for p in parts:
            if isinstance(p, dict) and p["leaves"] not in ids:
                ids.append(p["leaves"])
    for p in spec.get("crown_leaves", []):
        if p["leaves"] not in ids:
            ids.append(p["leaves"])
    return [{"id": i, "source": LEAF_VENDOR + "/" + i, "license": LEAF_LICENSE,
             "url": "https://ambientcg.com/view?id=" + i} for i in ids]


def finish_cards(name, spec, mb, col_path, nor_path, stats, src_tris, sources):
    # Clear the render scene and build the export scene.
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    verts = np.array(mb.verts)
    top = float(verts[:, 2].max())
    k = spec["height"] / top
    mb.verts = [(p[0] * k, p[1] * k, max(p[2] * k, 0.0)) for p in mb.verts]
    mat = card_material(name, col_path, nor_path, True)
    mb.object(name, mat)
    path = export_glb(name, True)
    v = np.array(mb.verts)
    entry = {"name": name, "file": name + ".glb", "kind": spec.get("kind", "arvore"),
             "technique": "tronco_e_copa" if spec.get("kind", "arvore") == "arvore" else "cartas",
             "sources": sources, "authors": sorted({a for s in sources for a in authors(s)}),
             "source_tris": src_tris, "tris": mb.tris(), "surfaces": 1, "height": round(float(v[:, 2].max() - v[:, 2].min()), 3),
             "footprint": [round(float(v[:, 0].max() - v[:, 0].min()), 3), round(float(v[:, 1].max() - v[:, 1].min()), 3)],
             "budget": TRIS_MAX[spec.get("kind", "arvore")], "normal_baked": False, "albedo": stats,
             "textures": leaf_textures(spec)}
    log(name, entry["tris"], "tris", "altura", entry["height"], "cor", stats)
    return entry


def build_tree(name, spec):
    reset()
    objs = import_source(spec["src"])
    src_tris = tri_count(objs)
    cam = setup_render()
    mats = bake_materials(objs)
    atlas = Atlas()
    vo = variant_objects(objs, spec["variant"])
    isolate(objs, vo)
    pts = world_verts(vo)
    ground = float(pts[:, 2].min())
    origin = np.array([(pts[:, 0].min() + pts[:, 0].max()) * 0.5, (pts[:, 1].min() + pts[:, 1].max()) * 0.5, ground])
    height = float(pts[:, 2].max() - ground)
    # Atlas: three tall side cells (cols 0-2, rows 0-1), top (cols 0-1, rows 2-3), bark (col 3, rows 0-3).
    sides = []
    for i, az in enumerate((0.0, 60.0, 120.0)):
        r = render_view(cam, mats, vo, ("side", az), CELL, CELL * 2, "%s_s%d" % (name, i), ground)
        sides.append((r["frame"], atlas.put((i, 0, 1, 2), r)))
    r = render_view(cam, mats, vo, ("top",), CELL * 2, CELL * 2, name + "_top", ground)
    top = (r["frame"], atlas.put((0, 2, 2, 2), r))
    # Needle mass (ambientCG sprigs in a cone inside the crown, around the sapling) in the free
    # cell (col 2, rows 2-3): two more crossed crown cards fill the sparse sapling.
    width = float(max(pts[:, 0].max() - pts[:, 0].min(), pts[:, 1].max() - pts[:, 1].min()))
    mass = []
    for k, cl in enumerate(spec.get("crown_leaves", [])):
        c = dict(cl, cone=(width * cl["cone"][0], ground + height * cl["cone"][1], ground + height * cl["cone"][2]),
                 size=height * cl["size"])
        ob = leaf_cluster(c)
        ob.location = Vector((origin[0], origin[1], 0.0))
        mass.append(ob)
    mass_card = None
    if mass:
        bpy.context.view_layer.update()
        bake_materials(mass, mats)
        isolate([o for o in bpy.data.objects if o.type == "MESH"], mass + vo)
        r = render_view(cam, mats, mass + vo, ("side", 30.0), CELL, CELL * 2, name + "_massa", ground)
        mass_card = (r["frame"], atlas.put((2, 2, 1, 2), r))
    bark_dir = copy_source(spec["bark"])
    bdiff = os.path.join(bark_dir, "%s_diff_2k.jpg" % spec["bark"])
    bnor = os.path.join(bark_dir, "%s_nor_gl_2k.jpg" % spec["bark"])
    bc = load_rgb(bdiff, (CELL - BARK_GUTTER, CELL * 4))
    bn = load_rgb(bnor, (CELL - BARK_GUTTER, CELL * 4)) * 2.0 - 1.0
    # load_rgb gives the stored (sRGB) values of the jpg: color as is, normal as data.
    bark_uv = atlas.put_opaque((3, 0, 1, 4), bc, bn)
    col_path, nor_path, stats = atlas.save(name, spec["grade"])
    mb = MeshBuilder()
    for fr, uv in sides:
        mb.quad(card_corners(fr, origin, 1.0, 0.0, (0, 0)), uv)
    if mass_card is not None:
        fr, uv = mass_card
        for yaw in (0.0, 90.0):
            mb.quad(card_corners(fr, origin, 1.0, yaw, (0, 0)), uv)
    fr, uv = top
    for at, s in ((0.42, 1.0), (0.7, 0.62)):
        c = card_corners(fr, origin, s, 0.0 if at < 0.5 else 40.0, (0, 0), at=height * at / s)
        mb.quad(c, uv)
    # Trunk: six sides, radius and height as fractions of the tree (before scaling to "height").
    rad = spec["trunk"][0] * height * 0.25
    th = spec["trunk"][1] * height
    u0, v0, u1, v1 = bark_uv
    for i in range(6):
        a0 = 2 * math.pi * i / 6
        a1 = 2 * math.pi * (i + 1) / 6
        p0 = (rad * math.cos(a0), rad * math.sin(a0))
        p1 = (rad * math.cos(a1), rad * math.sin(a1))
        r_top = 0.45
        corners = [np.array([p0[0], p0[1], 0.0]), np.array([p1[0], p1[1], 0.0]),
                   np.array([p1[0] * r_top, p1[1] * r_top, th]), np.array([p0[0] * r_top, p0[1] * r_top, th])]
        mb.quad(corners, (u0 + (u1 - u0) * i / 6, v0, u0 + (u1 - u0) * (i + 1) / 6, v1))
    spec = dict(spec, kind="arvore")
    return finish_cards(name, spec, mb, col_path, nor_path, stats, src_tris, [spec["src"], spec["bark"]])


def build_stump(name, spec):
    reset()
    objs = import_source(spec["src"])
    src_tris = tri_count(objs)
    # One high-poly object, transforms applied.
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    hi = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    pts = world_verts([hi])
    s = spec["scale"]
    cx, cy = (pts[:, 0].min() + pts[:, 0].max()) * 0.5, (pts[:, 1].min() + pts[:, 1].max()) * 0.5
    zmin = float(pts[:, 2].min())
    for v in hi.data.vertices:
        v.co = Vector(((v.co.x - cx) * s, (v.co.y - cy) * s, (v.co.z - zmin) * s - 0.04))
    hi.data.update()
    lo = hi.copy()
    lo.data = hi.data.copy()
    lo.name = name
    bpy.context.scene.collection.objects.link(lo)
    tri = lo.modifiers.new("tri", "TRIANGULATE")
    bpy.context.view_layer.objects.active = lo
    bpy.ops.object.select_all(action="DESELECT")
    lo.select_set(True)
    bpy.ops.object.modifier_apply(modifier=tri.name)
    ratio = spec["budget"] * 0.97 / max(tri_count([lo]), 1)
    for _ in range(6):
        test = lo.data.copy()
        dec = lo.modifiers.new("dec", "DECIMATE")
        dec.ratio = ratio
        dec.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=dec.name)
        if tri_count([lo]) <= spec["budget"]:
            bpy.data.meshes.remove(test)
            break
        old = lo.data
        lo.data = test
        bpy.data.meshes.remove(old)
        ratio *= 0.92
    for p in lo.data.polygons:
        p.use_smooth = True
    tris = tri_count([lo])
    # Bake the normal of the original onto the reduced mesh (its UVs are the scan's).
    src_dir = os.path.join(WORK, "src", spec["src"])
    diff = [os.path.join(src_dir, "textures", f) for f in os.listdir(os.path.join(src_dir, "textures")) if "_diff_" in f][0]
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 4
    nimg = bpy.data.images.new(name + "_normal", STUMP_TEX, STUMP_TEX, alpha=False)
    nimg.colorspace_settings.name = "Non-Color"
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    target = nt.nodes.new("ShaderNodeTexImage")
    target.image = nimg
    nt.nodes.active = target
    lo.data.materials.clear()
    lo.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    hi.select_set(True)
    lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    size = float(max(pts.max(axis=0) - pts.min(axis=0))) * s
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = 0.03 * size
    sc.render.bake.max_ray_distance = 0.08 * size
    sc.render.bake.margin = 8
    sc.render.bake.normal_space = "TANGENT"
    bpy.ops.object.bake(type="NORMAL")
    nor_path = os.path.join(WORK, "tex", name + "_normal.png")
    os.makedirs(os.path.dirname(nor_path), exist_ok=True)
    nimg.filepath_raw = nor_path
    nimg.file_format = "PNG"
    nimg.save()
    # Albedo: the photo of the scan (graded copy with the same look as the cards' wood).
    acol = load_rgb(diff, (STUMP_TEX, STUMP_TEX))
    col_path = os.path.join(WORK, "tex", name + "_albedo.png")
    acol = grade(acol, None, {"gain": 0.78, "sat": 0.85, "hue_shift": 0.0})
    write_png(col_path, np.dstack([acol, np.ones(acol.shape[:2])]), alpha=False)
    stats = color_stats(acol, np.ones(acol.shape[:2]))
    bpy.data.objects.remove(hi)
    mat2 = card_material(name, col_path, nor_path, False)
    lo.data.materials.clear()
    lo.data.materials.append(mat2)
    export_glb(name, False)
    v = world_verts([lo])
    entry = {"name": name, "file": name + ".glb", "kind": "toco", "technique": "malha_reduzida",
             "sources": [spec["src"]], "authors": authors(spec["src"]), "source_tris": src_tris, "tris": tris,
             "surfaces": 1, "height": round(float(v[:, 2].max() - v[:, 2].min()), 3),
             "footprint": [round(float(v[:, 0].max() - v[:, 0].min()), 3), round(float(v[:, 1].max() - v[:, 1].min()), 3)],
             "budget": TRIS_MAX["toco"], "normal_baked": True, "albedo": stats}
    log(name, tris, "tris (de", src_tris, ") altura", entry["height"], "cor", stats)
    return entry


# --- main --------------------------------------------------------------------------------------

def credits(entries):
    seen = []
    for e in entries:
        for s in e["sources"]:
            if s not in seen:
                seen.append(s)
    lines = ["# Créditos da vegetação realista (D-152)", "",
             "Modelos e texturas do Poly Haven (https://polyhaven.com), licença **CC0** (domínio público),",
             "já baixados em `art/vendor/polyhaven/`. Os modelos do jogo (`<id>.glb`) são gerados por",
             "`%s`: cartas com a cor e a normal assadas do original, tronco com a casca fotográfica e" % SCRIPT,
             "tocos com a malha reduzida e a normal assada.", "",
             "| Origem | Autores | Link | Licença | Modelos do jogo |", "| --- | --- | --- | --- | --- |"]
    for s in seen:
        used = ", ".join("`%s`" % e["name"] for e in entries if s in e["sources"])
        lines.append("| **%s** | %s | https://polyhaven.com/a/%s | CC0 | %s |" % (title(s), ", ".join(authors(s)), s, used))
    leaves = []
    for e in entries:
        for t in e.get("textures", []):
            if t["id"] not in leaves:
                leaves.append(t["id"])
    if leaves:
        lines += ["", "Folhas fotografadas do **ambientCG** (https://ambientcg.com), licença **CC0 1.0**, já baixadas em",
                  "`%s/`: quads com a cor, a opacidade e a normal das folhas agrupados em volta dos modelos" % LEAF_VENDOR,
                  "do Poly Haven antes de assar as cartas.", "",
                  "| Textura | Link | Licença | Modelos do jogo |", "| --- | --- | --- | --- |"]
        for i in leaves:
            used = ", ".join("`%s`" % e["name"] for e in entries if any(t["id"] == i for t in e.get("textures", [])))
            lines.append("| **%s** | https://ambientcg.com/view?id=%s | CC0 1.0 | %s |" % (i, i, used))
    open(os.path.join(OUT_DIR, "CREDITOS.md"), "w", encoding="utf-8").write("\n".join(lines) + "\n")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    args = ap.parse_args(argv)
    random.seed(152)
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(os.path.join(WORK, "r"), exist_ok=True)
    old = {}
    if os.path.exists(MANIFEST):
        for e in json.load(open(MANIFEST, encoding="utf-8")).get("models", []):
            old[e["name"]] = e
    order = list(TREES) + list(CARDS) + list(STUMPS)
    entries = {}
    for name in order:
        if args.only and name != args.only:
            if name in old:
                entries[name] = old[name]
            continue
        if name in TREES:
            entries[name] = build_tree(name, TREES[name])
        elif name in CARDS:
            entries[name] = build_cards(name, CARDS[name])
        else:
            entries[name] = build_stump(name, STUMPS[name])
    models = [entries[n] for n in order if n in entries]
    man = {"script": SCRIPT, "look": LOOK, "source_dir": VENDOR, "license": LICENSE,
           "blender": bpy.app.version_string, "models": models}
    with open(MANIFEST, "w", encoding="utf-8") as f:
        f.write(json.dumps(man, ensure_ascii=False, indent=1))
    credits(models)
    log("ok:", len(models), "modelos")


main()
