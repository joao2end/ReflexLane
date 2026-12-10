"""Lane tower (D-043, D-048) - PLACEHOLDER.

TODO(D-043): replace with a turret from the Quaternius "Steampunk Turret Pack" (CC0)
in art/vendor/quaternius/turrets/ once it is downloaded (the Google Drive folder
answered "Quota exceeded" to non-interactive downloads). Until then this is a
simple original tower: octagonal stone base, a tapering column, a platform and a
floating crystal that fires the projectiles. Static (no rig); the game draws the
team color (ground ring) and the projectile.

Kind "efeito": the asset guardrail only knows personagem/inimigo/minion/
calibracao/efeito, and a static structure needs no animations.
"""
import math

import bmesh
import bpy

META = {
    "name": "torre",
    "kind": "efeito",
    # Same budget as an enemy (D-042).
    "budget": {"tris": 8000, "bones": 0, "materials": 4},
    "height": [2.6, 3.6],
    "source": "TODO(D-043): placeholder original (art/blender/assets/torre.py); trocar pelo "
              "Quaternius Steampunk Turret Pack quando o download do Google Drive funcionar",
}

SIDES = 8


def _frustum(rl, name, r_bottom, r_top, z0, z1, material, sides=SIDES):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides,
                          radius1=r_bottom, radius2=r_top, depth=z1 - z0)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = (0, 0, (z0 + z1) * 0.5)
    obj.data.materials.append(material)
    return obj


def build(rl):
    stone = rl.mat("neutro_claro", roughness=0.85, name="stone")
    trim = rl.mat("cristal_base", roughness=0.35, metallic=0.7, name="trim")
    core = rl.mat("cristal_base", emission_key="cristal_base", emission=1.2, roughness=0.2, name="core")
    dark = rl.mat("neutro_escuro", roughness=0.7, name="dark")

    parts = [
        _frustum(rl, "plinth", 1.0, 0.92, 0.0, 0.3, stone),
        _frustum(rl, "plinth_trim", 0.9, 0.9, 0.3, 0.38, trim),
        _frustum(rl, "column", 0.62, 0.46, 0.38, 1.9, stone),
        _frustum(rl, "band", 0.52, 0.52, 1.1, 1.2, dark),
        _frustum(rl, "collar", 0.5, 0.78, 1.9, 2.1, trim),
        _frustum(rl, "platform", 0.78, 0.7, 2.1, 2.25, dark),
    ]
    # Four short prongs holding the crystal.
    for i in range(4):
        a = i * math.pi * 0.5 + math.pi * 0.25
        p = rl.crystal(f"prong{i}", height=0.45, radius=0.07, sides=4,
                       location=(0.5 * math.cos(a), 0.5 * math.sin(a), 2.25),
                       rotation=(0.35 * math.sin(a), -0.35 * math.cos(a), 0), material=trim, tip_ratio=0.1)
        parts.append(p)
    parts.append(rl.crystal("core", height=0.6, radius=0.28, sides=6, location=(0, 0, 2.55),
                            material=core, tip_ratio=0.6))
    return rl.join("torre", parts)
