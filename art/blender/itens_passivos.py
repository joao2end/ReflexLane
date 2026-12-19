"""Models of the passive items sold in the Loja (D-158 phase 3), for their thumbnails (D-162) and,
later, the HUD. Own low-poly art (D-013), built from primitives here (assets are code): matte
materials, no emission, at most 3 materials and a few hundred triangles each. Each model sits on the
ground (lowest point at z = 0), its front toward -Y (Godot +Z).

Run (headless, never a window):
    blender -b --factory-startup --python-exit-code 1 -P art/blender/itens_passivos.py
Writes game/assets/itens/passivos/<id>.glb and game/assets/itens/passivos/manifest.json.
"""
import json
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "game", "assets", "itens", "passivos")

## Colors (sRGB hex), muted and natural (D-137/D-149: no neon).
COLORS = {
    "escama": "#3b8a78", "escama_veio": "#24564b",
    "madeira": "#7a5233", "vidro": "#cfe3e6", "areia": "#d9b77a",
    "seixo": "#6f7f86", "seixo_claro": "#9aa7a9",
    "vidro_marinho": "#6fb8a4", "vidro_marinho_claro": "#a9d8c8",
    "nevoa": "#9e9ab8", "nevoa_clara": "#c9c6da",
    "casco": "#6b4a2b", "casco_borda": "#3f2b19", "casco_placa": "#8a6a40",
    "lua": "#a9c4dc", "prata": "#c8ccd2",
    "bronze": "#a8743c", "bronze_escuro": "#6e4a26",
    "rio": "#2f6f8f", "rio_claro": "#5d9bb5",
    "ouro": "#c9a24a", "ouro_escuro": "#8c6c2a",
}

_mats = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(1337)
    _mats.clear()


def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return out


def mat(key, roughness=0.7, metallic=0.0):
    name = f"{key}_{roughness}_{metallic}"
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    r, g, b = lin(COLORS[key])
    bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    m.diffuse_color = (r, g, b, 1.0)
    _mats[name] = m
    return m


def obj_from(bm, name, material, smooth=False):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(material)
    return o


def xf(bm, m):
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)


def T(x=0.0, y=0.0, z=0.0):
    return Matrix.Translation((x, y, z))


def S(x, y, z):
    return Matrix.Diagonal((x, y, z, 1.0))


def R(axis, deg):
    return Matrix.Rotation(math.radians(deg), 4, axis)


def sphere(name, material, r=0.5, seg=16, rings=10, m=Matrix.Identity(4), smooth=True, jitter=0.0, seed=1):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    if jitter > 0.0:
        rnd = random.Random(seed)
        for v in bm.verts:
            v.co += v.co.normalized() * rnd.uniform(-jitter, jitter) * r
    xf(bm, m)
    return obj_from(bm, name, material, smooth)


def cone(name, material, r1, r2, depth, seg=12, m=Matrix.Identity(4), smooth=False):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=depth)
    xf(bm, m)
    return obj_from(bm, name, material, smooth)


def box(name, material, sx, sy, sz, m=Matrix.Identity(4)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    xf(bm, m @ S(sx, sy, sz))
    return obj_from(bm, name, material)


def torus(name, material, major, minor, m=Matrix.Identity(4)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=16, minor_segments=6)
    o = bpy.context.active_object
    o.name = name
    o.data.transform(m)
    o.data.materials.clear()
    o.data.materials.append(material)
    return o


# --- items -------------------------------------------------------------------------------------

def escama_reativa():
    """Three overlapping fish scales with a dark rib each."""
    parts = []
    for i, (x, z, s) in enumerate([(-0.2, 0.3, 1.0), (0.2, 0.3, 1.0), (0.0, 0.62, 1.1)]):
        m = T(x, -0.02 * i, z) @ S(0.26 * s, 0.05, 0.34 * s)
        parts.append(sphere(f"escama_{i}", mat("escama", 0.45, 0.15), 1.0, 14, 8, m))
        parts.append(box(f"veio_{i}", mat("escama_veio", 0.6), 0.03, 0.04, 0.42 * s, T(x, -0.04 - 0.02 * i, z)))
    return parts


def ampulheta_de_areia():
    wood = mat("madeira", 0.75)
    glass = mat("vidro", 0.15)
    parts = [cone("tampa_baixo", wood, 0.3, 0.3, 0.07, 16, T(0, 0, 0.035)),
             cone("tampa_cima", wood, 0.3, 0.3, 0.07, 16, T(0, 0, 0.945)),
             cone("vidro_baixo", glass, 0.24, 0.035, 0.44, 16, T(0, 0, 0.29), True),
             cone("vidro_cima", glass, 0.035, 0.24, 0.44, 16, T(0, 0, 0.69), True),
             cone("areia", mat("areia", 0.9), 0.2, 0.02, 0.16, 16, T(0, 0, 0.15))]
    for k in range(3):
        a = math.radians(90 + 120 * k)
        parts.append(cone(f"haste_{k}", wood, 0.025, 0.025, 0.84, 8, T(math.cos(a) * 0.26, math.sin(a) * 0.26, 0.49)))
    return parts


def seixo_saltitante():
    parts = []
    for i, (x, z, s) in enumerate([(-0.45, 0.1, 1.0), (0.05, 0.35, 0.75), (0.45, 0.62, 0.55)]):
        m = T(x, 0.0, z) @ R("Y", -12.0) @ S(0.3 * s, 0.24 * s, 0.11 * s)
        key = "seixo" if i != 1 else "seixo_claro"
        parts.append(sphere(f"seixo_{i}", mat(key, 0.8), 1.0, 14, 8, m, True, 0.1, i + 3))
    return parts


def lasca_de_vidro_marinho():
    def shard(name, key, h, r, m, seed):
        bm = bmesh.new()
        top = bm.verts.new((0, 0, h))
        bot = bm.verts.new((0, 0, -h * 0.3))
        rnd = random.Random(seed)
        ring = []
        for i in range(5):
            a = 2 * math.pi * i / 5 + rnd.uniform(-0.3, 0.3)
            rr = r * rnd.uniform(0.7, 1.15)
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a) * 0.55, rnd.uniform(-0.05, 0.08))))
        for i in range(5):
            a, b = ring[i], ring[(i + 1) % 5]
            bm.faces.new((a, b, top))
            bm.faces.new((b, a, bot))
        xf(bm, m)
        return obj_from(bm, name, mat(key, 0.3, 0.05))
    return [shard("lasca", "vidro_marinho", 0.9, 0.2, T(0, 0, 0.27) @ R("Y", 14.0), 7),
            shard("lasca_menor", "vidro_marinho_claro", 0.42, 0.12, T(0.3, -0.05, 0.12) @ R("Y", -30.0), 11)]


def veu_de_nevoa():
    """A veil of mist floating in the wind: a waved sheet that sways and frays toward the bottom."""
    bm = bmesh.new()
    n = 14
    grid = []
    for j in range(n + 1):
        row = []
        for i in range(n + 1):
            u, v = i / n, j / n
            width = 0.55 + 0.5 * v
            x = (u - 0.5) * width + 0.28 * math.sin(v * math.pi * 1.4)
            z = 1.1 - v * 1.1 - (0.12 * math.sin(u * math.pi * 3.0) * v if j == n else 0.0)
            y = 0.09 * math.sin(u * math.pi * 3.0 + v * 2.0) + 0.12 * math.sin(v * math.pi)
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for j in range(n):
        for i in range(n):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.025)
    veil = obj_from(bm, "veu", mat("nevoa", 0.95), True)
    wisp = sphere("bruma", mat("nevoa_clara", 0.95), 0.16, 10, 7, T(-0.25, -0.05, 0.98) @ S(1.4, 0.6, 0.7), True)
    return [veil, wisp]


def casco_de_tartaruga():
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.5)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.01], context="VERTS")
    xf(bm, T(0, 0, 0.06) @ S(1.0, 1.25, 0.85))
    shell = obj_from(bm, "casco", mat("casco", 0.7), False)
    rim = cone("borda", mat("casco_borda", 0.8), 0.54, 0.54, 0.07, 16, T(0, 0, 0.035) @ S(1.0, 1.25, 1.0))
    top = cone("placa", mat("casco_placa", 0.6), 0.16, 0.12, 0.05, 6, T(0, 0, 0.47) @ S(1.0, 1.25, 1.0))
    return [shell, rim, top]


def lagrima_da_lua():
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=0.3)
    for v in bm.verts:
        if v.co.z > 0.0:
            t = min(v.co.z / 0.3, 1.0)
            v.co.x *= (1.0 - t) ** 0.9
            v.co.y *= (1.0 - t) ** 0.9
            v.co.z *= 1.0 + 1.2 * t
    xf(bm, T(0, 0, 0.3))
    drop = obj_from(bm, "lagrima", mat("lua", 0.2, 0.25), True)
    ring = torus("argola", mat("prata", 0.35, 0.8), 0.07, 0.018, T(0, 0, 1.0) @ R("X", 90.0))
    return [drop, ring]


def tridente_partido():
    b = mat("bronze", 0.4, 0.6)
    d = mat("bronze_escuro", 0.5, 0.6)
    parts = [cone("haste", d, 0.04, 0.035, 0.55, 8, T(0, 0, 0.275)),
             cone("quebra", d, 0.035, 0.012, 0.08, 6, T(0.01, 0, -0.03) @ R("Y", 180.0)),
             box("travessa", b, 0.52, 0.07, 0.07, T(0, 0, 0.58))]
    for k, (x, h) in enumerate([(-0.23, 0.42), (0.0, 0.55), (0.23, 0.2)]):
        parts.append(cone(f"dente_{k}", b, 0.032, 0.032, h, 8, T(x, 0, 0.6 + h * 0.5)))
        if k != 2:
            parts.append(cone(f"ponta_{k}", b, 0.065, 0.0, 0.14, 8, T(x, 0, 0.6 + h + 0.07)))
        else:
            parts.append(cone("ponta_partida", d, 0.032, 0.015, 0.05, 6, T(x + 0.01, 0, 0.6 + h + 0.02) @ R("Y", 25.0)))
    return parts


def coracao_do_rio():
    m = mat("rio", 0.25, 0.1)
    lobes = [sphere("lobo_e", m, 0.27, 10, 7, T(-0.18, 0, 0.62) @ S(1.0, 0.6, 1.0), False),
             sphere("lobo_d", m, 0.27, 10, 7, T(0.18, 0, 0.62) @ S(1.0, 0.6, 1.0), False)]
    tip = cone("ponta", m, 0.43, 0.0, 0.58, 10, T(0, 0, 0.36) @ R("X", 180.0) @ S(1.0, 0.6, 1.0))
    shine = sphere("brilho", mat("rio_claro", 0.2, 0.1), 0.09, 8, 6, T(-0.2, -0.13, 0.72) @ S(1.0, 0.5, 1.0))
    return lobes + [tip, shine]


def concha_dourada():
    g = mat("ouro", 0.35, 0.7)
    dk = mat("ouro_escuro", 0.45, 0.7)
    parts = []
    for k in range(9):
        a = -64.0 + 16.0 * k
        m = T(0, 0, 0.08) @ R("Y", a) @ T(0, 0, 0.36) @ S(1.0, 0.45, 1.0)
        parts.append(cone(f"costela_{k}", g if k % 2 == 0 else dk, 0.012, 0.13, 0.72, 6, m))
    parts.append(box("orelha", dk, 0.34, 0.08, 0.1, T(0, 0, 0.07)))
    return parts


ITEMS = [
    ("escama_reativa", escama_reativa), ("ampulheta_de_areia", ampulheta_de_areia),
    ("seixo_saltitante", seixo_saltitante), ("lasca_de_vidro_marinho", lasca_de_vidro_marinho),
    ("veu_de_nevoa", veu_de_nevoa), ("casco_de_tartaruga", casco_de_tartaruga),
    ("lagrima_da_lua", lagrima_da_lua), ("tridente_partido", tridente_partido),
    ("coracao_do_rio", coracao_do_rio), ("concha_dourada", concha_dourada),
]


def build(name, fn):
    reset()
    parts = fn()
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    zs = [v.co.z for v in o.data.vertices]
    o.data.transform(T(0, 0, -min(zs)))
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_apply=True, export_animations=False, export_skins=False, use_selection=False)
    vs = [v.co for v in o.data.vertices]
    size = [round(max(c[i] for c in vs) - min(c[i] for c in vs), 3) for i in range(3)]
    return {"name": name, "file": f"itens/passivos/{name}.glb", "tris": tris,
            "materials": len(o.data.materials), "size": size}


def main():
    os.makedirs(OUT, exist_ok=True)
    models = [build(n, f) for n, f in ITEMS]
    doc = {"script": "art/blender/itens_passivos.py", "look": "original (primitivas, sem pacote)",
           "blender": bpy.app.version_string, "models": models}
    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(doc, f, indent=2, ensure_ascii=False)
        f.write("\n")
    for m in models:
        print(f"item {m['name']}: {m['tris']} tris, {m['materials']} materiais, {m['size']}")


main()
