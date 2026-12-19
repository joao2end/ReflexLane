"""D-163 modelling kit (Blender headless): photo-textured materials and low-poly parts.

Materials: a Poly Haven CC0 photo (art/vendor/polyhaven/<name>/<name>_diff_*.jpg) becomes a small
"detail" texture tinted by an sRGB colour: out = tint x (1 + strength x (L / mean(L) - 1)), where L is
the photo luminance. So every material keeps the photographic grain (realistic, D-149..D-154) while the
colour stays the identity colour chosen here (matte, no emission, no neon: D-137).

Parts are added to one bmesh (Blender Z up; the front of a model faces Blender -Y = Godot +Z, its
outline drawn in the X-Z plane): extruded outlines, lathes, boxes, tori. `finish()` builds the object,
UV-unwraps it (smart project), centres it, scales its longest side and exports a .glb with JPEG
textures inside.
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
PH = os.path.join(ROOT, "art", "vendor", "polyhaven")
TEX_SIZE = 256

## Poly Haven photos used (name -> credit line); all CC0.
PHOTOS = {
    "brown_leather": "Brown Leather (Rob Tuytel)",
    "leather_white": "Leather White",
    "metal_plate_02": "Metal Plate 02",
    "rusty_metal_05": "Rusty Metal 05",
    "rough_linen": "Rough Linen",
    "rock_boulder_dry": "Rock Boulder Dry",
    "marble_rock_02": "Marble Rock 02 (Amal Kumar)",
    "coast_sand_rocks_02": "Coast Sand Rocks 02",
    "defense_wall_02": "Defense Wall 02 (Rob Tuytel)",
    "old_planks_02": "Old Planks 02",
    "bark_brown_02": "Bark Brown 02",
    "forest_leaves_02": "Forest Leaves 02 (Rob Tuytel)",
    "rock_wall_17": "Rock Wall 17 (Dimitrios Savva)",
}
## Fantasy Props MegaKit (Quaternius, CC0) trim textures, cropped to one material band:
## name -> (file in pacote/Textures, crop (x0, y0, x1, y1) in px from the top left, credit).
MK = os.path.join(ROOT, "art", "vendor", "quaternius", "fantasy_props_megakit", "pacote", "Textures")
MEGAKIT = {
    "mk_wood": ("T_Trim_Furniture_BaseColor.png", (0, 0, 2048, 860), "MegaKit T_Trim_Furniture (madeira)"),
    "mk_metal": ("T_Trim_Metal_BaseColor.png", (0, 0, 2048, 760), "MegaKit T_Trim_Metal (metal)"),
    "mk_cloth": ("T_Trim_Cloth_BaseColor.png", (1240, 0, 2048, 1000), "MegaKit T_Trim_Cloth (lona)"),
    "mk_stone": ("T_Trim_Props_BaseColor.png", (850, 1310, 1960, 1800), "MegaKit T_Trim_Props (pedra)"),
}
_lum_cache = {}
_used = set()
_now = set()  # photos of the model being built (begin_model clears it)


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _photo_path(name):
    d = os.path.join(PH, name)
    for f in sorted(os.listdir(d)):
        low = f.lower()
        if ("_diff_" in low or "_diffuse_" in low) and (low.endswith(".jpg") or low.endswith(".jpg_")):
            return os.path.join(d, f)
    raise FileNotFoundError(f"sem foto difusa em {d}")


def _luminance(name):
    """Photo luminance (TEX_SIZE^2 numpy array, sRGB-encoded values), cached across scene resets."""
    if name in _lum_cache:
        return _lum_cache[name]
    if name in MEGAKIT:
        f, (x0, y0, x1, y1), _c = MEGAKIT[name]
        img = bpy.data.images.load(os.path.join(MK, f), check_existing=False)
        w, h = img.size
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape((h, w, 4))[::-1]  # top row first
        crop = px[y0:y1, x0:x1]
        ys = np.linspace(0, crop.shape[0] - 1, TEX_SIZE).astype(int)
        xs = np.linspace(0, crop.shape[1] - 1, TEX_SIZE).astype(int)
        crop = crop[ys][:, xs]
        lum = 0.299 * crop[:, :, 0] + 0.587 * crop[:, :, 1] + 0.114 * crop[:, :, 2]
        bpy.data.images.remove(img)
        _lum_cache[name] = lum
        return lum
    img = bpy.data.images.load(_photo_path(name), check_existing=False)
    img.scale(TEX_SIZE, TEX_SIZE)
    px = np.empty(TEX_SIZE * TEX_SIZE * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape((TEX_SIZE, TEX_SIZE, 4))
    lum = 0.299 * px[:, :, 0] + 0.587 * px[:, :, 1] + 0.114 * px[:, :, 2]
    bpy.data.images.remove(img)
    _lum_cache[name] = lum
    return lum


def photo_image(tag, photo, tint, strength=0.8):
    """New Blender image: tint (sRGB 0..1) modulated by the photo's relative luminance."""
    lum = _luminance(photo)
    _used.add(photo)
    _now.add(photo)
    ratio = np.clip(lum / max(float(lum.mean()), 1e-4), 0.35, 1.7)
    k = 1.0 + strength * (ratio - 1.0)
    out = np.ones((TEX_SIZE, TEX_SIZE, 4), dtype=np.float32)
    for i in range(3):
        out[:, :, i] = np.clip(tint[i] * k, 0.0, 1.0)
    img = bpy.data.images.new(tag, TEX_SIZE, TEX_SIZE, alpha=False)
    img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set(out.ravel())
    img.file_format = "JPEG"
    img.pack()
    return img


def material(tag, photo, tint, roughness=0.8, metallic=0.0, strength=0.8):
    """Principled material whose Base Color is the tinted photo texture (no emission, matte)."""
    m = bpy.data.materials.new(tag)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = photo_image(tag + "_tex", photo, tint, strength)
    nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = roughness
    b.inputs["Metallic"].default_value = metallic
    m.use_backface_culling = False
    return m


def begin_model():
    _now.clear()


def model_photos():
    return sorted(_now)


def used_photos():
    return sorted(_used)


# --- parts --------------------------------------------------------------------------------

class Part:
    """One model under construction: a bmesh plus its material list."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []

    def mat(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def _faces(self, faces, m, smooth=False):
        idx = self.mat(m)
        for f in faces:
            f.material_index = idx
            f.smooth = smooth

    def outline(self, pts, depth, m, y0=None, xf=None):
        """Outline [(x, z)] in the X-Z plane extruded `depth` along Y (centred on y0, default 0)."""
        y0 = -depth * 0.5 if y0 is None else y0 - depth * 0.5
        vs = [self.bm.verts.new((x, y0, z)) for x, z in pts]
        front = self.bm.faces.new(vs)
        ext = bmesh.ops.extrude_face_region(self.bm, geom=[front])
        moved = [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]
        bmesh.ops.translate(self.bm, vec=Vector((0.0, depth, 0.0)), verts=moved)
        new_faces = [e for e in ext["geom"] if isinstance(e, bmesh.types.BMFace)]
        allf = [front] + new_faces
        bmesh.ops.recalc_face_normals(self.bm, faces=allf)
        if xf is not None:
            vv = {v for f in allf for v in f.verts}
            bmesh.ops.transform(self.bm, matrix=xf, verts=list(vv))
        self._faces(allf, m)
        return allf

    def lathe(self, prof, m, seg=12, xf=None, smooth=True, cap=True):
        """Profile [(r, z)] revolved around Z (r = 0 at the ends closes them)."""
        rings = []
        for r, z in prof:
            ring = []
            for k in range(seg):
                a = 2.0 * math.pi * k / seg
                ring.append(self.bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
            rings.append(ring)
        faces = []
        for i in range(len(rings) - 1):
            a, b = rings[i], rings[i + 1]
            for k in range(seg):
                k2 = (k + 1) % seg
                faces.append(self.bm.faces.new((a[k], a[k2], b[k2], b[k])))
        if cap:
            if prof[0][0] > 1e-6:
                faces.append(self.bm.faces.new(list(reversed(rings[0]))))
            if prof[-1][0] > 1e-6:
                faces.append(self.bm.faces.new(rings[-1]))
        bmesh.ops.remove_doubles(self.bm, verts=[v for r in rings for v in r], dist=1e-6)
        faces = [f for f in faces if f.is_valid]
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        if xf is not None:
            vv = {v for f in faces for v in f.verts}
            bmesh.ops.transform(self.bm, matrix=xf, verts=list(vv))
        self._faces(faces, m, smooth)
        return faces

    def box(self, center, size, m, xf=None):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = r["verts"]
        bmesh.ops.scale(self.bm, vec=Vector(size), verts=vs)
        bmesh.ops.translate(self.bm, vec=Vector(center), verts=vs)
        if xf is not None:
            bmesh.ops.transform(self.bm, matrix=xf, verts=vs)
        faces = list({f for v in vs for f in v.link_faces})
        self._faces(faces, m)
        return faces

    def cyl(self, p0, p1, r, m, seg=8, r1=None):
        """Cylinder (cone when r1 differs) from p0 to p1."""
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        xf = Matrix.Translation(p0) @ rot
        return self.lathe([(r, 0.0), (r if r1 is None else r1, d.length)], m, seg, xf, smooth=True)

    def sphere(self, c, r, m, seg=10, rings=6, scale=(1.0, 1.0, 1.0)):
        prof = [(r * math.sin(math.pi * i / rings), -r * math.cos(math.pi * i / rings)) for i in range(rings + 1)]
        xf = Matrix.Translation(Vector(c)) @ Matrix.Diagonal(Vector((scale[0], scale[1], scale[2], 1.0)))
        return self.lathe(prof, m, seg, xf, smooth=True)

    def torus(self, c, R, r, m, seg=16, tseg=6, xf=None):
        faces = []
        grid = []
        for i in range(seg):
            a = 2.0 * math.pi * i / seg
            ring = []
            for j in range(tseg):
                b = 2.0 * math.pi * j / tseg
                rr = R + r * math.cos(b)
                ring.append(self.bm.verts.new((c[0] + rr * math.cos(a), c[1] + rr * math.sin(a), c[2] + r * math.sin(b))))
            grid.append(ring)
        for i in range(seg):
            for j in range(tseg):
                i2, j2 = (i + 1) % seg, (j + 1) % tseg
                faces.append(self.bm.faces.new((grid[i][j], grid[i2][j], grid[i2][j2], grid[i][j2])))
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        if xf is not None:
            vv = {v for f in faces for v in f.verts}
            bmesh.ops.transform(self.bm, matrix=xf, verts=list(vv))
        self._faces(faces, m, True)
        return faces


# --- outlines -----------------------------------------------------------------------------

def ellipse(cx, cz, rx, rz, n=16, a0=0.0, a1=2.0 * math.pi):
    full = abs(a1 - a0 - 2.0 * math.pi) < 1e-6
    cnt = n if full else n + 1
    return [(cx + rx * math.cos(a0 + (a1 - a0) * i / n), cz + rz * math.sin(a0 + (a1 - a0) * i / n)) for i in range(cnt)]


def heart(cx, cz, s, n=24):
    out = []
    for i in range(n):
        t = 2.0 * math.pi * i / n
        x = 16.0 * math.sin(t) ** 3
        z = 13.0 * math.cos(t) - 5.0 * math.cos(2 * t) - 2.0 * math.cos(3 * t) - math.cos(4 * t)
        out.append((cx + x * s / 17.0, cz + z * s / 17.0))
    return out


def rot_x(deg):
    return Matrix.Rotation(math.radians(deg), 4, "X")


def rot_y(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")


def rot_z(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")


def move(x, y, z):
    return Matrix.Translation(Vector((x, y, z)))


# --- finish / export ----------------------------------------------------------------------

def to_object(part):
    """Triangulated, UV-unwrapped object of the part (not centred or scaled)."""
    me = bpy.data.meshes.new(part.name)
    bmesh.ops.triangulate(part.bm, faces=part.bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    part.bm.to_mesh(me)
    part.bm.free()
    for m in part.mats:
        me.materials.append(m)
    obj = bpy.data.objects.new(part.name, me)
    bpy.context.scene.collection.objects.link(obj)
    smart_uv(obj)
    return obj


def smart_uv(obj):
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.scene.objects:
        o.select_set(o == obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def finish(part, size, path, uv=True):
    """Object from the part: triangulated, UV-unwrapped, centred on its box, longest side = size,
    exported to `path` (.glb, Y up, JPEG textures). Returns (tris, materials, dims)."""
    me = bpy.data.meshes.new(part.name)
    bmesh.ops.triangulate(part.bm, faces=part.bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    part.bm.to_mesh(me)
    part.bm.free()
    for m in part.mats:
        me.materials.append(m)
    obj = bpy.data.objects.new(part.name, me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.scene.objects:
        o.select_set(o == obj)
    if uv:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60.0), island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")
    vs = [v.co for v in me.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    me.transform(Matrix.Translation(-(lo + hi) * 0.5))
    k = size / max(hi - lo)
    me.transform(Matrix.Scale(k, 4))
    me.update()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
                              export_animations=False, export_image_format="JPEG", use_selection=True)
    me.calc_loop_triangles()
    dims = [round(d * k, 3) for d in (hi - lo)]
    return len(me.loop_triangles), len(part.mats), dims


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
