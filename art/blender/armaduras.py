"""Armaduras vestidas pela heroina (D-159).

Builds the outfit of each armor of the arsenal (D-116): Traje da Mare, Armadura do Vento, Armadura de
Pedra and Armadura do Relampago. Every piece is modeled here on the heroine's own body
(game/assets/models/heroina.glb, imported in her rest pose): rings of rays are cast from outside
toward the axis of the limb/torso (or toward the center of the head/shoulder for domes) and hit the
outermost surface of the body faces weighted to the piece's bones, so the piece hugs her (outfit,
buckles and hood included) with a small gap and a real thickness. Concave spots are bridged (the
radius never shrinks under its neighbors' average), so a plate does not dip into the body.

Pieces (one glb, one surface and one material each): peito (cuirass), cintura (belt), braco_l/_r
(bracers), coxa_l/_r (thigh wraps), perna_l/_r (greaves), ombro_l/_r (pauldrons), cabeca (hood,
helmet or headband) and capa (short cape). The mesh of each glb is in the heroine's SKELETON space
in her rest pose (the game puts it under a BoneAttachment3D of its bone and undoes the bone's rest
transform: src/core/hero_outfit.gd), so no per-piece fitting number lives in the game.

Materials: Poly Haven photos (CC0, already in art/vendor/polyhaven, 1K diff/nor_gl/rough) copied
to game/assets/armaduras/texturas/ and bound to external Godot materials
(game/assets/armaduras/materiais/*.tres) through each .glb.import, so the pieces of a set share
them (<= 3 per set). Matte (roughness map), no emission, the photo times a tint (sRGB) that keeps
the D-125/D-149 photographic look (no neon). UVs are in meters; the material sets the repeat.

Outputs: game/assets/armaduras/<id>.glb (+ .import), manifest.json, CREDITOS.md (texturas),
game/data/armaduras_vestidas.tres (pieces per armor, bone of each piece, belt emblem position).
Optional --preview <dir>: PNGs of each set on the body (rest pose and the first clip of the glb).

Run (headless, never a window):
    blender -b --factory-startup --python-exit-code 1 -P art/blender/armaduras.py -- [--preview out/armaduras]
Afterwards run a headless Godot --import.
Contract: game/tests/CONTRATO_armadura_vestida_d159.md.
"""
import json
import math
import os
import shutil
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SCRIPT = "art/blender/armaduras.py"
HERO = os.path.join(ROOT, "game", "assets", "models", "heroina.glb")
VENDOR = "art/vendor/polyhaven"
OUT_DIR = os.path.join(ROOT, "game", "assets", "armaduras")
MAT_DIR = os.path.join(OUT_DIR, "materiais")
TEX_DIR = os.path.join(OUT_DIR, "texturas")
DATA = os.path.join(ROOT, "game", "data", "armaduras_vestidas.tres")
RES_OUT = "res://assets/armaduras"
RES_MAT = RES_OUT + "/materiais"
RES_TEX = RES_OUT + "/texturas"
LICENSE = "CC0 (Poly Haven, https://polyhaven.com)"
ORIGIN = "modelado em art/blender/armaduras.py sobre o corpo da heroina; texturas Poly Haven"

# Budget per set (tests/CONTRATO_armadura_vestida_d159.md).
MAX_SET_TRIS = 3000
MAX_SET_SURFACES = 9
MAX_SET_MATERIALS = 3

# --- photos (Poly Haven, CC0) ---------------------------------------------------------------------
TEXTURES = {
    "leather_white": {"name": "Leather White", "author": "Rob Tuytel"},
    "brown_leather": {"name": "Brown Leather", "author": "Rob Tuytel"},
    "rough_linen": {"name": "Rough Linen", "author": "colormass, Rico Cilliers"},
    "metal_plate_02": {"name": "Metal Plate 02", "author": "Rob Tuytel"},
    "rusty_metal_05": {"name": "Rusty Metal 05", "author": "Amal Kumar"},
    "rock_boulder_dry": {"name": "Rock Boulder Dry", "author": "Dimitrios Savva, Rico Cilliers"},
}

# Godot materials: photo, tint (sRGB multiplier), metallic, meters per texture repeat,
# viewport color of the preview.
MATERIALS = {
    "arm_mare_couro": {"tex": "leather_white", "tint": (0.34, 0.60, 0.62), "metallic": 0.0, "tile": 0.32},
    "arm_mare_tecido": {"tex": "rough_linen", "tint": (0.30, 0.50, 0.50), "metallic": 0.0, "tile": 0.22},
    "arm_couro_marrom": {"tex": "brown_leather", "tint": (0.80, 0.95, 1.70), "metallic": 0.0, "tile": 0.40},
    "arm_vento_couro": {"tex": "leather_white", "tint": (1.05, 0.95, 0.78), "metallic": 0.0, "tile": 0.32},
    "arm_vento_tecido": {"tex": "rough_linen", "tint": (1.10, 0.92, 0.68), "metallic": 0.0, "tile": 0.22},
    "arm_pedra_rocha": {"tex": "rock_boulder_dry", "tint": (0.72, 0.73, 0.78), "metallic": 0.0, "tile": 0.70},
    "arm_relampago_aco": {"tex": "metal_plate_02", "tint": (0.78, 0.82, 0.92), "metallic": 0.65, "tile": 0.90},
    "arm_relampago_cobre": {"tex": "rusty_metal_05", "tint": (1.20, 1.0, 1.05), "metallic": 0.55, "tile": 0.45},
}

ARMORS = ["traje_mare", "armadura_vento", "armadura_pedra", "armadura_relampago"]
PREFIX = {"traje_mare": "mare", "armadura_vento": "vento", "armadura_pedra": "pedra",
          "armadura_relampago": "relampago"}

# Bone groups of the ray targets (dominant bone of each face of the body).
ARM_BONES = {"upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"}
TORSO = {"pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "neck_01"}
HEAD = {"Head", "neck_01"}


# === body ========================================================================================

class Body:
    """The heroine in her rest pose: armature, bone points and per-bone-set BVH trees."""

    def __init__(self):
        bpy.ops.import_scene.gltf(filepath=HERO)
        self.arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        self.mesh = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
        for o in list(bpy.data.objects):
            if o.type == "MESH" and o is not self.mesh:
                bpy.data.objects.remove(o, do_unlink=True)
        self.arm.data.pose_position = "REST"
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        ev = self.mesh.evaluated_get(dg)
        me = ev.to_mesh()
        mw = self.mesh.matrix_world
        self.verts = [mw @ v.co for v in me.vertices]
        names = {g.index: g.name for g in self.mesh.vertex_groups}
        src = self.mesh.data
        dom = []
        for v in src.vertices:
            best = max(v.groups, key=lambda g: g.weight) if len(v.groups) else None
            dom.append(names[best.group] if best is not None else "")
        self.polys = []
        for p in me.polygons:
            counts = {}
            for vi in p.vertices:
                counts[dom[vi]] = counts.get(dom[vi], 0) + 1
            self.polys.append((tuple(p.vertices), max(counts, key=counts.get)))
        ev.to_mesh_clear()
        self.trees = {}

    def bone(self, name, tail=False):
        b = self.arm.data.bones[name]
        return self.arm.matrix_world @ (b.tail_local if tail else b.head_local)

    def tree(self, bones):
        key = tuple(sorted(bones))
        if key not in self.trees:
            faces = [f for f, b in self.polys if b in bones]
            self.trees[key] = BVHTree.FromPolygons(self.verts, faces)
        return self.trees[key]


# === shells ======================================================================================

def frame(axis, front=Vector((0.0, -1.0, 0.0))):
    d = axis.normalized()
    u = front - d * front.dot(d)
    if u.length < 1e-4:
        u = Vector((0.0, 0.0, 1.0)) - d * d.z
    u.normalize()
    return d, u, d.cross(u)


def cast(tree, center, direction, reach):
    """Distance from `center` along `direction` of the outermost body surface (None: no hit)."""
    origin = center + direction * reach
    hit = tree.ray_cast(origin, -direction, reach)
    if hit[0] is None:
        return None
    return reach - hit[3]


def fill_and_bridge(r, closed, iters=2, fallback=0.05):
    """Fills misses with the neighbors' mean and bridges concave spots (never shrinks)."""
    rows = len(r)
    cols = len(r[0])
    known = [x for row in r for x in row if x is not None]
    base = sum(known) / len(known) if known else fallback
    for i in range(rows):
        for j in range(cols):
            if r[i][j] is None:
                r[i][j] = base
    for _ in range(iters):
        nr = [row[:] for row in r]
        for i in range(rows):
            for j in range(cols):
                acc = []
                for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    ii, jj = i + di, j + dj
                    if closed:
                        jj %= cols
                    if 0 <= ii < rows and 0 <= jj < cols:
                        acc.append(r[ii][jj])
                avg = sum(acc) / len(acc)
                nr[i][j] = max(r[i][j], 0.5 * (r[i][j] + avg))
        r = nr
    return r


class Shell:
    """Two surfaces (outer/inner) over a grid of directions, with rims on the open borders."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def grid(self, outer, inner, uvs, closed, pole=False):
        bm = self.bm
        rows = len(outer)
        cols = len(outer[0])
        vo = [[bm.verts.new(p) for p in row] for row in outer]
        vi = [[bm.verts.new(p) for p in row] for row in inner]

        def quad(a, b, c, d, ua, ub, uc, ud):
            try:
                f = bm.faces.new((a, b, c, d))
            except ValueError:
                return
            for loop, uv in zip(f.loops, (ua, ub, uc, ud)):
                loop[self.uv].uv = uv

        jmax = cols if closed else cols - 1
        for i in range(rows - 1):
            for j in range(jmax):
                j2 = (j + 1) % cols
                uj2 = uvs[i][j2] if j2 != 0 else (uvs[i][j][0] + (uvs[i][j][0] - uvs[i][j - 1][0]), uvs[i][j][1])
                uj2n = uvs[i + 1][j2] if j2 != 0 else (uvs[i + 1][j][0] + (uvs[i + 1][j][0] - uvs[i + 1][j - 1][0]), uvs[i + 1][j][1])
                if pole and i == 0:
                    a, b, c = vo[0][0], vo[1][j], vo[1][j2]
                    try:
                        f = bm.faces.new((a, c, b))
                        for loop, uv in zip(f.loops, (uvs[0][j], uj2n, uvs[1][j])):
                            loop[self.uv].uv = uv
                    except ValueError:
                        pass
                    a, b, c = vi[0][0], vi[1][j], vi[1][j2]
                    try:
                        f = bm.faces.new((a, b, c))
                        for loop, uv in zip(f.loops, (uvs[0][j], uvs[1][j], uj2n)):
                            loop[self.uv].uv = uv
                    except ValueError:
                        pass
                    continue
                # outer faces point away from the body: (i,j) -> (i,j2) -> (i+1,j2) -> (i+1,j)
                quad(vo[i][j], vo[i + 1][j], vo[i + 1][j2], vo[i][j2],
                     uvs[i][j], uvs[i + 1][j], uj2n, uj2)
                quad(vi[i][j], vi[i][j2], vi[i + 1][j2], vi[i + 1][j],
                     uvs[i][j], uj2, uj2n, uvs[i + 1][j])
        # Rims (thickness) on the open borders.
        def rim(pairs):
            for (a0, b0, ua), (a1, b1, ub) in zip(pairs, pairs[1:]):
                d = 0.012
                quad(a0, b0, b1, a1, ua, (ua[0], ua[1] + d), (ub[0], ub[1] + d), ub)

        last = [(vo[rows - 1][j], vi[rows - 1][j], uvs[rows - 1][j]) for j in range(cols)]
        if closed:
            last.append(last[0])
        rim(last)
        if not pole:
            first = [(vi[0][j], vo[0][j], uvs[0][j]) for j in range(cols)]
            if closed:
                first.append(first[0])
            rim(first)
        if not closed:
            left = [(vi[i][0], vo[i][0], uvs[i][0]) for i in range(rows)]
            right = [(vo[i][cols - 1], vi[i][cols - 1], uvs[i][cols - 1]) for i in range(rows)]
            rim(left)
            rim(right)

    def strip(self, left, right, thick, normal_hint):
        """A thin band between two polylines (both sides + edges), e.g. a crest, a tail."""
        outer_l = left
        outer_r = right
        n = len(left)
        off = []
        for k in range(n):
            a = right[k] - left[k]
            t = (left[min(k + 1, n - 1)] - left[max(k - 1, 0)])
            nn = a.cross(t)
            if nn.length < 1e-6:
                nn = normal_hint.copy()
            nn.normalize()
            if nn.dot(normal_hint) < 0:
                nn = -nn
            off.append(nn * (thick * 0.5))
        lo = [[outer_l[k] + off[k], outer_r[k] + off[k]] for k in range(n)]
        li = [[outer_l[k] - off[k], outer_r[k] - off[k]] for k in range(n)]
        acc = 0.0
        uvs = []
        for k in range(n):
            if k:
                acc += (left[k] - left[k - 1]).length
            w = (right[k] - left[k]).length
            uvs.append([(0.0, acc), (w, acc)])
        self.grid(lo, li, uvs, closed=False)

    def finish(self, name, material, flat=False):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = not flat
        if not flat:
            me.set_sharp_from_angle(angle=math.radians(50.0))
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        me.materials.append(blender_material(material))
        return obj


def tube(body, bones, a, b, segs, rings, offset, thick, *, reach=0.4, arc=None, span=None,
         extra=None, bridge=2, ss=0.45):
    """Shell around the segment a->b. arc=(deg0, deg1) (None = closed; 0 = front, 90 = her left).
    span(theta) -> (t0, t1): stretch of the axis covered at that azimuth. extra(t, theta) -> m added
    to the radius (plates, ridges, flares)."""
    tree = body.tree(bones)
    axis = b - a
    d, u, v = frame(axis)
    closed = arc is None
    th = [2.0 * math.pi * j / segs for j in range(segs)] if closed else \
        [math.radians(arc[0] + (arc[1] - arc[0]) * j / (segs - 1)) for j in range(segs)]
    ts = [[0.0] * segs for _ in range(rings)]
    r = [[None] * segs for _ in range(rings)]
    dth = abs(th[1] - th[0])
    for j, t in enumerate(th):
        t0, t1 = span(t) if span else (0.0, 1.0)
        dt = (t1 - t0) / (rings - 1)
        for i in range(rings):
            tt = t0 + dt * i
            ts[i][j] = tt
            # 3 x 3 rays around the vertex: the thin straps and buckles between two vertices count.
            best = None
            for fa in (-ss, 0.0, ss):
                ang = t + fa * dth
                dirv = u * math.cos(ang) + v * math.sin(ang)
                for fb in (-ss, 0.0, ss):
                    tb = min(t1, max(t0, tt + fb * dt))
                    hit = cast(tree, a + axis * tb, dirv, reach)
                    if hit is not None and (best is None or hit > best):
                        best = hit
            r[i][j] = best
    r = fill_and_bridge(r, closed, bridge)
    outer, inner, uvs = [], [], []
    length = axis.length
    for i in range(rings):
        ro, ri, ru = [], [], []
        mean_r = sum(r[i]) / segs + offset
        for j, t in enumerate(th):
            c = a + axis * ts[i][j]
            dirv = u * math.cos(t) + v * math.sin(t)
            rad = r[i][j] + offset + (extra(ts[i][j], t) if extra else 0.0)
            ri.append(c + dirv * rad)
            ro.append(c + dirv * (rad + thick))
            ru.append((t * mean_r, ts[i][j] * length))
        outer.append(ro)
        inner.append(ri)
        uvs.append(ru)
    return outer, inner, uvs, closed


def dome(body, bones, center, up, front, rings, segs, alpha_max, offset, thick, *, reach=0.35,
         extra=None, bridge=2):
    """Cap around `center` with its pole along `up`; alpha_max(phi) (rad) is the polar angle of the
    border at azimuth phi (0 = `front`). extra(alpha_frac, phi) -> m added to the radius."""
    tree = body.tree(bones)
    d, u, v = frame(up, front)
    phis = [2.0 * math.pi * j / segs for j in range(segs)]
    r = [[None] * segs for _ in range(rings)]
    al = [[0.0] * segs for _ in range(rings)]
    for j, ph in enumerate(phis):
        amax = alpha_max(ph)
        for i in range(rings):
            a = amax * i / (rings - 1)
            al[i][j] = a
            dirv = d * math.cos(a) + (u * math.cos(ph) + v * math.sin(ph)) * math.sin(a)
            r[i][j] = cast(tree, center, dirv, reach)
    # The pole row is one direction: same radius for the whole row.
    r = fill_and_bridge(r, True, bridge)
    pole_r = max(r[0])
    r[0] = [pole_r] * segs
    outer, inner, uvs = [], [], []
    for i in range(rings):
        ro, ri, ru = [], [], []
        for j, ph in enumerate(phis):
            a = al[i][j]
            dirv = d * math.cos(a) + (u * math.cos(ph) + v * math.sin(ph)) * math.sin(a)
            frac = a / max(alpha_max(ph), 1e-4)
            rad = r[i][j] + offset + (extra(frac, ph) if extra else 0.0)
            ri.append(center + dirv * rad)
            ro.append(center + dirv * (rad + thick))
            ru.append((ph * 0.12, a * 0.12))
        outer.append(ro)
        inner.append(ri)
        uvs.append(ru)
    return outer, inner, uvs


# === materials ===================================================================================

def blender_material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        spec = MATERIALS[name]
        mean = TEX_MEAN.get(spec["tex"], (0.5, 0.5, 0.5))
        c = [min(1.0, mean[k] * spec["tint"][k]) for k in range(3)]
        m.diffuse_color = (c[0] ** 2.2, c[1] ** 2.2, c[2] ** 2.2, 1.0)
    return m


TEX_MEAN = {}
DEBUG = "--debug" in sys.argv
# Height (Blender z, m) of the belt emblem: the middle of the belts.
EMBLEM_Z = 1.035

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

MAT_TRES = """[gd_resource type="StandardMaterial3D" load_steps=4 format=3]

[ext_resource type="Texture2D" path="{albedo}" id="1_albedo"]
[ext_resource type="Texture2D" path="{normal}" id="2_normal"]
[ext_resource type="Texture2D" path="{rough}" id="3_rough"]

[resource]
resource_name = "{name}"
albedo_color = Color({r}, {g}, {b}, 1)
albedo_texture = ExtResource("1_albedo")
metallic = {metallic}
metallic_specular = 0.4
roughness = 1.0
roughness_texture = ExtResource("3_rough")
roughness_texture_channel = 0
normal_enabled = true
normal_texture = ExtResource("2_normal")
uv1_scale = Vector3({uv}, {uv}, {uv})
texture_filter = 5
"""


def maps(tex):
    return {"albedo": f"{tex}_diff_1k.jpg", "normal": f"{tex}_nor_gl_1k.jpg", "roughness": f"{tex}_rough_1k.jpg"}


def copy_textures():
    os.makedirs(TEX_DIR, exist_ok=True)
    sources = {}
    for tex in TEXTURES:
        files = []
        for kind, name in maps(tex).items():
            src = os.path.join(ROOT, VENDOR, tex, name)
            dst = os.path.join(TEX_DIR, name)
            shutil.copyfile(src, dst)
            imp = dst + ".import"
            if not os.path.exists(imp):
                with open(imp, "w", encoding="utf-8", newline="\n") as f:
                    f.write(IMPORT_TEX.format(normal=1 if kind == "normal" else 0))
            files.append(f"{VENDOR}/{tex}/{name}")
            if kind == "albedo":
                img = bpy.data.images.load(src)
                img.scale(8, 8)
                px = list(img.pixels)
                n = len(px) // 4
                # Blender gives linear floats for jpg (sRGB colorspace): back to sRGB for the mean.
                lin = [sum(px[k * 4 + c] for k in range(n)) / n for c in range(3)]
                TEX_MEAN[tex] = tuple(x ** (1.0 / 2.2) for x in lin)
                bpy.data.images.remove(img)
        sources[tex] = files
    return sources


def write_materials():
    os.makedirs(MAT_DIR, exist_ok=True)
    out = {}
    for name, spec in MATERIALS.items():
        m = maps(spec["tex"])
        text = MAT_TRES.format(albedo=f"{RES_TEX}/{m['albedo']}", normal=f"{RES_TEX}/{m['normal']}",
                               rough=f"{RES_TEX}/{m['roughness']}", name=name,
                               r=spec["tint"][0], g=spec["tint"][1], b=spec["tint"][2],
                               metallic=spec["metallic"], uv=round(1.0 / spec["tile"], 4))
        with open(os.path.join(MAT_DIR, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        out[name] = f"{RES_MAT}/{name}.tres"
    return out


def write_glb_import(piece_id, external):
    path = os.path.join(OUT_DIR, piece_id + ".glb.import")
    parts = [f'"{m}": {{\n"use_external/enabled": true,\n"use_external/path": "{res}"\n}}'
             for m, res in external.items()]
    sub = '_subresources={\n"materials": {\n' + ",\n".join(parts) + "\n}\n}"
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            text = f.read()
        i = text.find("_subresources=")
        j = text.find("\ngltf/", i)
        text = text[:i] + sub + (text[j:] if j >= 0 else "\n")
    else:
        text = ('[remap]\n\nimporter="scene"\nimporter_version=1\n\n[params]\n\n'
                "meshes/generate_lods=false\nmeshes/create_shadow_meshes=false\n" + sub + "\n")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


# === the four sets ===============================================================================

def side_sign(side):
    return 1.0 if side == "l" else -1.0


def cuirass(body, mat, *, offset, thick, top=1.335, bottom=1.095, armhole=0.11, segs=18, rings=7,
            extra=None, asym=0.0, flat=False):
    a = Vector((0.0, 0.005, bottom))
    b = Vector((0.0, 0.005, top))
    h = top - bottom

    def span(t):
        side = abs(math.sin(t)) ** 3
        dip = armhole * side
        # asym > 0: the top falls toward her right (a sash-like vest of the Vento).
        if asym:
            dip += asym * max(0.0, -math.sin(t))
        return 0.0, max(0.45, 1.0 - dip / h)

    sh = Shell()
    o, i, uv, closed = tube(body, TORSO, a, b, segs, rings, offset, thick, span=span, extra=extra, bridge=1, ss=0.3)
    if DEBUG:
        for k, row in enumerate(o):
            print("RING", mat, k, round(row[0].z, 3), "x", round(min(p.x for p in row), 3), round(max(p.x for p in row), 3),
                  "y", round(min(p.y for p in row), 3), round(max(p.y for p in row), 3))
    sh.grid(o, i, uv, closed)
    return sh.finish("peito", mat, flat)


def belt(body, mat, *, offset, thick, z0=0.985, z1=1.085, segs=18, extra=None):
    a = Vector((0.0, 0.02, z0))
    b = Vector((0.0, 0.02, z1))
    sh = Shell()
    o, i, uv, closed = tube(body, TORSO | {"thigh_l", "thigh_r"}, a, b, segs, 3, offset, thick, extra=extra)
    sh.grid(o, i, uv, closed)
    return sh.finish("cintura", mat)


def limb(body, mat, name, bone, t0, t1, *, offset, thick, segs=10, rings=4, extra=None, arc=None,
         flat=False, bones=None):
    a0 = body.bone(bone)
    a1 = body.bone(bone, tail=True)
    a = a0.lerp(a1, t0)
    b = a0.lerp(a1, t1)
    sh = Shell()
    o, i, uv, closed = tube(body, bones or {bone}, a, b, segs, rings, offset, thick, arc=arc, extra=extra)
    sh.grid(o, i, uv, closed)
    return sh.finish(name, mat, flat)


def pauldron(body, mat, side, *, offset, thick, spread=62.0, lift=0.015, out=0.02, tilt=35.0,
             rings=5, segs=12, extra=None, flat=False, spike=0.0):
    s = side_sign(side)
    joint = body.bone(f"upperarm_{side}")
    center = joint + Vector((s * out, 0.0, lift))
    up = Vector((s * math.sin(math.radians(tilt)), 0.0, math.cos(math.radians(tilt))))
    sh = Shell()
    o, i, uv = dome(body, {f"clavicle_{side}", f"upperarm_{side}", "spine_03"}, center, up,
                    Vector((0.0, -1.0, 0.0)), rings, segs, lambda ph: math.radians(spread), offset, thick,
                    extra=extra)
    sh.grid(o, i, uv, closed=True, pole=True)
    if spike > 0.0:
        # A pointed horn out of the top of the plate (Relampago).
        tip = center + up.normalized() * (max((p - center).length for p in o[0]) + spike)
        base_r = 0.022
        d, u, v = frame(up)
        ring = [o[0][0] + (u * math.cos(k * 2 * math.pi / 6) + v * math.sin(k * 2 * math.pi / 6)) * base_r
                for k in range(6)]
        bm = sh.bm
        vt = bm.verts.new(tip)
        vr = [bm.verts.new(p - up.normalized() * 0.01) for p in ring]
        for k in range(6):
            try:
                f = bm.faces.new((vr[k], vr[(k + 1) % 6], vt))
                for loop, uvv in zip(f.loops, ((0, 0), (0.03, 0), (0.015, spike))):
                    loop[sh.uv].uv = uvv
            except ValueError:
                pass
    return sh.finish(f"ombro_{side}", mat, flat)


def head_center(body):
    h = body.bone("Head")
    return Vector((0.0, h.y + 0.012, h.z + 0.115))


def helmet(body, mat, *, offset, thick, front=1.25, sides=1.62, back=1.95, rings=7, segs=16, extra=None,
           crest=0.0, flat=False, name="cabeca"):
    c = head_center(body)

    def amax(ph):
        # ph = 0 at the front: face opening, lower on the sides and the nape.
        f = (1.0 + math.cos(ph)) * 0.5          # 1 front, 0 back
        sidew = abs(math.sin(ph))
        return front * f * f + back * (1.0 - f) * (1.0 - f) + sides * 2.0 * f * (1.0 - f) * (0.5 + 0.5 * sidew)

    sh = Shell()
    o, i, uv = dome(body, HEAD, c, Vector((0.0, 0.0, 1.0)), Vector((0.0, -1.0, 0.0)), rings, segs, amax,
                    offset, thick, extra=extra)
    sh.grid(o, i, uv, closed=True, pole=True)
    if crest > 0.0:
        # Fin along the sagittal plane, from the brow over the top to the back.
        left, right = [], []
        top_r = max((p - c).length for p in o[0])
        for k in range(9):
            a = math.radians(-55.0 + 125.0 * k / 8)   # -55 front .. +70 back
            dirv = Vector((0.0, math.sin(a), math.cos(a)))
            base = c + dirv * (top_r - 0.01)
            h = crest * math.sin(math.pi * (k + 0.6) / 9.6) ** 0.8
            left.append(base)
            right.append(base + dirv * h + Vector((0.0, 0.25 * h, 0.0)))
        sh.strip(left, right, 0.014, Vector((1.0, 0.0, 0.0)))
    return sh.finish(name, mat, flat)


def hood(body, mat):
    return helmet(body, mat, offset=0.014, thick=0.008, front=1.30, sides=1.95, back=2.35, rings=8, segs=16,
                  extra=lambda f, ph: 0.012 * f * f + 0.01 * max(0.0, -math.cos(ph)) * f)


def headband(body, mat):
    """Cloth band around the forehead with two tails falling behind (Vento)."""
    c = head_center(body)
    a = Vector((0.0, c.y, 1.705))
    b = Vector((0.0, c.y, 1.745))
    sh = Shell()
    o, i, uv, closed = tube(body, HEAD, a, b, 14, 2, 0.006, 0.006)
    sh.grid(o, i, uv, closed)
    # Knot at the back (+Y): two tails, one longer, slanted to her right (asymmetric).
    back = max((p for p in o[0]), key=lambda p: p.y)
    for k, (dx, ln) in enumerate(((0.025, 0.13), (-0.03, 0.19))):
        left, right = [], []
        for s in range(5):
            f = s / 4
            p = back + Vector((dx - 0.03 * f, 0.02 + 0.05 * f, -ln * f + 0.01))
            left.append(p)
            right.append(p + Vector((0.032 - 0.01 * f, 0.0, 0.0)))
        sh.strip(left, right, 0.006, Vector((0.0, 1.0, 0.0)))
    return sh.finish("cabeca", mat)


def cape(body, mat):
    """Short cape behind the back, from the shoulders to the hips (Mare)."""
    tree = body.tree(TORSO | HEAD | {"thigh_l", "thigh_r"})
    rows, cols = 7, 9
    top, bottom = 1.47, 0.90
    outer, inner, uvs = [], [], []
    raw = [[None] * cols for _ in range(rows)]
    pts = []
    for i in range(rows):
        f = i / (rows - 1)
        z = top + (bottom - top) * f
        half = 0.15 + 0.11 * f
        row = []
        for j in range(cols):
            x = -half + 2.0 * half * j / (cols - 1)
            c = Vector((x, -0.05, z))
            raw[i][j] = cast(tree, c, Vector((0.0, 1.0, 0.0)), 0.45)
            row.append((x, z, f))
        pts.append(row)
    raw = fill_and_bridge(raw, False, 2, 0.12)
    # The cloth falls straight: each column never comes back toward the body going down.
    for j in range(cols):
        for i in range(1, rows):
            raw[i][j] = max(raw[i][j], raw[i - 1][j] - 0.03)
    for i in range(rows):
        ro, ri, ru = [], [], []
        for j in range(cols):
            x, z, f = pts[i][j]
            fold = 0.012 * f * math.sin(j * 1.9)
            y = -0.05 + raw[i][j] + 0.035 + 0.06 * f + fold
            ri.append(Vector((x, y, z)))
            ro.append(Vector((x, y + 0.009, z)))
            ru.append((x, (top - z)))
        outer.append(ro)
        inner.append(ri)
        uvs.append(ru)
    # outer = away from her back (+Y): the grid winding expects outer first.
    sh = Shell()
    sh.grid(outer, inner, uvs, closed=False)
    return sh.finish("capa", mat)


def ridges(n, depth):
    """Horizontal lames: a step every 1/n of the height (plate armor)."""
    return lambda t, th: depth * ((t * n) % 1.0)


def build_set(body, armor):
    """[(slot, bone, object)] of the armor's outfit."""
    pieces = []
    if armor == "traje_mare":
        leather, cloth, brown = "arm_mare_couro", "arm_mare_tecido", "arm_couro_marrom"
        pieces.append(("peito", "spine_02", cuirass(body, leather, offset=0.011, thick=0.006,
                                                     extra=lambda t, th: 0.006 * ((t * 5) % 1.0))))
        pieces.append(("cintura", "pelvis", belt(body, brown, offset=0.022, thick=0.01)))
        for s in "lr":
            pieces.append((f"braco_{s}", f"lowerarm_{s}", limb(body, leather, f"braco_{s}", f"lowerarm_{s}", 0.28, 0.86,
                                                                 offset=0.012, thick=0.007)))
            pieces.append((f"perna_{s}", f"calf_{s}", limb(body, leather, f"perna_{s}", f"calf_{s}", 0.26, 0.80,
                                                             offset=0.012, thick=0.007, rings=5,
                                                             extra=lambda t, th: 0.006 * max(0.0, math.cos(th)) ** 4)))
        pieces.append(("cabeca", "Head", hood(body, cloth)))
        pieces.append(("capa", "spine_03", cape(body, cloth)))
    elif armor == "armadura_vento":
        leather, cloth, brown = "arm_vento_couro", "arm_vento_tecido", "arm_couro_marrom"
        pieces.append(("peito", "spine_02", cuirass(body, leather, offset=0.009, thick=0.005, top=1.33, armhole=0.13,
                                                     asym=0.12, segs=16, rings=6)))
        pieces.append(("cintura", "pelvis", belt(body, cloth, offset=0.02, thick=0.008, z0=0.995, z1=1.08,
                                                 extra=lambda t, th: 0.006 * math.sin(th * 3.0) ** 2)))
        pieces.append(("ombro_l", "upperarm_l", pauldron(body, leather, "l", offset=0.016, thick=0.006, spread=58.0,
                                                          extra=lambda f, ph: 0.012 * math.floor(f * 3.0) / 3.0)))
        for s in "lr":
            pieces.append((f"coxa_{s}", f"thigh_{s}", limb(body, cloth, f"coxa_{s}", f"thigh_{s}", 0.30, 0.62,
                                                            offset=0.010, thick=0.006, rings=4,
                                                            extra=lambda t, th: 0.004 * ((t * 4) % 1.0))))
            pieces.append((f"perna_{s}", f"calf_{s}", limb(body, leather, f"perna_{s}", f"calf_{s}", 0.28, 0.74,
                                                             offset=0.011, thick=0.006, rings=4, arc=(-120.0, 120.0))))
        pieces.append(("cabeca", "Head", headband(body, cloth)))
    elif armor == "armadura_pedra":
        stone, brown = "arm_pedra_rocha", "arm_couro_marrom"

        def rough(t, th):
            return 0.006 * math.sin(th * 5.0 + t * 7.0) * math.cos(th * 3.0 - t * 4.0)

        pieces.append(("peito", "spine_02", cuirass(body, stone, offset=0.009, thick=0.009, segs=14, rings=6,
                                                     extra=lambda t, th: 0.5 * rough(t, th) + 0.004 * ((t * 3) % 1.0), flat=True)))
        pieces.append(("cintura", "pelvis", belt(body, brown, offset=0.03, thick=0.014, z0=0.97, z1=1.09)))
        for s in "lr":
            pieces.append((f"ombro_{s}", f"upperarm_{s}", pauldron(body, stone, s, offset=0.035, thick=0.016,
                                                                    spread=72.0, out=0.04, lift=0.02, tilt=45.0,
                                                                    extra=lambda f, ph: 0.02 * f * f + 0.004 * math.sin(ph * 4.0),
                                                                    flat=True)))
            pieces.append((f"braco_{s}", f"lowerarm_{s}", limb(body, brown, f"braco_{s}", f"lowerarm_{s}", 0.25, 0.84,
                                                                 offset=0.016, thick=0.01)))
            pieces.append((f"perna_{s}", f"calf_{s}", limb(body, stone, f"perna_{s}", f"calf_{s}", 0.24, 0.80,
                                                             offset=0.018, thick=0.012, segs=8, rings=4, flat=True,
                                                             extra=lambda t, th: 0.012 * max(0.0, math.cos(th)) ** 2)))
        pieces.append(("cabeca", "Head", helmet(body, stone, offset=0.02, thick=0.014, front=1.22, sides=1.5, back=1.85,
                                                segs=12, rings=6, flat=True,
                                                extra=lambda f, ph: 0.012 * f ** 3 + 0.004 * math.sin(ph * 5.0))))
    else:
        steel, copper = "arm_relampago_aco", "arm_relampago_cobre"
        pieces.append(("peito", "spine_02", cuirass(body, steel, offset=0.011, thick=0.007, segs=18, rings=9,
                                                     extra=ridges(4, 0.009))))
        pieces.append(("cintura", "pelvis", belt(body, copper, offset=0.026, thick=0.012)))
        for s in "lr":
            pieces.append((f"ombro_{s}", f"upperarm_{s}", pauldron(body, steel, s, offset=0.026, thick=0.01,
                                                                    spread=60.0, tilt=40.0, spike=0.07,
                                                                    extra=lambda f, ph: 0.014 * math.floor(f * 3.0) / 3.0)))
            pieces.append((f"braco_{s}", f"lowerarm_{s}", limb(body, copper, f"braco_{s}", f"lowerarm_{s}", 0.26, 0.86,
                                                                 offset=0.013, thick=0.008,
                                                                 extra=lambda t, th: 0.006 * ((t * 3) % 1.0))))
            pieces.append((f"perna_{s}", f"calf_{s}", limb(body, steel, f"perna_{s}", f"calf_{s}", 0.24, 0.82,
                                                             offset=0.015, thick=0.009, rings=6,
                                                             extra=lambda t, th: 0.014 * max(0.0, math.cos(th)) ** 6
                                                             + 0.006 * ((t * 3) % 1.0))))
        pieces.append(("cabeca", "Head", helmet(body, steel, offset=0.018, thick=0.01, crest=0.11,
                                                extra=lambda f, ph: 0.008 * f ** 2)))
    return pieces


# === export ======================================================================================

def to_skeleton_space(obj, body):
    """Mesh in the heroine's skeleton space (the armature object's own offset removed)."""
    obj.data.transform(Matrix.Translation(-body.arm.location))


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def export(obj, piece_id):
    for o in bpy.context.scene.objects:
        o.select_set(o is obj)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, f"{piece_id}.glb"),
        export_format="GLB", export_apply=True, export_yup=True, export_animations=False,
        export_skins=False, export_vertex_color="NONE", use_selection=True, export_image_format="NONE",
        export_materials="EXPORT",
    )


def write_credits():
    rows = [f"| **{t['name']}** | {t['author']} | https://polyhaven.com/a/{tid} | CC0 | {', '.join(sorted(m for m, s in MATERIALS.items() if s['tex'] == tid))} |"
            for tid, t in TEXTURES.items()]
    text = ("# Créditos das armaduras vestidas (D-159)\n\n"
            "Peças modeladas por `art/blender/armaduras.py` sobre o corpo da heroína. Texturas do Poly Haven\n"
            "(https://polyhaven.com), licença **CC0**, 1K (`<id>_diff_1k.jpg`, `<id>_nor_gl_1k.jpg`,\n"
            "`<id>_rough_1k.jpg`), copiadas sem alteração de `art/vendor/polyhaven/`.\n\n"
            "| Textura | Autor | Origem | Licença | Materiais |\n| --- | --- | --- | --- | --- |\n"
            + "\n".join(rows) + "\n")
    with open(os.path.join(TEX_DIR, "CREDITOS.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


DATA_HEAD = """[gd_resource type="Resource" script_class="ArmorOutfits" load_steps={steps} format=3]

[ext_resource type="Script" path="res://src/core/armor_outfits.gd" id="1_outfits"]
[ext_resource type="Script" path="res://src/core/armor_piece.gd" id="2_piece"]
"""


def write_data(sets, emblem):
    lines = []
    subs = []
    ext = []
    k = 3
    for armor in ARMORS:
        for piece_id, slot, bone in sets[armor]:
            eid = f"{k}_{piece_id}"
            ext.append(f'[ext_resource type="PackedScene" path="{RES_OUT}/{piece_id}.glb" id="{eid}"]')
            subs.append(f'[sub_resource type="Resource" id="{piece_id}"]\nscript = ExtResource("2_piece")\n'
                        f'id = "{piece_id}"\nslot = "{slot}"\nbone = "{bone}"\nscene = ExtResource("{eid}")\n'
                        "offset = Vector3(0, 0, 0)\nrotation_deg = Vector3(0, 0, 0)\npiece_scale = Vector3(1, 1, 1)\n"
                        "skinned = false\n")
            k += 1
    dict_parts = []
    for armor in ARMORS:
        refs = ", ".join(f'SubResource("{pid}")' for pid, _s, _b in sets[armor])
        dict_parts.append(f'"{armor}": [{refs}]')
    text = (DATA_HEAD.format(steps=len(ext) + len(subs) + 3) + "\n".join(ext) + "\n\n" + "\n".join(subs)
            + "\n[resource]\nscript = ExtResource(\"1_outfits\")\noutfits = {\n" + ",\n".join(dict_parts) + "\n}\n"
            + f"emblem_bone = \"pelvis\"\nemblem_position = Vector3({emblem[0]:.4f}, {emblem[1]:.4f}, {emblem[2]:.4f})\n")
    with open(DATA, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def preview(body, objs_by_armor, out_dir):
    """Workbench PNGs of each set on her body: rest pose and the glb's first clip, 3 views."""
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x = 420
    scene.render.resolution_y = 520
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.0
    body.mesh.data.materials.clear()
    skin = bpy.data.materials.new("corpo")
    skin.diffuse_color = (0.55, 0.55, 0.55, 1.0)
    body.mesh.data.materials.append(skin)
    for armor, objs in objs_by_armor.items():
        for o in bpy.data.objects:
            if o.type == "MESH" and o is not body.mesh:
                o.hide_render = o not in objs
        for pose in ("REST", "POSE"):
            body.arm.data.pose_position = pose
            for name, loc, rot in (("frente", (0, -4, 0.95), (90, 0, 0)), ("lado", (4, 0, 0.95), (90, 0, 90)),
                                   ("costas", (0, 4, 0.95), (90, 0, 180))):
                cam.location = loc
                cam.rotation_euler = tuple(math.radians(x) for x in rot)
                scene.render.filepath = os.path.join(out_dir, f"{armor}_{pose.lower()}_{name}.png")
                bpy.ops.render.render(write_still=True)
    body.arm.data.pose_position = "REST"


def parent_to_bone(obj, body, bone):
    """Keeps the rest placement and follows the bone in the posed preview."""
    b = body.arm.data.bones[bone]
    obj.parent = body.arm
    obj.parent_type = "BONE"
    obj.parent_bone = bone
    m = body.arm.matrix_world @ b.matrix_local @ Matrix.Translation((0.0, b.length, 0.0))
    obj.matrix_parent_inverse = m.inverted()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    prev_dir = None
    if "--preview" in argv:
        prev_dir = os.path.join(ROOT, argv[argv.index("--preview") + 1])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT_DIR, exist_ok=True)
    sources = copy_textures()
    mats = write_materials()
    write_credits()
    body = Body()
    errors = []
    manifest = []
    sets = {}
    objs_by_armor = {}
    emblem_y = -1.0
    for armor in ARMORS:
        pieces = build_set(body, armor)
        sets[armor] = []
        objs_by_armor[armor] = []
        tris = 0
        used = set()
        for slot, bone, obj in pieces:
            piece_id = f"{PREFIX[armor]}_{slot}"
            obj.name = piece_id
            obj.data.name = piece_id
            n = tri_count(obj)
            tris += n
            mname = obj.data.materials[0].name
            used.add(mname)
            if slot == "cintura":
                # Front of the belt (Blender -Y), the emblem's seat.
                emblem_y = max(emblem_y, max(-v.co.y for v in obj.data.vertices if abs(v.co.x) < 0.03))
            to_skeleton_space(obj, body)
            export(obj, piece_id)
            obj.data.transform(Matrix.Translation(body.arm.location))
            parent_to_bone(obj, body, bone)
            write_glb_import(piece_id, {mname: mats[mname]})
            tex = MATERIALS[mname]["tex"]
            manifest.append({"arquivo": f"{piece_id}.glb", "armadura": armor, "peca": slot, "osso": bone,
                             "triangulos": n, "material": mname, "origem": ORIGIN,
                             "autor": f"Reflex Lane (modelo); {TEXTURES[tex]['author']} ({TEXTURES[tex]['name']})",
                             "licenca": LICENSE, "url": f"https://polyhaven.com/a/{tex}",
                             "fontes": sources[tex]})
            sets[armor].append((piece_id, slot, bone))
            objs_by_armor[armor].append(obj)
        if tris > MAX_SET_TRIS:
            errors.append(f"{armor}: {tris} triangulos > {MAX_SET_TRIS}")
        if len(pieces) > MAX_SET_SURFACES:
            errors.append(f"{armor}: {len(pieces)} superficies > {MAX_SET_SURFACES}")
        if len(used) > MAX_SET_MATERIALS:
            errors.append(f"{armor}: {len(used)} materiais > {MAX_SET_MATERIALS}")
        print(f"ARMADURA {armor}: {len(pieces)} pecas, {tris} triangulos, materiais {sorted(used)}")
    # Emblem: at the front of the belts, in skeleton space (Godot: x, z, -y).
    emblem = (0.0, round(EMBLEM_Z - body.arm.location.z, 4), round(emblem_y + 0.006, 4))
    write_data(sets, emblem)
    with open(os.path.join(OUT_DIR, "manifest.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"script": SCRIPT, "decisao": "D-159", "pecas": manifest}, f, ensure_ascii=False, indent=1)
    if prev_dir:
        preview(body, objs_by_armor, prev_dir)
    if errors:
        print("ERROS:\n" + "\n".join(errors))
        sys.exit(1)
    print(f"OK: {len(manifest)} pecas em {OUT_DIR}")


main()
