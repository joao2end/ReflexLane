"""Pontes, vaus e ruinas realistas do mundo aberto (D-153).

Only material already downloaded from Poly Haven (CC0) in art/vendor/polyhaven/: nothing is
downloaded. For each structure of the MODELS table this script builds the mesh (bridges and ruins
are modeled here; the ford stones come from the scanned rocks, cut under the water line and
decimated), exports game/assets/estruturas/<id>.glb and writes
game/assets/estruturas/manifest.json (kind, triangles, height, textures and source files).

- Bridges (ponte_center_<family> / ponte_side_<family>): piece of 2.1 m along local X (the
  crossing) x 5.9 m along Z, deck top at 0.4 m (the generator's DECK_TILE / BRIDGE_WIDTH /
  BRIDGE_DECK_TOP). Wood families: separate planks across the crossing with gaps, beams under them
  along the crossing, posts and two rails on both edges (rail top 0.9 m over the deck: under the
  heroine's eye line). Stone family: paving slabs, a core block and a masonry parapet on both
  edges. UVs are box projected in meters (no stretching), the plank strips aligned with the photo.
- Fords (vau_<scan>): the scanned stones scaled to a stepping stone (top 0.3-0.35 m over the base,
  the rest sunk under the water), ~300 triangles, with the scan's own textures.
- Ruins (ruina_lavrada_*): carved column, broken column, obelisk, wall of loose blocks and a fallen
  block; the material is named "..._stone" so the game draws them with the rock shader of the
  D-151 (Defense Wall 02 dominant in the "ruina" group).

The photos are copied to game/assets/texturas/estruturas/ (imported by Godot with mipmaps, VRAM
compression and the normal as normal map) and the bridge/ford materials are external Godot
materials (game/assets/estruturas/materiais/*.tres) bound through the .glb.import, so the game
shares the textures and the tests know which photo is on each surface. Colors: the photo times
`tint` (sRGB), darkened and desaturated to match the photographic ground (D-149/D-151).

Run (headless, never a window):
    blender -b --factory-startup --python-exit-code 1 -P art/blender/estruturas.py
Afterwards run a headless Godot --import.
"""
import json
import math
import os
import random
import shutil
import sys
import tempfile
import zlib

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
VENDOR = "art/vendor/polyhaven"
OUT_DIR = os.path.join(ROOT, "game", "assets", "estruturas")
MAT_DIR = os.path.join(OUT_DIR, "materiais")
TEX_DIR = os.path.join(ROOT, "game", "assets", "texturas", "estruturas")
RES_OUT = "res://assets/estruturas"
RES_MAT = "res://assets/estruturas/materiais"
RES_TEX = "res://assets/texturas/estruturas"
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
SCRIPT = "art/blender/estruturas.py"
LICENSE = "CC0 (Poly Haven, https://polyhaven.com)"
LOOK = "clareira"
MAX_SURFACES = 3
TRIS = {"ponte": (150, 900), "vau": (120, 400), "ruina": (120, 360)}

# --- bridge fit (world_generator.gd: DECK_TILE, BRIDGE_WIDTH, BRIDGE_DECK_TOP) -----------------
PIECE_LEN = 2.1
DECK_TOP = 0.4
EDGE_Z = 2.86          # center line of the rails / parapets
RAIL_TOP = 0.9         # over the deck (heroine's eye line is 1 m)
PLANK_THICK = 0.06
PLANK_GAP = 0.022
PLANK_HALF_Z = 2.62    # planks across the walk band (5.24 m long)

# Surfaces (Poly Haven photos): name, author, meters per texture repeat, strips per repeat and the
# direction of the planks in the photo ("v": along V, "u": along U), tint (sRGB multiplier).
SURFACES = {
    "old_planks_02": {"name": "Old Planks 02", "author": "Rob Tuytel", "tile": 2.5, "strips": 9, "grain": "v",
                      "tint": (0.843, 0.902, 0.863)},
    "brown_planks_05": {"name": "Brown Planks 05", "author": "Rob Tuytel", "tile": 2.25, "strips": 10, "grain": "u",
                        "tint": (0.534, 0.531, 0.532)},
    "mossy_stone_wall": {"name": "Mossy Stone Wall", "author": "Amal Kumar", "tile": 2.5, "strips": 0, "grain": "",
                         "tint": (0.766, 0.849, 1.0)},
}
SCANS = {
    "stone_01": {"name": "Stone 01", "author": "Dario Barresi", "tint": (0.62, 0.817, 1.0)},
    "namaqualand_stones_01": {"name": "Namaqualand Stones 01", "author": "Greg Zaal", "tint": (0.626, 0.701, 0.808)},
    "rock_07": {"name": "Rock 07", "author": "Jenelle van Heerden", "tint": (0.69, 0.816, 1.0)},
    "rock_09": {"name": "Rock 09", "author": "Jenelle van Heerden", "tint": (0.597, 0.733, 1.0)},
}
DEFENSE = {"id": "defense_wall_02", "name": "Defense Wall 02", "author": "Rob Tuytel"}

# Bridge families: id suffix -> surface of the whole piece.
BRIDGES = {"madeira": "old_planks_02", "tabuas": "brown_planks_05", "pedra": "mossy_stone_wall"}
# Ford stones: id -> (scan, node of the glTF, longest side of the footprint m, top over base m,
# tilt in degrees: the flat-topped scans sit a little askew, like a stone settled in the river bed).
FORDS = {
    "vau_stone_01": ("stone_01", "stone_01", 1.3, 0.32, 0.0),
    "vau_namaqualand_b": ("namaqualand_stones_01", "namaqualand_stones_01_b", 1.35, 0.3, 0.0),
    "vau_namaqualand_e": ("namaqualand_stones_01", "namaqualand_stones_01_e", 1.15, 0.34, 0.0),
    "vau_rock_07": ("rock_07", "rock_07", 1.4, 0.33, 14.0),
    "vau_rock_09": ("rock_09", "rock_09_LOD0", 1.5, 0.28, 16.0),
}
FORD_TRIS = 300
FORD_CUT = -0.22       # the stone under this (local m) is under the water bed: cut away
RUINS = ["ruina_lavrada_coluna", "ruina_lavrada_coluna_quebrada", "ruina_lavrada_obelisco",
         "ruina_lavrada_muro", "ruina_lavrada_bloco"]
RUIN_MATERIAL = "ruina_lavrada_stone"


# === files =======================================================================================

def surface_maps(sid):
    return {"albedo": f"{sid}_diff_2k.jpg", "normal": f"{sid}_nor_gl_2k.jpg", "roughness": f"{sid}_rough_2k.jpg"}


def scan_maps(scan):
    return {"albedo": f"{scan}_diff_1k.jpg", "normal": f"{scan}_nor_gl_1k.jpg", "roughness": f"{scan}_arm_1k.jpg"}


def vendor_file(rel_dir, name):
    """Path (repo relative) of a vendor file: the copies end with '_' so Godot does not import them."""
    for cand in (name + "_", name):
        if os.path.exists(os.path.join(ROOT, rel_dir, cand)):
            return f"{rel_dir}/{cand}"
    raise FileNotFoundError(f"{rel_dir}/{name}")


IMPORT_TEX = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/normal_map={normal}
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
process/fix_alpha_border=true
process/size_limit=0
detect_3d/compress_to=0
"""


def copy_texture(src_rel, dst_name, normal):
    os.makedirs(TEX_DIR, exist_ok=True)
    dst = os.path.join(TEX_DIR, dst_name)
    shutil.copyfile(os.path.join(ROOT, src_rel), dst)
    imp = dst + ".import"
    if not os.path.exists(imp):
        with open(imp, "w", encoding="utf-8", newline="\n") as f:
            f.write(IMPORT_TEX.format(normal=1 if normal else 0))


def copy_textures():
    """Copies the photos (unchanged) and returns {texture id: [vendor files]}."""
    used = {}
    for sid in SURFACES:
        files = []
        for kind, name in surface_maps(sid).items():
            src = vendor_file(f"{VENDOR}/{sid}", name)
            copy_texture(src, name, kind == "normal")
            files.append(src)
        used[sid] = files
    for scan in SCANS:
        files = []
        for kind, name in scan_maps(scan).items():
            src = vendor_file(f"{VENDOR}/models/{scan}/textures", name)
            copy_texture(src, name, kind == "normal")
            files.append(src)
        used[scan] = files
    used[DEFENSE["id"]] = [vendor_file(f"{VENDOR}/{DEFENSE['id']}", f"{DEFENSE['id']}_diff_2k.jpg")]
    return used


def write_credits():
    rows = []
    for sid, s in SURFACES.items():
        rows.append(f"| **{s['name']}** | {s['author']} | https://polyhaven.com/a/{sid} | CC0 | pontes ({'tábuas' if s['strips'] else 'pedra'}) |")
    for scan, s in SCANS.items():
        rows.append(f"| **{s['name']}** | {s['author']} | https://polyhaven.com/a/{scan} | CC0 | pedras dos vaus (modelo escaneado e texturas) |")
    text = (
        "# Créditos das pontes, vaus e ruínas (D-153)\n\n"
        "Todas do Poly Haven (https://polyhaven.com), licença **CC0** (domínio público). Arquivos copiados sem\n"
        "alteração de `art/vendor/polyhaven/` por `art/blender/estruturas.py`: superfícies 2K (`<id>_diff_2k.jpg`,\n"
        "`<id>_nor_gl_2k.jpg`, `<id>_rough_2k.jpg`) e as texturas 1K das pedras escaneadas (`<id>_diff_1k.jpg`,\n"
        "`<id>_nor_gl_1k.jpg`, `<id>_arm_1k.jpg`). As ruínas usam a **Defense Wall 02** (Rob Tuytel,\n"
        "https://polyhaven.com/a/defense_wall_02, CC0) pelo shader das rochas (`texturas/rochas`).\n\n"
        "| Textura / modelo | Autor | Origem | Licença | Onde no jogo |\n| --- | --- | --- | --- | --- |\n"
        + "\n".join(rows) + "\n")
    with open(os.path.join(TEX_DIR, "CREDITOS.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


MAT_TRES = """[gd_resource type="StandardMaterial3D" load_steps=4 format=3]

[ext_resource type="Texture2D" path="{albedo}" id="1_albedo"]
[ext_resource type="Texture2D" path="{normal}" id="2_normal"]
[ext_resource type="Texture2D" path="{rough}" id="3_rough"]

[resource]
resource_name = "{name}"
albedo_color = Color({r}, {g}, {b}, 1)
albedo_texture = ExtResource("1_albedo")
metallic_specular = 0.3
roughness = 1.0
roughness_texture = ExtResource("3_rough")
roughness_texture_channel = {channel}
normal_enabled = true
normal_texture = ExtResource("2_normal")
texture_filter = 5
"""


def write_material(name, maps, tint, channel):
    os.makedirs(MAT_DIR, exist_ok=True)
    text = MAT_TRES.format(albedo=f"{RES_TEX}/{maps['albedo']}", normal=f"{RES_TEX}/{maps['normal']}",
                           rough=f"{RES_TEX}/{maps['roughness']}", name=name,
                           r=tint[0], g=tint[1], b=tint[2], channel=channel)
    with open(os.path.join(MAT_DIR, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    return f"{RES_MAT}/{name}.tres"


def write_glb_import(model_id, external):
    """.glb.import with the external materials ({glTF material name: res path}); Godot fills the rest."""
    path = os.path.join(OUT_DIR, model_id + ".glb.import")
    if external:
        parts = []
        for mname, res in external.items():
            parts.append(f'"{mname}": {{\n"use_external/enabled": true,\n"use_external/path": "{res}"\n}}')
        sub = '_subresources={\n"materials": {\n' + ",\n".join(parts) + "\n}\n}"
    else:
        sub = "_subresources={}"
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            text = f.read()
        i = text.find("_subresources=")
        j = text.find("\ngltf/", i)
        text = text[:i] + sub + (text[j:] if j >= 0 else "\n")
    else:
        text = f'[remap]\n\nimporter="scene"\nimporter_version=1\n\n[params]\n\n{sub}\n'
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


# === mesh building (Godot coordinates: x along the crossing, y up, z across) ======================

def to_b(p):
    """Godot (x, y, z) -> Blender (x, -z, y); the glTF exporter turns it back (+Y up)."""
    return Vector((p[0], -p[2], p[1]))


class Builder:
    def __init__(self, seed):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.rng = random.Random(seed)

    def box(self, lo, hi, mat=0, tile=2.5, grain=None, photo_grain="v", strips=0, jitter=0.0, yaw=0.0,
            smooth=False):
        """Box from lo to hi (Godot coords) with box-projected UVs in meters (`tile` m per repeat).
        `grain`: axis (0 x, 1 y, 2 z) of the piece's length, mapped to the planks of the photo."""
        cx, cy, cz = [(lo[i] + hi[i]) * 0.5 for i in range(3)]
        corners = []
        for k in range(8):
            p = [hi[0] if k & 1 else lo[0], hi[1] if k & 2 else lo[1], hi[2] if k & 4 else lo[2]]
            if jitter > 0.0:
                p = [p[i] + self.rng.uniform(-jitter, jitter) for i in range(3)]
            if yaw != 0.0:
                dx, dz = p[0] - cx, p[2] - cz
                c, s = math.cos(yaw), math.sin(yaw)
                p = [cx + dx * c - dz * s, p[1], cz + dx * s + dz * c]
            corners.append(p)
        faces = [(0, 2, 6, 4), (1, 5, 7, 3), (0, 4, 5, 1), (2, 3, 7, 6), (0, 1, 3, 2), (4, 6, 7, 5)]
        normals = [(-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, -1), (0, 0, 1)]
        verts = [self.bm.verts.new(to_b(c)) for c in corners]
        off = (self.rng.random(), self.rng.random())
        if strips:
            # Each piece starts on a strip boundary of the photo (one board of the photo per plank).
            off = (self.rng.randrange(strips) / strips, self.rng.random())
        for fi, (idx, n) in enumerate(zip(faces, normals)):
            # Godot winding is the mirror of Blender's after the axis swap: build with the Blender
            # normal pointing out (checked below).
            f = self.bm.faces.new([verts[i] for i in idx])
            f.material_index = mat
            f.smooth = smooth
            f.normal_update()
            want = to_b(n)
            if f.normal.dot(want) < 0:
                f.normal_flip()
            axis = [i for i in range(3) if n[i] == 0]
            self._uv_face(f, axis, tile, grain, photo_grain, off)
        return verts

    def _uv_face(self, f, axis, tile, grain, photo_grain, off):
        a, b = axis
        if grain is not None and grain in axis:
            g = grain
            o = b if g == a else a
            # photo planks along V: the grain goes to V; along U: to U.
            a, b = (o, g) if photo_grain == "v" else (g, o)
        for loop in f.loops:
            co = loop.vert.co
            p = (co.x, co.z, -co.y)  # back to Godot coords
            loop[self.uv].uv = (p[a] / tile + off[0], p[b] / tile + off[1])

    def lathe(self, rings, sides, mat=0, tile=2.5, cap_top=True, cap_bottom=True, jitter=0.0, square=False,
              phase=0.0):
        """Solid of revolution around Y: rings = [(y, radius)] bottom to top."""
        loops = []
        for y, r in rings:
            ring = []
            for k in range(sides):
                t = 2.0 * math.pi * (k + phase) / sides
                rr = r
                if square:
                    rr = r / max(abs(math.cos(t)), abs(math.sin(t)))
                jr = rr + (self.rng.uniform(-jitter, jitter) if jitter else 0.0)
                ring.append(self.bm.verts.new(to_b((jr * math.cos(t), y, jr * math.sin(t)))))
            loops.append(ring)
        for i in range(len(loops) - 1):
            for k in range(sides):
                k2 = (k + 1) % sides
                self._face([loops[i][k], loops[i][k2], loops[i + 1][k2], loops[i + 1][k]], mat, tile, outward=True)
        if cap_bottom:
            self._face(list(reversed(loops[0])), mat, tile, want=Vector((0, 0, -1)))
        if cap_top:
            self._face(loops[-1], mat, tile, want=Vector((0, 0, 1)))
        return loops

    def _face(self, verts, mat, tile, outward=False, want=None, smooth=False):
        f = self.bm.faces.new(verts)
        f.material_index = mat
        f.smooth = smooth
        f.normal_update()
        if outward:
            c = f.calc_center_median()
            want = Vector((c.x, c.y, 0.0))
        if want is not None and want.length > 0 and f.normal.dot(want) < 0:
            f.normal_flip()
        n = f.normal
        dom = max(range(3), key=lambda i: abs(n[i]))
        for loop in f.loops:
            co = loop.vert.co
            uv = {0: (co.y, co.z), 1: (co.x, co.z), 2: (co.x, co.y)}[dom]
            loop[self.uv].uv = (uv[0] / tile, uv[1] / tile)
        return f

    def finish(self, name, materials):
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in materials:
            me.materials.append(m)
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def blender_material(name, rgb=(0.5, 0.5, 0.5)):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 1.0
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


# === bridges =====================================================================================

def wood_bridge(model_id, sid, side):
    s = SURFACES[sid]
    b = Builder(zlib.crc32(model_id.encode()))
    tile, strips, pg = s["tile"], s["strips"], s["grain"]
    plank_w = tile / strips
    # Planks across the crossing (grain along Z), separated by a gap, top on the deck.
    n = max(5, round((2.0 + PLANK_GAP) / (plank_w + PLANK_GAP)))
    span = n * plank_w + (n - 1) * PLANK_GAP
    x0 = -span * 0.5
    for i in range(n):
        lo_x = x0 + i * (plank_w + PLANK_GAP)
        top = DECK_TOP - b.rng.uniform(0.0, 0.008)
        half = PLANK_HALF_Z - b.rng.uniform(0.0, 0.08)
        shift = b.rng.uniform(-0.04, 0.04)
        b.box((lo_x, top - PLANK_THICK, -half + shift), (lo_x + plank_w - 0.004, top, half + shift),
              tile=tile, grain=2, photo_grain=pg, strips=strips, yaw=b.rng.uniform(-0.012, 0.012))
    # Beams (stringers) under the planks, along the crossing.
    beam_top = DECK_TOP - PLANK_THICK - 0.012
    for z in (-2.1, -0.7, 0.7, 2.1):
        b.box((-PIECE_LEN * 0.5, beam_top - 0.2, z - 0.09), (PIECE_LEN * 0.5, beam_top, z + 0.09),
              tile=tile, grain=0, photo_grain=pg, strips=strips)
    # Cross beam (cap) on the piles, and the piles down into the water.
    pile_x = -0.78 if side else 0.0
    b.box((pile_x - 0.1, beam_top - 0.42, -2.75), (pile_x + 0.1, beam_top - 0.22, 2.75),
          tile=tile, grain=2, photo_grain=pg, strips=strips)
    for z in (-2.3, 2.3) if not side else (-2.5, -0.9, 0.9, 2.5):
        b.box((pile_x - 0.09, -0.9, z - 0.09), (pile_x + 0.09, beam_top - 0.425, z + 0.09),
              tile=tile, grain=1, photo_grain=pg, strips=strips, jitter=0.01)
    # Rails on both edges: posts (from the edge beam up) and two rails along the crossing.
    rail_top = DECK_TOP + RAIL_TOP
    for sz in (-1.0, 1.0):
        zc = sz * EDGE_Z
        b.box((-PIECE_LEN * 0.5, beam_top - 0.22, zc - 0.07), (PIECE_LEN * 0.5, beam_top - 0.02, zc + 0.07),
              tile=tile, grain=0, photo_grain=pg, strips=strips)  # edge beam
        posts = (-0.86, 0.0) if side else (0.0,)
        for px in posts:
            w = 0.09 if side and px < -0.5 else 0.065
            b.box((px - w, beam_top - 0.0, zc - w), (px + w, rail_top + (0.03 if w > 0.07 else 0.0), zc + w),
                  tile=tile, grain=1, photo_grain=pg, strips=strips, jitter=0.004)
        b.box((-PIECE_LEN * 0.5, rail_top - 0.1, zc - 0.05), (PIECE_LEN * 0.5, rail_top, zc + 0.05),
              tile=tile, grain=0, photo_grain=pg, strips=strips)
        b.box((-PIECE_LEN * 0.5, DECK_TOP + 0.38, zc - 0.035), (PIECE_LEN * 0.5, DECK_TOP + 0.46, zc + 0.035),
              tile=tile, grain=0, photo_grain=pg, strips=strips)
    mat = blender_material(f"ponte_tabuas_{sid.split('_')[0]}", (0.4, 0.33, 0.25))
    return b.finish(model_id, [mat]), [mat.name]


def stone_bridge(model_id, sid, side):
    s = SURFACES[sid]
    b = Builder(zlib.crc32(model_id.encode()))
    tile = s["tile"]
    half_x = PIECE_LEN * 0.5
    # Core of the deck (under the paving).
    b.box((-half_x, -0.35, -2.93), (half_x, DECK_TOP - 0.1, 2.93), tile=tile)
    # Paving slabs: 3 along the crossing x 5 across, small gaps, top on the deck.
    nx, nz = 3, 5
    zs = 2.52
    gap = 0.025
    for i in range(nx):
        for k in range(nz):
            lx = -half_x + i * (PIECE_LEN / nx)
            lz = -zs + k * (2 * zs / nz)
            top = DECK_TOP - b.rng.uniform(0.0, 0.014)
            b.box((lx + gap, DECK_TOP - 0.1, lz + gap), (lx + PIECE_LEN / nx - gap, top, lz + 2 * zs / nz - gap),
                  tile=tile, jitter=0.004)
    # Parapets on both edges: masonry blocks with a coping stone, 0.62 m over the deck.
    for sz in (-1.0, 1.0):
        z_in, z_out = sz * 2.56, sz * 2.93
        zlo, zhi = min(z_in, z_out), max(z_in, z_out)
        nb = 3
        for i in range(nb):
            lx = -half_x + i * (PIECE_LEN / nb)
            b.box((lx + 0.01, DECK_TOP - 0.1, zlo), (lx + PIECE_LEN / nb - 0.01, DECK_TOP + 0.26, zhi),
                  tile=tile, jitter=0.01)
            b.box((lx + 0.015, DECK_TOP + 0.275, zlo + 0.02), (lx + PIECE_LEN / nb - 0.015, DECK_TOP + 0.5, zhi - 0.02),
                  tile=tile, jitter=0.012)
        b.box((-half_x, DECK_TOP + 0.515, zlo - 0.02), (half_x, DECK_TOP + 0.62, zhi + 0.02), tile=tile, jitter=0.008)
        if side:
            # End pillar at the outer end (local -X) and a pier under it.
            b.box((-half_x + 0.02, DECK_TOP - 0.1, zlo - 0.01), (-half_x + 0.5, DECK_TOP + 0.78, zhi + 0.01),
                  tile=tile, jitter=0.01)
    if side:
        b.box((-half_x + 0.05, -1.1, -2.7), (-half_x + 0.75, -0.36, 2.7), tile=tile, jitter=0.02)
    else:
        b.box((-0.3, -1.1, -2.5), (0.3, -0.36, 2.5), tile=tile, jitter=0.02)
    mat = blender_material("ponte_alvenaria", (0.35, 0.33, 0.3))
    return b.finish(model_id, [mat]), [mat.name]


# === ruins =======================================================================================

def ruin_column(model_id, broken):
    b = Builder(zlib.crc32(model_id.encode()))
    b.box((-0.45, 0.0, -0.45), (0.45, 0.16, 0.45), jitter=0.01)                       # plinth
    b.lathe([(0.16, 0.4), (0.22, 0.42), (0.28, 0.36), (0.32, 0.31)], 12, cap_bottom=False, jitter=0.006)
    top = 1.45 if broken else 2.3
    rings = [(0.32, 0.3), (0.32 + (top - 0.32) * 0.33, 0.295), (0.32 + (top - 0.32) * 0.66, 0.285), (top, 0.27)]
    shaft = b.lathe(rings, 12, cap_bottom=False, cap_top=not broken, jitter=0.008)
    if broken:
        # Fracture: the top ring at random heights, a middle ring and a peak, flat shaded facets.
        ring = shaft[-1]
        for v in ring:
            v.co.z += b.rng.uniform(-0.12, 0.16)
        mid = []
        for k in range(6):
            t = 2.0 * math.pi * (k + 0.5) / 6
            mid.append(b.bm.verts.new(to_b((0.15 * math.cos(t), top + b.rng.uniform(-0.05, 0.2), 0.15 * math.sin(t)))))
        peak = b.bm.verts.new(to_b((0.03, top + b.rng.uniform(0.1, 0.22), -0.02)))
        for k in range(12):
            m = mid[(k // 2) % 6]
            f = b._face([ring[k], ring[(k + 1) % 12], m], 0, 2.5, want=Vector((0, 0, 1)))
            f.smooth = False
        for k in range(6):
            f = b._face([mid[k], mid[(k + 1) % 6], ring[(2 * k + 2) % 12]], 0, 2.5, want=Vector((0, 0, 1)))
            f.smooth = False
            f = b._face([mid[k], peak, mid[(k + 1) % 6]], 0, 2.5, want=Vector((0, 0, 1)))
            f.smooth = False
        # A fallen drum of the shaft beside it.
        b.box((0.55, 0.0, -0.25), (1.05, 0.42, 0.2), jitter=0.03, yaw=0.4)
    else:
        b.lathe([(2.3, 0.27), (2.36, 0.33), (2.42, 0.4)], 12, cap_bottom=False, jitter=0.005)
        b.box((-0.43, 2.42, -0.43), (0.43, 2.58, 0.43), jitter=0.012)                  # abacus
    mat = blender_material(RUIN_MATERIAL, (0.45, 0.43, 0.4))
    return b.finish(model_id, [mat])


def ruin_obelisk(model_id):
    b = Builder(zlib.crc32(model_id.encode()))
    b.box((-0.5, 0.0, -0.5), (0.5, 0.28, 0.5), jitter=0.012)
    b.box((-0.38, 0.28, -0.38), (0.38, 0.44, 0.38), jitter=0.008)
    rings = []
    for i in range(7):
        y = 0.44 + i * (2.7 - 0.44) / 6
        rings.append((y, 0.28 - 0.12 * i / 6))
    loops = b.lathe(rings, 4, cap_bottom=False, cap_top=False, jitter=0.006, phase=0.5)
    tip = b.bm.verts.new(to_b((0.0, 3.0, 0.0)))
    last = loops[-1]
    for k in range(4):
        b._face([last[k], last[(k + 1) % 4], tip], 0, 2.5, want=Vector((0, 0, 1)))
    # Chipped stones at the foot.
    b.box((0.55, 0.0, 0.1), (0.85, 0.18, 0.38), jitter=0.03, yaw=0.5)
    b.box((-0.8, 0.0, -0.55), (-0.52, 0.14, -0.3), jitter=0.03, yaw=-0.3)
    # Bevelled corners of the shaft: split each side face in strips (more facets for the light).
    bmesh.ops.subdivide_edges(b.bm, edges=[e for e in b.bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-4
                                           and e.verts[0].co.z > 0.5 and e.verts[0].co.z < 2.69],
                              cuts=1, use_grid_fill=True)
    mat = blender_material(RUIN_MATERIAL, (0.45, 0.43, 0.4))
    return b.finish(model_id, [mat])


def ruin_wall(model_id):
    b = Builder(zlib.crc32(model_id.encode()))
    courses = [(0.0, 0.36, [(-1.0, -0.5), (-0.48, 0.02), (0.04, 0.55), (0.57, 1.0)]),
               (0.375, 0.72, [(-0.98, -0.25), (-0.23, 0.3), (0.32, 0.9)]),
               (0.735, 1.06, [(-0.95, -0.4), (-0.38, 0.2)]),
               (1.075, 1.36, [(-0.9, -0.45)])]
    for y0, y1, blocks in courses:
        for x0, x1 in blocks:
            b.box((x0, y0, -0.25), (x1 - 0.012, y1 - 0.01, 0.25), jitter=0.012)
    # Fallen blocks at the foot of the wall.
    b.box((0.45, 0.0, 0.45), (0.95, 0.3, 0.85), jitter=0.025, yaw=0.35)
    b.box((-0.2, 0.0, -0.85), (0.25, 0.26, -0.45), jitter=0.025, yaw=-0.5)
    mat = blender_material(RUIN_MATERIAL, (0.45, 0.43, 0.4))
    return b.finish(model_id, [mat])


def ruin_block(model_id):
    b = Builder(zlib.crc32(model_id.encode()))
    b.box((-0.55, 0.0, -0.35), (0.55, 0.62, 0.35))
    bmesh.ops.subdivide_edges(b.bm, edges=list(b.bm.edges), cuts=3, use_grid_fill=True)
    rng = b.rng
    for v in b.bm.verts:
        g = Vector((v.co.x, v.co.z, -v.co.y))
        d = rng.uniform(-0.025, 0.025)
        v.co += Vector((d, d * 0.7, d * 0.5))
        # Chipped corner (top, +x +z).
        if g.x > 0.3 and g.y > 0.45 and g.z > 0.15:
            v.co.z -= 0.08
        if v.co.z < 0.0:
            v.co.z = 0.0
    # Tilted: a fallen block.
    for v in b.bm.verts:
        v.co.z += v.co.x * 0.06
    zmin = min(v.co.z for v in b.bm.verts)
    for v in b.bm.verts:
        v.co.z -= zmin
    mat = blender_material(RUIN_MATERIAL, (0.45, 0.43, 0.4))
    return b.finish(model_id, [mat])


# === fords (scanned stones) ======================================================================

_scan_dirs = {}


def scan_dir(scan):
    if scan in _scan_dirs:
        return _scan_dirs[scan]
    tmp = tempfile.mkdtemp(prefix="d153_")
    src = os.path.join(ROOT, VENDOR, "models", scan)
    for f in os.listdir(src):
        if f.endswith("_"):
            shutil.copyfile(os.path.join(src, f), os.path.join(tmp, f[:-1]))
    os.makedirs(os.path.join(tmp, "textures"), exist_ok=True)
    for f in os.listdir(os.path.join(src, "textures")):
        shutil.copyfile(os.path.join(src, "textures", f), os.path.join(tmp, "textures", f.rstrip("_")))
    _scan_dirs[scan] = tmp
    return tmp


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def ford_stone(model_id, scan, node, foot, top, tilt):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(scan_dir(scan), f"{scan}_1k.gltf"))
    new = [o for o in bpy.data.objects if o not in before]
    obj = next(o for o in new if o.name.startswith(node) and o.type == "MESH")
    for o in new:
        if o is not obj:
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = obj.data
    me.transform(Matrix.Rotation(math.radians(tilt), 4, "X"))
    vs = [v.co for v in me.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    s = foot / max(hi.x - lo.x, hi.y - lo.y)
    c = (lo + hi) * 0.5
    for v in me.vertices:
        v.co = Vector(((v.co.x - c.x) * s, (v.co.y - c.y) * s, (v.co.z - hi.z) * s + top))
    # Cut under the water bed (hidden part) before reducing: the triangles go to the visible stone.
    bm = bmesh.new()
    bm.from_mesh(me)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, FORD_CUT), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(me)
    bm.free()
    cur = tri_count(obj)
    mod = obj.modifiers.new("decimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, FORD_TRIS / max(cur, 1))
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    for p in obj.data.polygons:
        p.use_smooth = True
    mname = f"vau_scan_{scan}"
    mat = blender_material(mname, (0.4, 0.38, 0.35))
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.material_index = 0
    obj.name = model_id
    return obj, [mname]


# === export ======================================================================================

def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def export(obj, model_id):
    for o in bpy.context.scene.objects:
        o.select_set(o is obj)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, f"{model_id}.glb"),
        export_format="GLB", export_apply=True, export_yup=True, export_animations=False,
        export_vertex_color="NONE", use_selection=True, export_image_format="NONE",
        export_materials="EXPORT",
    )


def height_of(obj):
    return max(v.co.z for v in obj.data.vertices)


def bmesh_tris(obj):
    return tri_count(obj)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    sources = copy_textures()
    write_credits()
    errors = []
    models = []
    mats = {}
    for fam, sid in BRIDGES.items():
        s = SURFACES[sid]
        mname = "ponte_alvenaria" if sid == "mossy_stone_wall" else f"ponte_tabuas_{sid.split('_')[0]}"
        mats[mname] = write_material(mname, surface_maps(sid), s["tint"], 0)
    for scan, s in SCANS.items():
        mats[f"vau_scan_{scan}"] = write_material(f"vau_scan_{scan}", scan_maps(scan), s["tint"], 1)

    jobs = []
    for fam, sid in BRIDGES.items():
        for part in ("center", "side"):
            jobs.append((f"ponte_{part}_{fam}", "ponte", (fam, sid, part == "side")))
    for fid, spec in FORDS.items():
        jobs.append((fid, "vau", spec))
    for rid in RUINS:
        jobs.append((rid, "ruina", None))

    for model_id, kind, spec in jobs:
        clear_scene()
        if kind == "ponte":
            fam, sid, side = spec
            obj, mnames = (stone_bridge if sid == "mossy_stone_wall" else wood_bridge)(model_id, sid, side)
            textures = [sid]
            src = sources[sid]
        elif kind == "vau":
            scan, node, foot, top, tilt = spec
            obj, mnames = ford_stone(model_id, scan, node, foot, top, tilt)
            textures = [scan]
            src = [vendor_file(f"{VENDOR}/models/{scan}", f"{scan}_1k.gltf"),
                   vendor_file(f"{VENDOR}/models/{scan}", f"{scan}.bin")] + sources[scan]
        else:
            if model_id == "ruina_lavrada_coluna":
                obj = ruin_column(model_id, False)
            elif model_id == "ruina_lavrada_coluna_quebrada":
                obj = ruin_column(model_id, True)
            elif model_id == "ruina_lavrada_obelisco":
                obj = ruin_obelisk(model_id)
            elif model_id == "ruina_lavrada_muro":
                obj = ruin_wall(model_id)
            else:
                obj = ruin_block(model_id)
            mnames = []
            textures = [DEFENSE["id"]]
            src = sources[DEFENSE["id"]]
        # Triangulated count (what Godot bakes).
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        lo, hi = TRIS[kind]
        if tris < lo or tris > hi:
            errors.append(f"{model_id}: {tris} triangulos fora de [{lo}, {hi}]")
        if len(obj.data.materials) > MAX_SURFACES:
            errors.append(f"{model_id}: {len(obj.data.materials)} materiais")
        export(obj, model_id)
        write_glb_import(model_id, {m: mats[m] for m in mnames})
        models.append({"name": model_id, "file": f"{model_id}.glb", "kind": kind, "tris": tris,
                       "height": round(height_of(obj), 3), "textures": textures, "source": src})
        print(f"[estruturas] {model_id}: {kind}, {tris} tris, altura {height_of(obj):.2f}")
    manifest = {"script": SCRIPT, "look": LOOK, "license": LICENSE, "decision": "D-153", "models": models}
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        head = {k: v for k, v in manifest.items() if k != "models"}
        f.write(json.dumps(head, ensure_ascii=False)[:-1] + ', "models": [\n')
        f.write(",\n".join(json.dumps(m, ensure_ascii=False, separators=(",", ":")) for m in models))
        f.write("\n]}\n")
    for e in errors:
        print("[estruturas] ERRO " + e)
    if errors:
        sys.exit(1)


if __name__ == "__main__":
    main()
