"""D-163: models and symbols of what drops from the monsters (source of truth; edit here, never the .glb).

Builds, with art/blender/lib/kit_d163.py (low-poly parts + Poly Haven CC0 photo textures, matte, no
emission, no neon):
  - the 3 upgrades as the object of their effect (game/assets/itens/): winged boot (velocidade),
    dagger (ataque), hourglass (recarga);
  - the tome book (livro_tomo.glb, one model for the 7 tomes; the cover colour lives in the data);
  - the drop stand (pedestal_quedas.glb), a low stone plinth;
  - the 20 passive items of D-158 phase 3 (game/assets/itens_partida/<id>.glb; bolsa_de_couro reuses
    the Quaternius MegaKit bag already converted by art/blender/loot.py);
  - the 27 symbols (game/assets/simbolos/<id>.png, 128x128, white shape with a dark outline; the game
    tints them with the colour of the data): 7 tomes (velocidade/ataque/recarga shared with the
    upgrades) and the 20 items.
Every model's front faces Godot +Z (the drop shows it to the camera) and its origin is the box centre.
Writes game/assets/itens/drops_manifest.json (source, photos, tris, materials, size).

Run (headless, never a window):
    .\\scripts\\drops.ps1
or  blender -b --factory-startup --python-exit-code 1 -P art/blender/drops.py -- [--only id] [--symbols-only]
"""
import argparse
import json
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "lib"))
import kit_d163 as K  # noqa: E402

ROOT = K.ROOT
ITENS = os.path.join(ROOT, "game", "assets", "itens")
PASSIVAS = os.path.join(ROOT, "game", "assets", "itens_partida")
SIMBOLOS = os.path.join(ROOT, "game", "assets", "simbolos")
MAX_TRIS = {"melhoria": 2500, "tomo": 1200, "pedestal": 600, "item": 1500}
MAX_MATS = {"melhoria": 3, "tomo": 3, "pedestal": 1, "item": 3}

# --- palette of the materials (sRGB) ---------------------------------------------------------
LEATHER = (0.50, 0.33, 0.22)
LEATHER_DARK = (0.30, 0.21, 0.15)
CREAM = (0.86, 0.82, 0.70)
STEEL = (0.70, 0.72, 0.74)
BRONZE = (0.70, 0.52, 0.30)
COPPER = (0.72, 0.45, 0.30)
GOLD = (0.86, 0.68, 0.34)
WOOD = (0.50, 0.36, 0.24)
WOOD_DARK = (0.36, 0.25, 0.17)
GLASS = (0.74, 0.84, 0.86)
SAND = (0.86, 0.74, 0.50)
STONE = (0.60, 0.59, 0.55)
STONE_BLUE = (0.55, 0.60, 0.64)
STRAW = (0.80, 0.70, 0.42)
ROPE = (0.72, 0.62, 0.45)
LEAF = (0.42, 0.58, 0.30)
CORAL = (0.86, 0.48, 0.40)
SHELL = (0.90, 0.78, 0.70)
SEAGLASS = (0.58, 0.78, 0.66)
TEAL = (0.36, 0.60, 0.58)
MIST = (0.78, 0.80, 0.86)
MOON = (0.86, 0.86, 0.80)
TEAR = (0.62, 0.74, 0.86)
RIVER = (0.36, 0.58, 0.70)
TURTLE = (0.42, 0.50, 0.30)
TURTLE_DARK = (0.30, 0.34, 0.22)
SAP = (0.78, 0.52, 0.22)
RED = (0.70, 0.28, 0.24)


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--only", default="")
    p.add_argument("--symbols-only", action="store_true")
    return p.parse_args(argv)


def M(tag, photo, tint, rough=0.8, metal=0.0, strength=0.8):
    return K.material(tag, photo, tint, rough, metal, strength)


# === upgrades (game/assets/itens) ===========================================================

def bota_alada():
    p = K.Part("bota_alada_velocidade")
    leather = M("bota_couro", "brown_leather", LEATHER)
    sole = M("bota_sola", "brown_leather", LEATHER_DARK, strength=0.5)
    wing = M("bota_asa", "mk_cloth", CREAM, strength=0.6)
    p.outline([(-0.18, 0.95), (0.10, 0.95), (0.12, 0.47), (0.22, 0.33), (0.45, 0.26), (0.56, 0.18),
               (0.57, 0.08), (-0.22, 0.08), (-0.25, 0.30), (-0.21, 0.58)], 0.26, leather)
    p.box((0.17, 0.0, 0.04), (0.82, 0.30, 0.08), sole)
    p.box((-0.04, 0.0, 0.93), (0.34, 0.30, 0.08), sole)
    # Wing: three feathers on the outer side of the shaft, sweeping back and up.
    for k, (ang, ln) in enumerate([(150.0, 0.42), (168.0, 0.36), (186.0, 0.30)]):
        a = math.radians(ang)
        cx, cz = -0.16 + math.cos(a) * ln * 0.5, 0.78 - k * 0.11 + math.sin(a) * ln * 0.5 + 0.08
        pts = K.ellipse(0.0, 0.0, ln * 0.5, 0.06, 14)
        xf = K.move(cx, -0.16, cz) @ K.rot_y(-(ang - 180.0) - 22.0)
        p.outline(pts, 0.04, wing, xf=xf)
    return p, "melhoria", 0.95


def adaga():
    p = K.Part("adaga_ataque")
    blade = M("adaga_lamina", "metal_plate_02", STEEL, 0.45, 0.3)
    guard = M("adaga_guarda", "mk_metal", BRONZE, 0.55, 0.3, 0.8)
    grip = M("adaga_cabo", "brown_leather", LEATHER_DARK)
    p.outline([(0.0, 1.02), (0.075, 0.86), (0.085, 0.36), (-0.085, 0.36), (-0.075, 0.86)], 0.035, blade)
    p.box((0.0, 0.0, 0.33), (0.36, 0.07, 0.06), guard)
    p.box((0.18, 0.0, 0.34), (0.05, 0.08, 0.10), guard)
    p.box((-0.18, 0.0, 0.34), (0.05, 0.08, 0.10), guard)
    p.cyl((0.0, 0.0, 0.08), (0.0, 0.0, 0.30), 0.038, grip, 8)
    p.sphere((0.0, 0.0, 0.05), 0.055, guard, 8, 5)
    return p, "melhoria", 0.95


def hourglass(name, glass_t, frame_photo, frame_t, posts=3, sand=None, round_bulbs=False):
    p = K.Part(name)
    frame = M(name + "_moldura", frame_photo, frame_t, 0.7)
    glass = M(name + "_vidro", "marble_rock_02", glass_t, 0.25, 0.0, 0.35)
    for z in (0.0, 0.94):
        p.lathe([(0.0, z), (0.33, z), (0.33, z + 0.06), (0.0, z + 0.06)], frame, 10, smooth=False)
    for k in range(posts):
        a = 2.0 * math.pi * k / posts + math.pi * 0.5
        p.cyl((0.27 * math.cos(a), 0.27 * math.sin(a), 0.06), (0.27 * math.cos(a), 0.27 * math.sin(a), 0.94), 0.028, frame, 6)
    if round_bulbs:
        prof = [(0.0, 0.06), (0.17, 0.09), (0.24, 0.20), (0.22, 0.34), (0.05, 0.50), (0.22, 0.66), (0.24, 0.80),
                (0.17, 0.91), (0.0, 0.94)]
    else:
        prof = [(0.0, 0.06), (0.22, 0.10), (0.24, 0.22), (0.18, 0.38), (0.04, 0.50), (0.18, 0.62), (0.24, 0.78),
                (0.22, 0.90), (0.0, 0.94)]
    p.lathe(prof, glass, 12)
    if sand is not None:
        sm = M(name + "_areia", "coast_sand_rocks_02", sand, 0.9, 0.0, 0.5)
        # The sand of the lower bulb shows through: a low cone in front of the glass.
        p.lathe([(0.0, 0.09), (0.25, 0.10), (0.20, 0.22), (0.0, 0.30)], sm, 10)
    return p


def ampulheta_recarga():
    return hourglass("ampulheta_recarga", GLASS, "mk_wood", WOOD), "melhoria", 0.95


# === tome, stand ==============================================================================

def livro_tomo():
    p = K.Part("livro_tomo")
    cover = M("livro_capa", "brown_leather", (0.62, 0.52, 0.42))
    paper = M("livro_folhas", "rough_linen", CREAM, 0.9, 0.0, 0.5)
    metal = M("livro_cantos", "mk_metal", BRONZE, 0.5, 0.3, 0.8)
    p.box((0.0, -0.055, 0.0), (0.40, 0.03, 0.52), cover)
    p.box((0.0, 0.055, 0.0), (0.40, 0.03, 0.52), cover)
    p.box((-0.195, 0.0, 0.0), (0.03, 0.14, 0.52), cover)
    p.box((0.01, 0.0, 0.0), (0.37, 0.085, 0.49), paper)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((0.17 * sx + 0.01, -0.072, 0.235 * sz), (0.07, 0.008, 0.07), metal)
    p.box((0.02, -0.072, 0.0), (0.12, 0.008, 0.12), metal)
    return p, "tomo", 0.55


def pedestal():
    p = K.Part("pedestal_quedas")
    stone = M("pedestal_pedra", "mk_stone", (0.50, 0.48, 0.44), 0.9, 0.0, 1.0)
    p.lathe([(0.0, 0.0), (0.48, 0.0), (0.48, 0.07), (0.41, 0.10), (0.38, 0.19), (0.44, 0.22), (0.44, 0.28), (0.0, 0.28)],
            stone, 8, smooth=False)
    return p, "pedestal", 0.96


# === the 20 passive items (game/assets/itens_partida) ========================================

def concha_vital():
    p = K.Part("concha_vital")
    shell = M("concha_vital_concha", "marble_rock_02", SHELL, 0.6, 0.0, 0.6)
    ridge = M("concha_vital_sulco", "marble_rock_02", (0.80, 0.64, 0.58), 0.6, 0.0, 0.6)
    heart = M("concha_vital_coracao", "marble_rock_02", RED, 0.4, 0.0, 0.4)
    pts = []
    n = 9
    for i in range(n * 2 + 1):
        a = math.pi * (0.08 + 0.84 * i / (n * 2))
        r = 0.5 if i % 2 == 0 else 0.46
        pts.append((math.cos(a) * r, math.sin(a) * r))
    pts = pts + [(-0.10, -0.02), (-0.18, -0.12), (0.18, -0.12), (0.10, -0.02)]
    p.outline(pts, 0.10, shell)
    for i in range(1, n * 2, 2):
        a = math.pi * (0.08 + 0.84 * i / (n * 2))
        xf = K.rot_y(-(math.degrees(a) - 90.0))
        p.box((0.0, -0.06, 0.27), (0.025, 0.03, 0.40), ridge, xf=xf)
    p.outline(K.heart(0.0, 0.0, 0.10), 0.04, heart, y0=-0.085, xf=K.move(0, 0, 0.06))
    return p


def boot(name, body_t, photo, cuff_t, tall=False):
    p = K.Part(name)
    body = M(name + "_corpo", photo, body_t, 0.9, 0.0, 0.8)
    cuff = M(name + "_borda", "brown_leather", cuff_t)
    top = 1.15 if tall else 0.95
    p.outline([(-0.20, top), (0.08, top), (0.12, 0.47), (0.24, 0.34), (0.48, 0.26), (0.58, 0.16),
               (0.58, 0.06), (-0.22, 0.06), (-0.24, 0.30)], 0.26, body)
    p.box((0.18, 0.0, 0.03), (0.84, 0.30, 0.06), cuff)
    p.box((-0.06, 0.0, top - 0.02), (0.32, 0.30, 0.07), cuff)
    for z in (0.55, 0.72, 0.89):
        if z < top - 0.05:
            p.box((-0.05, -0.135, z), (0.30, 0.02, 0.025), cuff)
    return p


def pedra_de_amolar():
    p = K.Part("pedra_de_amolar")
    stone = M("pedra_de_amolar_pedra", "rock_boulder_dry", STONE_BLUE, 0.9, 0.0, 0.9)
    wood = M("pedra_de_amolar_base", "old_planks_02", WOOD)
    p.lathe([(0.0, -0.45), (0.10, -0.45), (0.13, -0.40), (0.13, 0.40), (0.10, 0.45), (0.0, 0.45)], stone, 8,
            xf=K.move(0, 0, 0.30) @ K.rot_y(90.0) @ K.rot_z(22.5), smooth=False)
    p.box((0.0, 0.0, 0.08), (1.0, 0.36, 0.16), wood)
    p.box((0.0, 0.0, 0.18), (0.94, 0.20, 0.05), wood)
    return p


def seiva_de_salgueiro():
    p = K.Part("seiva_de_salgueiro")
    glass = M("seiva_vidro", "marble_rock_02", SAP, 0.3, 0.0, 0.35)
    cork = M("seiva_rolha", "bark_brown_02", WOOD)
    leaf = M("seiva_folha", "forest_leaves_02", LEAF, 0.8, 0.0, 0.5)
    p.lathe([(0.0, 0.0), (0.20, 0.0), (0.26, 0.10), (0.27, 0.30), (0.20, 0.42), (0.09, 0.50), (0.08, 0.64), (0.0, 0.64)],
            glass, 12)
    p.lathe([(0.0, 0.60), (0.10, 0.60), (0.11, 0.76), (0.0, 0.76)], cork, 8)
    leaf_pts = [(0.0, 0.0), (0.10, 0.08), (0.14, 0.22), (0.08, 0.36), (0.0, 0.42), (-0.06, 0.30), (-0.08, 0.14)]
    p.outline(leaf_pts, 0.03, leaf, xf=K.move(0.12, -0.25, 0.52) @ K.rot_y(-50.0))
    p.outline(leaf_pts, 0.03, leaf, xf=K.move(-0.10, -0.25, 0.52) @ K.rot_y(35.0) @ K.rot_x(0.0))
    return p


def rede_de_pesca():
    p = K.Part("rede_de_pesca")
    rope = M("rede_corda", "rough_linen", ROPE, 0.95, 0.0, 0.8)
    wood = M("rede_aro", "bark_brown_02", WOOD)
    p.torus((0.0, 0.0, 0.0), 0.45, 0.035, wood, 20, 6, xf=K.rot_x(90.0))
    for k in range(-3, 4):
        x = k * 0.12
        h = math.sqrt(max(0.45 ** 2 - x * x, 0.0))
        p.box((x, 0.0, 0.0), (0.018, 0.02, 2.0 * h), rope)
        p.box((0.0, 0.0, x), (2.0 * h, 0.02, 0.018), rope)
    p.cyl((0.0, 0.0, -0.45), (0.0, 0.0, -0.80), 0.03, wood, 6)
    return p


def bolsa_de_couro(path_out):
    """Reuses the MegaKit bag (game/assets/itens/bolsa.glb, converted by art/blender/loot.py)."""
    K.reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ITENS, "bolsa.glb"))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    for o in list(bpy.data.objects):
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
    from mathutils import Matrix, Vector
    vs = [v.co for v in obj.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    obj.data.transform(Matrix.Translation(-(lo + hi) * 0.5))
    k = 0.75 / max(hi - lo)
    obj.data.transform(Matrix.Scale(k, 4))
    bpy.ops.export_scene.gltf(filepath=path_out, export_format="GLB", export_yup=True, export_apply=True,
                              export_animations=False, export_image_format="JPEG", use_selection=True)
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles), len(obj.material_slots), [round(d * k, 3) for d in (hi - lo)]


def olho_de_coral():
    p = K.Part("olho_de_coral")
    coral = M("olho_coral", "marble_rock_02", CORAL, 0.8, 0.0, 0.7)
    white = M("olho_branco", "marble_rock_02", CREAM, 0.4, 0.0, 0.3)
    iris = M("olho_iris", "marble_rock_02", TEAL, 0.3, 0.0, 0.4)
    branches = [((0.0, -0.5), (0.0, 0.0)), ((0.0, -0.2), (-0.30, 0.20)), ((-0.20, 0.05), (-0.40, 0.42)),
                ((0.0, -0.1), (0.32, 0.26)), ((0.22, 0.12), (0.40, 0.45)), ((-0.12, -0.32), (-0.36, -0.12))]
    for (x0, z0), (x1, z1) in branches:
        p.cyl((x0, 0.0, z0), (x1, 0.0, z1), 0.06, coral, 6, r1=0.04)
    p.sphere((0.0, -0.02, 0.12), 0.2, white, 12, 6)
    p.lathe([(0.0, 0.0), (0.11, 0.0), (0.11, 0.03), (0.0, 0.03)], iris, 12, xf=K.move(0.0, -0.19, 0.12) @ K.rot_x(90.0))
    return p


def trevo_do_brejo():
    p = K.Part("trevo_do_brejo")
    leaf = M("trevo_folha", "forest_leaves_02", LEAF, 0.8, 0.0, 0.5)
    stem = M("trevo_caule", "bark_brown_02", (0.40, 0.45, 0.25))
    for a in (90.0, 210.0, 330.0):
        r = math.radians(a)
        xf = K.move(math.cos(r) * 0.20, 0.0, 0.15 + math.sin(r) * 0.20) @ K.rot_y(-(a - 90.0))
        p.outline(K.heart(0.0, 0.0, 0.19), 0.05, leaf, xf=xf @ K.rot_y(180.0))
    p.cyl((0.0, 0.0, 0.10), (0.10, 0.0, -0.45), 0.03, stem, 6)
    return p


def corda_tensa():
    p = K.Part("corda_tensa")
    rope = M("corda_fibra", "rough_linen", ROPE, 0.95, 0.0, 0.9)
    wood = M("corda_estaca", "old_planks_02", WOOD_DARK)
    for k in range(4):
        p.torus((0.0, 0.0, 0.0), 0.30 - k * 0.012, 0.045, rope, 16, 6, xf=K.move(0, -0.06 + k * 0.04, 0) @ K.rot_x(90.0))
    p.cyl((0.0, 0.0, 0.25), (0.0, 0.0, 0.62), 0.035, rope, 6)
    p.box((0.0, 0.0, 0.64), (0.22, 0.10, 0.08), wood)
    return p


def bussola_de_cobre():
    p = K.Part("bussola_de_cobre")
    copper = M("bussola_cobre", "rusty_metal_05", COPPER, 0.5, 0.3, 0.7)
    face = M("bussola_mostrador", "rough_linen", CREAM, 0.8, 0.0, 0.4)
    needle = M("bussola_agulha", "metal_plate_02", RED, 0.5, 0.2, 0.4)
    xf = K.rot_x(90.0)
    p.lathe([(0.0, -0.06), (0.40, -0.06), (0.42, 0.0), (0.40, 0.06), (0.35, 0.06), (0.35, 0.03), (0.0, 0.03)], copper, 16,
            xf=xf, smooth=False)
    p.lathe([(0.0, 0.0), (0.34, 0.0), (0.34, 0.035), (0.0, 0.035)], face, 16, xf=K.move(0, -0.005, 0) @ xf)
    p.torus((0.0, 0.0, 0.46), 0.07, 0.022, copper, 10, 5, xf=None)
    p.outline([(0.0, 0.30), (0.05, 0.0), (0.0, -0.30), (-0.05, 0.0)], 0.02, needle, y0=-0.05, xf=K.rot_y(-30.0))
    return p


def escama_reativa():
    p = K.Part("escama_reativa")
    scale = M("escama_placa", "metal_plate_02", TEAL, 0.5, 0.3, 0.7)
    rim = M("escama_borda", "rusty_metal_05", BRONZE, 0.5, 0.3, 0.6)
    pts = K.ellipse(0.0, 0.10, 0.36, 0.30, 16, 0.0, math.pi) + [(-0.36, 0.0), (-0.30, -0.22), (0.0, -0.45), (0.30, -0.22), (0.36, 0.0)]
    p.outline(pts[::-1], 0.08, scale)
    p.outline(K.ellipse(0.0, 0.10, 0.30, 0.22, 14, 0.15, math.pi - 0.15) +
              K.ellipse(0.0, 0.10, 0.24, 0.16, 14, math.pi - 0.15, 0.15), 0.04, rim, y0=-0.05)
    p.cyl((0.0, -0.05, -0.38), (0.0, -0.05, 0.05), 0.03, rim, 6)
    return p


def ampulheta_de_areia():
    return hourglass("ampulheta_de_areia", (0.82, 0.80, 0.70), "rusty_metal_05", (0.42, 0.38, 0.34), posts=2,
                     sand=SAND, round_bulbs=True)


def seixo_saltitante():
    p = K.Part("seixo_saltitante")
    stone = M("seixo_pedra", "rock_boulder_dry", STONE_BLUE, 0.85, 0.0, 0.9)
    stone2 = M("seixo_pedra_clara", "rock_boulder_dry", (0.70, 0.68, 0.62), 0.85, 0.0, 0.9)
    p.sphere((0.0, 0.0, 0.0), 0.40, stone, 12, 6, scale=(1.0, 0.45, 0.62))
    p.sphere((0.30, -0.02, 0.36), 0.16, stone2, 10, 5, scale=(1.0, 0.5, 0.7))
    p.sphere((0.44, -0.02, 0.60), 0.09, stone2, 8, 4, scale=(1.0, 0.5, 0.7))
    return p


def lasca_de_vidro_marinho():
    p = K.Part("lasca_de_vidro_marinho")
    glass = M("lasca_vidro", "marble_rock_02", SEAGLASS, 0.3, 0.0, 0.4)
    glass2 = M("lasca_vidro_claro", "marble_rock_02", (0.74, 0.86, 0.78), 0.3, 0.0, 0.4)
    p.outline([(0.0, 0.50), (0.17, 0.22), (0.22, -0.10), (0.08, -0.48), (-0.14, -0.30), (-0.20, 0.05), (-0.10, 0.30)],
              0.10, glass)
    p.outline([(0.02, 0.36), (0.12, 0.16), (0.10, -0.06), (-0.04, 0.10)], 0.03, glass2, y0=-0.06)
    return p


def veu_de_nevoa():
    p = K.Part("veu_de_nevoa")
    cloth = M("veu_tecido", "rough_linen", MIST, 0.95, 0.0, 0.7)
    ring = M("veu_argola", "metal_plate_02", (0.62, 0.64, 0.66), 0.5, 0.3, 0.5)
    pts = [(-0.10, 0.40), (0.10, 0.40)]
    right = []
    left = []
    for i in range(9):
        t = i / 8.0
        z = 0.40 - t * 0.85
        w = 0.10 + t * 0.26 + 0.03 * math.sin(t * 9.0)
        right.append((w, z))
        left.append((-w - 0.02 * math.sin(t * 7.0), z))
    bottom = [(0.36 - k * 0.09, -0.45 + (0.05 if k % 2 else -0.02)) for k in range(9)]
    pts = [(-0.10, 0.40), (0.10, 0.40)] + right + bottom + left[::-1]
    p.outline(pts, 0.04, cloth)
    p.torus((0.0, 0.0, 0.45), 0.09, 0.025, ring, 12, 5, xf=K.move(0, 0, 0.45) @ K.rot_x(90.0) @ K.move(0, 0, -0.45))
    return p


def casco_de_tartaruga():
    p = K.Part("casco_de_tartaruga")
    shell = M("casco_base", "defense_wall_02", TURTLE_DARK, 0.85, 0.0, 0.7)
    plate = M("casco_placas", "bark_brown_02", TURTLE, 0.8, 0.0, 0.7)
    dome = [(0.0, 0.0), (0.46, 0.0), (0.44, 0.06), (0.38, 0.14), (0.26, 0.21), (0.0, 0.24)]
    p.lathe(dome, shell, 14, xf=K.rot_x(90.0), smooth=True)
    def hexa(cx, cz, r):
        return [(cx + r * math.cos(math.radians(60 * k + 30)), cz + r * math.sin(math.radians(60 * k + 30))) for k in range(6)]
    p.outline(hexa(0.0, 0.0, 0.13), 0.06, plate, y0=-0.24)
    for k in range(6):
        a = math.radians(60 * k)
        p.outline(hexa(math.cos(a) * 0.25, math.sin(a) * 0.25, 0.10), 0.05, plate, y0=-0.17)
    return p


def lagrima_da_lua():
    p = K.Part("lagrima_da_lua")
    moon = M("lagrima_lua", "marble_rock_02", MOON, 0.6, 0.1, 0.5)
    tear = M("lagrima_gota", "marble_rock_02", TEAR, 0.3, 0.0, 0.4)
    outer = K.ellipse(0.0, 0.0, 0.42, 0.42, 20, math.radians(60), math.radians(300))
    inner = K.ellipse(0.16, 0.0, 0.32, 0.34, 16, math.radians(290), math.radians(70))
    p.outline(outer + inner, 0.10, moon, xf=K.move(0, 0, 0.12))
    tpts = [(0.0, 0.16)] + [(0.10 * math.cos(math.radians(x)), -0.10 * math.sin(math.radians(x))) for x in range(-20, 201, 20)]
    p.outline(tpts, 0.08, tear, xf=K.move(0.18, 0, -0.36))
    p.cyl((0.18, 0.0, -0.20), (0.18, 0.0, -0.05), 0.012, moon, 5)
    return p


def tridente_partido():
    p = K.Part("tridente_partido")
    metal = M("tridente_bronze", "rusty_metal_05", BRONZE, 0.5, 0.3, 0.7)
    wood = M("tridente_haste", "old_planks_02", WOOD)
    pts = [(-0.30, 0.10), (-0.30, 0.42), (-0.24, 0.52), (-0.22, 0.20), (-0.04, 0.20), (-0.04, 0.55), (0.0, 0.66),
           (0.04, 0.55), (0.04, 0.20), (0.22, 0.20), (0.24, 0.52), (0.30, 0.42), (0.30, 0.10), (0.06, 0.04),
           (0.06, -0.06), (-0.06, -0.06), (-0.06, 0.04)]
    p.outline(pts, 0.05, metal)
    # Broken shaft: a jagged end.
    p.outline([(-0.045, -0.06), (0.045, -0.06), (0.045, -0.50), (0.02, -0.44), (0.0, -0.58), (-0.02, -0.47),
               (-0.045, -0.53)], 0.07, wood)
    return p


def coracao_do_rio():
    p = K.Part("coracao_do_rio")
    gem = M("coracao_gema", "marble_rock_02", RIVER, 0.3, 0.0, 0.5)
    gold = M("coracao_aro", "metal_plate_02", GOLD, 0.45, 0.4, 0.5)
    p.outline(K.heart(0.0, 0.0, 0.40, 28), 0.16, gem)
    wave = []
    for i in range(13):
        x = -0.34 + i * 0.0567
        wave.append((x, 0.02 + 0.04 * math.sin(i * 1.2)))
    wave2 = [(x, z - 0.05) for x, z in wave[::-1]]
    p.outline(wave + wave2, 0.04, gold, y0=-0.09)
    return p


def concha_dourada():
    p = K.Part("concha_dourada")
    gold = M("concha_dourada_ouro", "metal_plate_02", GOLD, 0.45, 0.4, 0.6)
    lip = M("concha_dourada_boca", "marble_rock_02", SHELL, 0.5, 0.0, 0.5)
    prof = [(0.0, 0.55), (0.05, 0.48), (0.10, 0.40), (0.12, 0.36), (0.17, 0.28), (0.19, 0.24), (0.25, 0.12),
            (0.27, 0.06), (0.30, -0.08), (0.26, -0.22), (0.16, -0.34), (0.06, -0.42), (0.0, -0.44)]
    p.lathe(prof, gold, 12)
    for z, r in ((0.38, 0.115), (0.25, 0.185), (0.08, 0.27)):
        p.torus((0.0, 0.0, z), r, 0.025, gold, 12, 4)
    p.outline(K.ellipse(0.0, 0.0, 0.12, 0.22, 14), 0.06, lip, y0=-0.27, xf=K.move(0.06, 0, -0.08))
    return p


PASSIVES = [
    ("concha_vital", concha_vital),
    ("botas_de_junco", lambda: boot("botas_de_junco", STRAW, "rough_linen", (0.45, 0.36, 0.22), tall=True)),
    ("pedra_de_amolar", pedra_de_amolar),
    ("seiva_de_salgueiro", seiva_de_salgueiro),
    ("rede_de_pesca", rede_de_pesca),
    ("bolsa_de_couro", None),
    ("olho_de_coral", olho_de_coral),
    ("trevo_do_brejo", trevo_do_brejo),
    ("corda_tensa", corda_tensa),
    ("bussola_de_cobre", bussola_de_cobre),
    ("escama_reativa", escama_reativa),
    ("ampulheta_de_areia", ampulheta_de_areia),
    ("seixo_saltitante", seixo_saltitante),
    ("lasca_de_vidro_marinho", lasca_de_vidro_marinho),
    ("veu_de_nevoa", veu_de_nevoa),
    ("casco_de_tartaruga", casco_de_tartaruga),
    ("lagrima_da_lua", lagrima_da_lua),
    ("tridente_partido", tridente_partido),
    ("coracao_do_rio", coracao_do_rio),
    ("concha_dourada", concha_dourada),
]
PASSIVE_SIZE = 0.8

OTHERS = [
    ("bota_alada_velocidade", ITENS, bota_alada),
    ("adaga_ataque", ITENS, adaga),
    ("ampulheta_recarga", ITENS, ampulheta_recarga),
    ("livro_tomo", ITENS, livro_tomo),
    ("pedestal_quedas", ITENS, pedestal),
]


# === symbols (128x128 PNG, white shape with a dark outline) ==================================

S = 256  # drawn at 2x, then averaged down to 128
_g = (np.arange(S) + 0.5) / S * 2.0 - 1.0
GX, GY = np.meshgrid(_g, -_g)  # y up


def poly(pts):
    """Even-odd fill of a polygon [(x, y)] in [-1, 1]^2."""
    inside = np.zeros((S, S), dtype=bool)
    n = len(pts)
    for i in range(n):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % n]
        if y0 == y1:
            continue
        cond = (GY >= min(y0, y1)) & (GY < max(y0, y1))
        xi = x0 + (GY - y0) * (x1 - x0) / (y1 - y0)
        inside ^= cond & (GX < xi)
    return inside


def circ(cx, cy, r):
    return (GX - cx) ** 2 + (GY - cy) ** 2 <= r * r


def ell(cx, cy, rx, ry, ang=0.0):
    c, s = math.cos(ang), math.sin(ang)
    x = (GX - cx) * c + (GY - cy) * s
    y = -(GX - cx) * s + (GY - cy) * c
    return (x / rx) ** 2 + (y / ry) ** 2 <= 1.0


def seg(x0, y0, x1, y1, w):
    dx, dy = x1 - x0, y1 - y0
    t = np.clip(((GX - x0) * dx + (GY - y0) * dy) / (dx * dx + dy * dy), 0.0, 1.0)
    return (GX - x0 - t * dx) ** 2 + (GY - y0 - t * dy) ** 2 <= (w * 0.5) ** 2


def path(pts, w):
    m = np.zeros((S, S), dtype=bool)
    for i in range(len(pts) - 1):
        m |= seg(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], w)
    return m


def ring(cx, cy, r, w):
    d = np.sqrt((GX - cx) ** 2 + (GY - cy) ** 2)
    return np.abs(d - r) <= w * 0.5


def arc_pts(cx, cy, r, a0, a1, n=24):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
            for i in range(n + 1)]


def star(cx, cy, r0, r1, n, rot=90.0):
    return poly([(cx + (r0 if k % 2 == 0 else r1) * math.cos(math.radians(rot + 180.0 * k / n)),
                  cy + (r0 if k % 2 == 0 else r1) * math.sin(math.radians(rot + 180.0 * k / n))) for k in range(2 * n)])


def heart_m(cx, cy, s):
    return poly(K.heart(cx, cy, s, 40))


def sym_velocidade():
    a = poly([(-0.75, 0.6), (-0.35, 0.6), (0.15, 0.0), (-0.35, -0.6), (-0.75, -0.6), (-0.25, 0.0)])
    b = poly([(-0.05, 0.6), (0.35, 0.6), (0.85, 0.0), (0.35, -0.6), (-0.05, -0.6), (0.45, 0.0)])
    return a | b


def sym_ataque():
    blade = poly([(0.0, 0.9), (0.17, 0.6), (0.17, -0.2), (-0.17, -0.2), (-0.17, 0.6)])
    guard = poly([(-0.55, -0.2), (0.55, -0.2), (0.55, -0.36), (-0.55, -0.36)])
    grip = poly([(-0.09, -0.36), (0.09, -0.36), (0.09, -0.72), (-0.09, -0.72)])
    return blade | guard | grip | circ(0.0, -0.8, 0.13)


def sym_recarga():
    top = poly([(-0.55, 0.72), (0.55, 0.72), (0.06, 0.02), (-0.06, 0.02)])
    bot = poly([(-0.55, -0.72), (0.55, -0.72), (0.06, -0.02), (-0.06, -0.02)])
    bars = poly([(-0.7, 0.9), (0.7, 0.9), (0.7, 0.72), (-0.7, 0.72)]) | poly([(-0.7, -0.9), (0.7, -0.9), (0.7, -0.72), (-0.7, -0.72)])
    inner = poly([(-0.36, 0.6), (0.36, 0.6), (0.0, 0.14)])
    return (top & ~inner) | bot | bars


def sym_dano():
    return star(0.0, 0.0, 0.9, 0.42, 8, 90.0) & ~circ(0.0, 0.0, 0.18)


def sym_vida():
    return heart_m(0.0, -0.02, 0.85)


def sym_coleta():
    u = path(arc_pts(0.0, 0.05, 0.5, 180.0, 360.0), 0.3)
    legs = seg(-0.5, 0.05, -0.5, 0.65, 0.3) | seg(0.5, 0.05, 0.5, 0.65, 0.3)
    caps = poly([(-0.68, 0.62), (-0.32, 0.62), (-0.32, 0.85), (-0.68, 0.85)]) | poly([(0.32, 0.62), (0.68, 0.62), (0.68, 0.85), (0.32, 0.85)])
    return u | legs | caps


def sym_experiencia():
    return star(0.0, -0.05, 0.92, 0.38, 5, 90.0)


def sym_concha_vital():
    fan = poly([(0.0, -0.55)] + arc_pts(0.0, -0.55, 1.3, 35.0, 145.0, 30)) & (GY > -0.75)
    grooves = np.zeros((S, S), dtype=bool)
    for a in range(50, 140, 18):
        grooves |= seg(0.0, -0.4, 1.3 * math.cos(math.radians(a)), -0.55 + 1.3 * math.sin(math.radians(a)), 0.07)
    base = poly([(-0.3, -0.55), (0.3, -0.55), (0.2, -0.8), (-0.2, -0.8)])
    return (fan & ~grooves) | base


def sym_botas():
    return poly([(-0.45, 0.85), (0.1, 0.85), (0.12, 0.0), (0.4, -0.25), (0.8, -0.4), (0.82, -0.75), (-0.5, -0.75),
                 (-0.5, -0.2)])


def sym_pedra():
    stone = ell(-0.1, -0.2, 0.75, 0.28, math.radians(20))
    spark = star(0.55, 0.55, 0.38, 0.09, 4, 90.0)
    return stone | spark


def sym_seiva():
    return poly([(0.0, 0.9)] + arc_pts(0.0, -0.25, 0.55, 25.0, -205.0, 30)[::-1]) | circ(0.0, -0.25, 0.55)


def sym_rede():
    m = ring(0.0, 0.0, 0.8, 0.14)
    grid = np.zeros((S, S), dtype=bool)
    for k in (-0.4, 0.0, 0.4):
        grid |= (np.abs(GX - k) < 0.05) | (np.abs(GY - k) < 0.05)
    return m | (grid & circ(0.0, 0.0, 0.8))


def sym_bolsa():
    body = circ(0.0, -0.25, 0.6)
    neck = poly([(-0.22, 0.3), (0.22, 0.3), (0.3, 0.5), (-0.3, 0.5)])
    top = poly([(-0.45, 0.5), (0.45, 0.5), (0.25, 0.8), (-0.25, 0.8)])
    return (body | neck | top) & ~seg(-0.3, 0.3, 0.3, 0.3, 0.06)


def sym_olho():
    eye = ell(0.0, 0.0, 0.9, 0.5)
    return (eye & ~ring(0.0, 0.0, 0.33, 0.12)) | circ(0.0, 0.0, 0.18)


def sym_trevo():
    leaves = circ(0.0, 0.42, 0.32) | circ(-0.38, -0.05, 0.32) | circ(0.38, -0.05, 0.32)
    return leaves | seg(0.0, 0.0, 0.25, -0.9, 0.12) | circ(0.0, 0.1, 0.2)


def sym_corda():
    bow = path(arc_pts(-0.6, 0.0, 1.0, -60.0, 60.0, 30), 0.17)
    string = seg(-0.1, -0.87, -0.1, 0.87, 0.06)
    arrow = seg(-0.1, 0.0, 0.85, 0.0, 0.08) | poly([(0.95, 0.0), (0.7, 0.15), (0.7, -0.15)])
    return bow | string | arrow


def sym_bussola():
    return ring(0.0, 0.0, 0.78, 0.16) | poly([(0.0, 0.62), (0.16, 0.0), (0.0, -0.62), (-0.16, 0.0)])


def sym_escama():
    sh = poly(arc_pts(0.0, 0.2, 0.7, 0.0, 180.0, 24) + [(-0.7, 0.2), (-0.55, -0.35), (0.0, -0.85), (0.55, -0.35), (0.7, 0.2)])
    return sh & ~path(arc_pts(0.0, 0.2, 0.42, 20.0, 160.0, 16), 0.1)


def sym_ampulheta_item():
    glass = poly([(-0.45, 0.65), (0.45, 0.65), (0.05, 0.0), (0.45, -0.65), (-0.45, -0.65), (-0.05, 0.0)])
    posts = (np.abs(GX - 0.7) < 0.07) | (np.abs(GX + 0.7) < 0.07)
    posts &= np.abs(GY) < 0.8
    bars = (np.abs(GY) > 0.65) & (np.abs(GY) < 0.85) & (np.abs(GX) < 0.85)
    return glass | posts | bars


def sym_seixo():
    stone = ell(-0.25, -0.5, 0.55, 0.25)
    arcs = path(arc_pts(0.1, -0.2, 0.35, 160.0, 20.0, 14), 0.09) | path(arc_pts(0.62, 0.1, 0.22, 160.0, 20.0, 12), 0.08)
    return stone | arcs | circ(0.85, 0.12, 0.08)


def sym_lasca():
    return poly([(0.0, 0.9), (0.38, 0.35), (0.48, -0.25), (0.15, -0.9), (-0.35, -0.55), (-0.45, 0.05), (-0.2, 0.55)])


def sym_veu():
    m = np.zeros((S, S), dtype=bool)
    for y0, x0, x1 in ((0.45, -0.75, 0.55), (0.0, -0.55, 0.8), (-0.45, -0.8, 0.45)):
        pts = [(x0 + (x1 - x0) * i / 20.0, y0 + 0.1 * math.sin(i * 0.9)) for i in range(21)]
        m |= path(pts, 0.17)
    return m


def sym_casco():
    def hexa(cx, cy, r):
        return poly([(cx + r * math.cos(math.radians(60 * k + 30)), cy + r * math.sin(math.radians(60 * k + 30))) for k in range(6)])
    return (hexa(0.0, 0.0, 0.9) & ~hexa(0.0, 0.0, 0.72)) | hexa(0.0, 0.0, 0.45)


def sym_lagrima():
    moon = circ(-0.15, 0.1, 0.75) & ~circ(0.15, 0.25, 0.65)
    drop = poly([(0.55, 0.25)] + arc_pts(0.55, -0.45, 0.25, 30.0, -210.0, 16)[::-1]) | circ(0.55, -0.45, 0.25)
    return moon | drop


def sym_tridente():
    prongs = seg(-0.5, 0.2, -0.5, 0.85, 0.13) | seg(0.0, 0.2, 0.0, 0.95, 0.13) | seg(0.5, 0.2, 0.5, 0.85, 0.13)
    bar = path(arc_pts(0.0, 0.55, 0.62, 215.0, 325.0, 12), 0.14)
    shaft = poly([(-0.07, 0.2), (0.07, 0.2), (0.07, -0.55), (0.0, -0.45), (-0.07, -0.62)])
    tips = poly([(-0.5, 0.98), (-0.6, 0.78), (-0.4, 0.78)]) | poly([(0.0, 1.0), (-0.1, 0.85), (0.1, 0.85)]) | poly([(0.5, 0.98), (0.4, 0.78), (0.6, 0.78)])
    return prongs | bar | shaft | tips


def sym_coracao_rio():
    pts = [(-1.0 + i * 0.1, 0.05 + 0.1 * math.sin(i * 0.9)) for i in range(21)]
    return heart_m(0.0, -0.02, 0.88) & ~path(pts, 0.12)


def sym_concha_dourada():
    pts = []
    for i in range(60):
        t = i / 59.0 * 3.3 * math.pi
        r = 0.08 + 0.75 * t / (3.3 * math.pi)
        pts.append((r * math.cos(t), r * math.sin(t)))
    return path(pts, 0.16)


SYMBOLS = {
    "velocidade": sym_velocidade, "ataque": sym_ataque, "recarga": sym_recarga, "dano": sym_dano, "vida": sym_vida,
    "coleta": sym_coleta, "experiencia": sym_experiencia,
    "concha_vital": sym_concha_vital, "botas_de_junco": sym_botas, "pedra_de_amolar": sym_pedra,
    "seiva_de_salgueiro": sym_seiva, "rede_de_pesca": sym_rede, "bolsa_de_couro": sym_bolsa,
    "olho_de_coral": sym_olho, "trevo_do_brejo": sym_trevo, "corda_tensa": sym_corda,
    "bussola_de_cobre": sym_bussola, "escama_reativa": sym_escama, "ampulheta_de_areia": sym_ampulheta_item,
    "seixo_saltitante": sym_seixo, "lasca_de_vidro_marinho": sym_lasca, "veu_de_nevoa": sym_veu,
    "casco_de_tartaruga": sym_casco, "lagrima_da_lua": sym_lagrima, "tridente_partido": sym_tridente,
    "coracao_do_rio": sym_coracao_rio, "concha_dourada": sym_concha_dourada,
}
OUTLINE = 9  # px at 2x


def dilate(m, n):
    out = m.copy()
    for _ in range(n):
        o = out.copy()
        o[1:, :] |= out[:-1, :]
        o[:-1, :] |= out[1:, :]
        o[:, 1:] |= out[:, :-1]
        o[:, :-1] |= out[:, 1:]
        out = o
    return out


def write_symbol(name, fill):
    fill = fill & (np.abs(GX) < 0.93) & (np.abs(GY) < 0.93)
    edge = dilate(fill, OUTLINE)
    rgba = np.zeros((S, S, 4), dtype=np.float32)
    rgba[edge] = (0.10, 0.09, 0.08, 1.0)
    rgba[fill] = (1.0, 1.0, 1.0, 1.0)
    small = rgba.reshape(S // 2, 2, S // 2, 2, 4).mean(axis=(1, 3))
    small = small[::-1]  # Blender images start at the bottom row
    img = bpy.data.images.new("sym_" + name, S // 2, S // 2, alpha=True)
    img.pixels.foreach_set(small.ravel())
    img.filepath_raw = os.path.join(SIMBOLOS, name + ".png")
    img.file_format = "PNG"
    img.save()
    frac = float((small[:, :, 3] >= 0.5).mean())
    return frac


# === main =====================================================================================

def main():
    args = parse()
    os.makedirs(SIMBOLOS, exist_ok=True)
    report = {"script": "art/blender/drops.py", "blender": bpy.app.version_string, "models": [], "symbols": {}}
    errors = []
    K.reset()
    for name, fn in SYMBOLS.items():
        if args.only and args.only != name:
            continue
        frac = write_symbol(name, fn())
        report["symbols"][name] = round(frac, 3)
        print("D163 SIMBOLO", name, round(frac, 3))
        if not 0.14 <= frac <= 0.66:
            errors.append(f"simbolo {name}: fracao opaca {frac:.2f}")
    if not args.symbols_only:
        jobs = [(n, d, fn, None) for n, d, fn in OTHERS] + [(n, PASSIVAS, fn, "item") for n, fn in PASSIVES]
        for name, out_dir, fn, kind in jobs:
            if args.only and args.only != name:
                continue
            path = os.path.join(out_dir, name + ".glb")
            if fn is None:
                tris, mats, dims = bolsa_de_couro(path)
                kind, src = "item", "Fantasy Props MegaKit (Quaternius, CC0): Bag.gltf via assets/itens/bolsa.glb"
            else:
                K.reset()
                K.begin_model()
                res = fn()
                if isinstance(res, tuple):
                    part, kind, size = res
                else:
                    part, size = res, PASSIVE_SIZE
                tris, mats, dims = K.finish(part, size, path)
                src = "script (art/blender/drops.py) + Poly Haven CC0"
                if any(p in K.MEGAKIT for p in K.model_photos()):
                    src += " + Fantasy Props MegaKit textures (Quaternius, CC0)"
            entry = {"name": name, "file": os.path.relpath(path, os.path.join(ROOT, "game", "assets")).replace("\\", "/"),
                     "kind": kind, "source": src, "tris": tris, "materials": mats, "size": dims}
            report["models"].append(entry)
            print("D163 MODELO", json.dumps(entry))
            if tris > MAX_TRIS[kind]:
                errors.append(f"{name}: {tris} tris > {MAX_TRIS[kind]}")
            if mats > MAX_MATS[kind]:
                errors.append(f"{name}: {mats} materiais > {MAX_MATS[kind]}")
    report["photos"] = {p: K.PHOTOS.get(p, K.MEGAKIT[p][2] if p in K.MEGAKIT else p) for p in K.used_photos()}
    if not args.only:
        with open(os.path.join(ITENS, "drops_manifest.json"), "w", encoding="utf-8", newline="\n") as f:
            json.dump(report, f, indent=2, ensure_ascii=False)
            f.write("\n")
    for e in errors:
        print("D163 ERRO:", e)
    if errors:
        sys.exit(1)
    print("D163 OK")


main()
