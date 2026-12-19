"""Modelos dos eventos da partida (D-161): game/assets/eventos/*.tscn.

Nada e baixado: cada evento e montado com os modelos realistas ja gerados por
art/blender/estruturas.py (ruinas lavradas, pedras de vau escaneadas) e com as texturas Poly Haven
ja importadas (Mossy Stone Wall, Defense Wall 02, Old Planks 02, Brown Planks 05), mais pecas
simples (caixas, cilindros) vestidas com esses materiais. Estilo A realista: sem emissao forte,
sem neon (a lanterna do mercador tem emissao 0,3 em tom quente).

Uso (Python 3, sem o Blender): python art/blender/eventos.py
"""

import math
import os

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "eventos")

EST = "res://assets/estruturas/"
MAT = "res://assets/estruturas/materiais/"
TEX = "res://assets/texturas/"


def fmt(v):
    return ("%.4f" % v).rstrip("0").rstrip(".") if v != int(v) else "%d" % v


def xform(yaw=0.0, scale=1.0, pos=(0.0, 0.0, 0.0), pitch=0.0, roll=0.0, sx=None, sy=None, sz=None):
    """Transform3D text: rotation Y(yaw) * X(pitch) * Z(roll), then non uniform scale."""
    sx = scale if sx is None else sx
    sy = scale if sy is None else sy
    sz = scale if sz is None else sz
    cy, sy_ = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    cr, sr = math.cos(roll), math.sin(roll)
    ry = [[cy, 0, sy_], [0, 1, 0], [-sy_, 0, cy]]
    rx = [[1, 0, 0], [0, cp, -sp], [0, sp, cp]]
    rz = [[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]]

    def mul(a, b):
        return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]

    m = mul(mul(ry, rx), rz)
    s = [sx, sy, sz]
    m = [[m[i][j] * s[j] for j in range(3)] for i in range(3)]
    # Godot Transform3D(xx, xy, xz, yx, yy, yz, zx, zy, zz, ox, oy, oz): basis columns x, y, z.
    vals = [m[0][0], m[1][0], m[2][0], m[0][1], m[1][1], m[2][1], m[0][2], m[1][2], m[2][2]]
    vals += list(pos)
    return "Transform3D(%s)" % ", ".join(fmt(round(v, 4)) for v in vals)


class Scene:
    def __init__(self, name):
        self.name = name
        self.ext = []  # (type, path)
        self.sub = []  # text blocks
        self.nodes = []
        self.nodes.append('[node name="%s" type="Node3D"]\n' % name)

    def ext_id(self, kind, path):
        for i, (k, p) in enumerate(self.ext):
            if p == path:
                return '"%d"' % (i + 1)
        self.ext.append((kind, path))
        return '"%d"' % len(self.ext)

    def sub_res(self, kind, sid, props):
        if not any(('id="%s"' % sid) in s for s in self.sub):
            body = "".join("%s = %s\n" % (k, v) for k, v in props)
            self.sub.append('[sub_resource type="%s" id="%s"]\n%s' % (kind, sid, body))
        return 'SubResource("%s")' % sid

    def glb(self, name, model, t, material=None, parent="."):
        i = self.ext_id("PackedScene", EST + model + ".glb")
        txt = '[node name="%s" parent="%s" instance=ExtResource(%s)]\ntransform = %s\n' % (name, parent, i, t)
        if material:
            # KitingEvents puts this material on every mesh of the instance when the match loads
            # (the ruins' glb material is a placeholder the world dresses with the rock shader).
            txt += "metadata/material_override = %s\n" % material
        self.nodes.append(txt)

    def mesh(self, name, mesh_ref, t, mat_ref, parent=".", shadow=True):
        txt = '[node name="%s" type="MeshInstance3D" parent="%s"]\ntransform = %s\nmesh = %s\nmaterial_override = %s\n' % (
            name, parent, t, mesh_ref, mat_ref)
        if not shadow:
            txt += "cast_shadow = 0\n"
        self.nodes.append(txt)

    def raw(self, txt):
        self.nodes.append(txt)

    def text(self):
        steps = len(self.ext) + len(self.sub) + 1
        out = '[gd_scene load_steps=%d format=3]\n\n' % steps
        for i, (k, p) in enumerate(self.ext):
            out += '[ext_resource type="%s" path="%s" id="%d"]\n' % (k, p, i + 1)
        out += "\n"
        for s in self.sub:
            out += s + "\n"
        out += "\n".join(self.nodes)
        return out


def materials(sc):
    """Shared references of the scene (ext materials) and the event-only ones (sub resources)."""
    m = {}
    m["alvenaria"] = "ExtResource(%s)" % sc.ext_id("Material", MAT + "ponte_alvenaria.tres")
    m["tabuas"] = "ExtResource(%s)" % sc.ext_id("Material", MAT + "ponte_tabuas_old.tres")
    m["tabuas_marrom"] = "ExtResource(%s)" % sc.ext_id("Material", MAT + "ponte_tabuas_brown.tres")
    m["lavrada"] = "ExtResource(%s)" % sc.ext_id("Material", "res://assets/eventos/pedra_lavrada.tres")
    m["agua"] = "ExtResource(%s)" % sc.ext_id("Material", "res://assets/eventos/agua_evento.tres")
    return m


def stone_mat_text():
    return """[gd_resource type="StandardMaterial3D" load_steps=4 format=3]

[ext_resource type="Texture2D" path="%srochas/defense_wall_02_diff_2k.jpg" id="1_albedo"]
[ext_resource type="Texture2D" path="%srochas/defense_wall_02_nor_gl_2k.jpg" id="2_normal"]
[ext_resource type="Texture2D" path="%srochas/defense_wall_02_rough_2k.jpg" id="3_rough"]

[resource]
resource_name = "pedra_lavrada"
albedo_color = Color(0.86, 0.84, 0.8, 1)
albedo_texture = ExtResource("1_albedo")
metallic_specular = 0.3
roughness = 1.0
roughness_texture = ExtResource("3_rough")
roughness_texture_channel = 0
normal_enabled = true
normal_texture = ExtResource("2_normal")
uv1_scale = Vector3(0.6, 0.6, 0.6)
uv1_triplanar = true
texture_filter = 5
""" % (TEX, TEX, TEX)


def water_mat_text():
    # D-156 water family: dark, deep green-teal, glossy, a little see-through. No emission.
    return """[gd_resource type="StandardMaterial3D" format=3]

[resource]
resource_name = "agua_evento"
transparency = 1
albedo_color = Color(0.1, 0.17, 0.16, 0.86)
metallic = 0.2
metallic_specular = 0.8
roughness = 0.06
"""


def circle():
    sc = Scene("CirculoMare")
    sc.overrides = []
    m = materials(sc)
    disc = sc.sub_res("CylinderMesh", "Agua", [("top_radius", "3.7"), ("bottom_radius", "3.7"), ("height", "0.04"),
                                                ("radial_segments", "40"), ("rings", "1")])
    sc.mesh("Agua", disc, xform(pos=(0, 0.1, 0)), m["agua"], shadow=False)
    stones = ["vau_stone_01", "vau_namaqualand_b", "vau_rock_07", "vau_namaqualand_e", "vau_rock_09"]
    n = 12
    for k in range(n):
        a = math.tau * k / n
        r = 4.05 + (0.12 if k % 2 else -0.05)
        s = 2.2 + 0.35 * ((k * 7) % 3)
        sc.glb("Pedra%d" % k, stones[k % len(stones)], xform(yaw=a * 1.7 + k, scale=s,
               pos=(math.cos(a) * r, -0.05, math.sin(a) * r)))
    return sc


def altar():
    sc = Scene("AltarCobica")
    sc.overrides = []
    m = materials(sc)
    sc.glb("Base", "ruina_lavrada_bloco", xform(yaw=0.2, scale=1.7), m["lavrada"])
    sc.glb("Topo", "ruina_lavrada_bloco", xform(yaw=1.0, scale=1.05, pos=(0.05, 1.05, 0.0)), m["lavrada"])
    sc.glb("Coluna", "ruina_lavrada_coluna_quebrada", xform(yaw=2.1, scale=0.8, pos=(-1.5, 0, 0.9)), m["lavrada"])
    i = sc.ext_id("PackedScene", "res://assets/itens/moeda.glb")
    for k, (x, z, y) in enumerate([(0.15, 0.1, 1.75), (-0.25, 0.2, 1.76), (0.05, -0.3, 1.76), (0.35, -0.15, 1.78)]):
        sc.raw('[node name="Moeda%d" parent="." instance=ExtResource(%s)]\ntransform = %s\n' % (
            k, i, xform(yaw=k * 1.3, pitch=1.45, scale=0.55, pos=(x, y, z))))
    for k in range(3):
        a = math.tau * k / 3 + 0.6
        sc.glb("Pedra%d" % k, "vau_rock_07", xform(yaw=a, scale=2.0, pos=(math.cos(a) * 1.9, 0, math.sin(a) * 1.9)))
    return sc


def well():
    sc = Scene("PocoCalmo")
    sc.overrides = []
    m = materials(sc)
    block = sc.sub_res("BoxMesh", "Bloco", [("size", "Vector3(0.62, 0.78, 0.36)")])
    n = 12
    for k in range(n):
        a = math.tau * k / n
        sc.mesh("Muro%d" % k, block, xform(yaw=-a + math.pi / 2, pos=(math.cos(a) * 1.25, 0.39, math.sin(a) * 1.25)),
                m["alvenaria"])
    disc = sc.sub_res("CylinderMesh", "Agua", [("top_radius", "1.08"), ("bottom_radius", "1.08"), ("height", "0.04"),
                                                ("radial_segments", "24"), ("rings", "1")])
    sc.mesh("Agua", disc, xform(pos=(0, 0.5, 0)), m["agua"], shadow=False)
    post = sc.sub_res("CylinderMesh", "Poste", [("top_radius", "0.08"), ("bottom_radius", "0.09"), ("height", "2.1"),
                                                 ("radial_segments", "8"), ("rings", "1")])
    sc.mesh("PosteA", post, xform(pos=(1.25, 1.05, 0)), m["tabuas"])
    sc.mesh("PosteB", post, xform(pos=(-1.25, 1.05, 0)), m["tabuas"])
    beam = sc.sub_res("BoxMesh", "Trave", [("size", "Vector3(2.8, 0.16, 0.16)")])
    sc.mesh("Trave", beam, xform(pos=(0, 2.05, 0)), m["tabuas"])
    roof = sc.sub_res("BoxMesh", "Telhado", [("size", "Vector3(3.0, 0.08, 1.0)")])
    sc.mesh("TelhadoA", roof, xform(pitch=0.55, pos=(0, 2.3, 0.4)), m["tabuas_marrom"])
    sc.mesh("TelhadoB", roof, xform(pitch=-0.55, pos=(0, 2.3, -0.4)), m["tabuas_marrom"])
    return sc


def statue():
    sc = Scene("EstatuaAntiga")
    sc.overrides = []
    m = materials(sc)
    sc.glb("Base", "ruina_lavrada_bloco", xform(yaw=0.4, scale=1.5), m["lavrada"])
    sc.glb("Obelisco", "ruina_lavrada_obelisco", xform(yaw=0.4, scale=0.95, pos=(0, 0.95, 0)), m["lavrada"])
    sc.glb("Coluna", "ruina_lavrada_coluna_quebrada", xform(yaw=1.3, scale=0.7, pos=(1.6, 0, -0.9)), m["lavrada"])
    sc.glb("Pedra", "vau_namaqualand_b", xform(yaw=0.7, scale=2.4, pos=(-1.4, 0, 1.0)))
    return sc


def seal():
    sc = Scene("SeloChefe")
    sc.overrides = []
    m = materials(sc)
    slab = sc.sub_res("BoxMesh", "Laje", [("size", "Vector3(3.2, 0.28, 3.2)")])
    sc.mesh("Laje", slab, xform(pos=(0, 0.14, 0)), m["lavrada"])
    mark = sc.sub_res("TorusMesh", "Marca", [("inner_radius", "0.85"), ("outer_radius", "1.05"), ("rings", "32"),
                                              ("ring_segments", "6")])
    dark = sc.sub_res("StandardMaterial3D", "Entalhe", [("albedo_color", "Color(0.2, 0.17, 0.14, 1)"),
                                                         ("roughness", "1.0")])
    sc.mesh("Marca", mark, xform(sy=0.12, sx=1, sz=1, pos=(0, 0.29, 0)), dark, shadow=False)
    cross = sc.sub_res("BoxMesh", "Risco", [("size", "Vector3(1.6, 0.04, 0.16)")])
    sc.mesh("RiscoA", cross, xform(yaw=0.785, pos=(0, 0.29, 0)), dark, shadow=False)
    sc.mesh("RiscoB", cross, xform(yaw=-0.785, pos=(0, 0.29, 0)), dark, shadow=False)
    for k in range(4):
        a = math.tau * k / 4 + 0.785
        sc.glb("Coluna%d" % k, "ruina_lavrada_coluna_quebrada",
               xform(yaw=a, scale=0.62, pos=(math.cos(a) * 1.95, 0, math.sin(a) * 1.95)), m["lavrada"])
    return sc


def challenge():
    sc = Scene("DesafioFormacao")
    sc.overrides = []
    m = materials(sc)
    sc.glb("Coluna", "ruina_lavrada_coluna_quebrada", xform(yaw=0.3, scale=1.0, pos=(0.9, 0, 0.3)), m["lavrada"])
    sc.glb("Bloco", "ruina_lavrada_bloco", xform(yaw=1.1, scale=1.0, pos=(-1.1, 0, -0.6)), m["lavrada"])
    pole = sc.sub_res("CylinderMesh", "Haste", [("top_radius", "0.05"), ("bottom_radius", "0.06"), ("height", "3.2"),
                                                 ("radial_segments", "8"), ("rings", "1")])
    sc.mesh("Haste", pole, xform(roll=0.08, pos=(-0.3, 1.6, 0.7)), m["tabuas"])
    cloth = sc.sub_res("BoxMesh", "Pano", [("size", "Vector3(0.9, 1.25, 0.03)")])
    red = sc.sub_res("StandardMaterial3D", "PanoMat", [("albedo_color", "Color(0.36, 0.12, 0.09, 1)"),
                                                        ("roughness", "1.0")])
    sc.mesh("Estandarte", cloth, xform(roll=0.08, pos=(0.17, 2.4, 0.7)), red)
    bar = sc.sub_res("BoxMesh", "Travessa", [("size", "Vector3(1.0, 0.07, 0.07)")])
    sc.mesh("Travessa", bar, xform(roll=0.08, pos=(0.17, 3.05, 0.7)), m["tabuas"])
    for k in range(3):
        a = math.tau * k / 3 + 1.9
        sc.glb("Pedra%d" % k, "vau_rock_09", xform(yaw=a, scale=2.2, pos=(math.cos(a) * 1.8, 0, math.sin(a) * 1.8)))
    return sc


def merchant():
    sc = Scene("MercadorNevoa")
    sc.overrides = []
    m = materials(sc)
    body = sc.sub_res("BoxMesh", "Caixa", [("size", "Vector3(2.2, 0.75, 1.3)")])
    sc.mesh("Carroca", body, xform(pos=(0, 0.85, 0)), m["tabuas_marrom"])
    wheel = sc.sub_res("CylinderMesh", "Roda", [("top_radius", "0.48"), ("bottom_radius", "0.48"), ("height", "0.1"),
                                                 ("radial_segments", "16"), ("rings", "1")])
    for k, (x, z) in enumerate([(0.65, 0.72), (-0.65, 0.72), (0.65, -0.72), (-0.65, -0.72)]):
        sc.mesh("Roda%d" % k, wheel, xform(pitch=math.pi / 2, pos=(x, 0.48, z)), m["tabuas"])
    post = sc.sub_res("CylinderMesh", "Esteio", [("top_radius", "0.04"), ("bottom_radius", "0.04"), ("height", "1.3"),
                                                  ("radial_segments", "6"), ("rings", "1")])
    for k, (x, z) in enumerate([(1.0, 0.55), (-1.0, 0.55), (1.0, -0.55), (-1.0, -0.55)]):
        sc.mesh("Esteio%d" % k, post, xform(pos=(x, 1.85, z)), m["tabuas"])
    canvas = sc.sub_res("BoxMesh", "Lona", [("size", "Vector3(2.4, 0.04, 0.85)")])
    linen = sc.sub_res("StandardMaterial3D", "LonaMat", [("albedo_color", "Color(0.52, 0.46, 0.36, 1)"),
                                                          ("roughness", "1.0")])
    sc.mesh("LonaA", canvas, xform(pitch=0.42, pos=(0, 2.62, 0.36)), linen)
    sc.mesh("LonaB", canvas, xform(pitch=-0.42, pos=(0, 2.62, -0.36)), linen)
    crate = sc.sub_res("BoxMesh", "Caixote", [("size", "Vector3(0.55, 0.5, 0.55)")])
    sc.mesh("Caixote0", crate, xform(yaw=0.3, pos=(1.55, 0.25, 0.5)), m["tabuas"])
    sc.mesh("Caixote1", crate, xform(yaw=-0.2, pos=(1.6, 0.25, -0.2)), m["tabuas"])
    sc.mesh("Caixote2", crate, xform(yaw=0.9, scale=0.8, pos=(1.55, 0.7, 0.15)), m["tabuas"])
    i = sc.ext_id("PackedScene", "res://assets/itens/bolsa.glb")
    sc.raw('[node name="Bolsa" parent="." instance=ExtResource(%s)]\ntransform = %s\n' % (
        i, xform(yaw=0.4, scale=0.9, pos=(-0.5, 1.23, 0.2))))
    glass = sc.sub_res("SphereMesh", "Vidro", [("radius", "0.11"), ("height", "0.24"), ("radial_segments", "10"),
                                                ("rings", "5")])
    warm = sc.sub_res("StandardMaterial3D", "Chama", [("albedo_color", "Color(0.85, 0.6, 0.32, 1)"),
                                                       ("emission_enabled", "true"),
                                                       ("emission", "Color(0.9, 0.55, 0.25, 1)"),
                                                       ("emission_energy_multiplier", "0.25"),
                                                       ("roughness", "0.4")])
    sc.mesh("Lanterna", glass, xform(pos=(1.0, 2.3, 0.62)), warm, shadow=False)
    sc.raw('[node name="Luz" type="OmniLight3D" parent="."]\ntransform = %s\nlight_color = Color(1, 0.72, 0.42, 1)\n'
           'light_energy = 1.4\nomni_range = 7.0\nshadow_enabled = false\n' % xform(pos=(1.0, 2.2, 0.62)))
    return sc


def finish(sc):
    # Material overrides of the instanced ruins: an editable child path is not stable, so the whole
    # instance gets the override through a wrapper script-free approach: the ruins' only mesh child
    # is named after the model; set it with an "editable" override node.
    text = sc.text()
    return text


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "pedra_lavrada.tres"), "w", encoding="utf-8") as f:
        f.write(stone_mat_text())
    with open(os.path.join(OUT, "agua_evento.tres"), "w", encoding="utf-8") as f:
        f.write(water_mat_text())
    for fn, name in [(circle, "circulo_mare"), (altar, "altar_cobica"), (well, "poco_calmo"),
                     (statue, "estatua_antiga"), (seal, "selo_chefe"), (challenge, "desafio_formacao"),
                     (merchant, "mercador_nevoa")]:
        sc = fn()
        with open(os.path.join(OUT, name + ".tscn"), "w", encoding="utf-8") as f:
            f.write(finish(sc))
        print("ok", name)


if __name__ == "__main__":
    main()
