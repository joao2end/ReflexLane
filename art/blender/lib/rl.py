"""Reflex Lane asset helpers for Blender (bpy). Used by art/blender/assets/*.py.

Rules (see playbook/blender.md):
- Every material comes from mat(palette_key, ...) so colors stay in art/palette.json.
- Every animation comes from animate(...) so names and events are exported.
- Everything is deterministic (fixed seeds), so a rebuild gives the same model.
"""
import json
import math
import os
import random

import bpy
import bmesh
from mathutils import Vector, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
PALETTE_PATH = os.path.join(ROOT, "art", "palette.json")

with open(PALETTE_PATH, encoding="utf-8") as _f:
    PALETTE = json.load(_f)

FPS = 30
EVENTS = {}  # animation name -> {event name: frame}


# ---------------------------------------------------------------- scene

def reset():
    """Empty scene with 30 fps, meters, no default objects."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scn = bpy.context.scene
    scn.render.fps = FPS
    scn.unit_settings.system = "METRIC"
    EVENTS.clear()
    random.seed(1337)
    return scn


def _link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------- color

def hex_to_srgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def palette_linear(key):
    if key not in PALETTE["colors"]:
        raise KeyError(f"cor '{key}' nao existe em art/palette.json")
    return tuple(srgb_to_linear(c) for c in hex_to_srgb(PALETTE["colors"][key]))


def mat(key, emission_key=None, emission=0.0, roughness=0.5, metallic=0.0, name=None):
    """Principled material from palette colors. Tagged for validation."""
    m = bpy.data.materials.new(name or f"{key}{'_' + emission_key if emission_key else ''}")
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    r, g, b = palette_linear(key)
    bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_key and emission > 0:
        er, eg, eb = palette_linear(emission_key)
        bsdf.inputs["Emission Color"].default_value = (er, eg, eb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    m["rl_palette"] = key
    if emission_key:
        m["rl_palette_emission"] = emission_key
    m.diffuse_color = (r, g, b, 1.0)
    return m


def _assign(obj, material):
    obj.data.materials.clear()
    obj.data.materials.append(material)
    return obj


# ---------------------------------------------------------------- shapes

def blob(name, radius=0.5, location=(0, 0, 0), material=None, segments=16, rings=10,
         wobble=0.08, squash=1.0, seed=1):
    """Goo-like blob: low-poly sphere with deterministic wobble, smooth shaded."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius)
    rnd = random.Random(seed)
    for v in bm.verts:
        n = v.co.normalized()
        v.co += n * (rnd.uniform(-wobble, wobble) * radius)
        v.co.z *= squash
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = _link(bpy.data.objects.new(name, mesh))
    obj.location = location
    if material:
        _assign(obj, material)
    return obj


def crystal(name, height=0.6, radius=0.15, sides=6, location=(0, 0, 0), rotation=(0, 0, 0),
            material=None, tip_ratio=0.35):
    """Faceted bipyramid crystal, flat shaded (hard edges read well from iso camera)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    top = bm.verts.new((0, 0, height))
    bottom = bm.verts.new((0, 0, -height * tip_ratio))
    ring = [bm.verts.new((radius * math.cos(2 * math.pi * i / sides),
                          radius * math.sin(2 * math.pi * i / sides), 0)) for i in range(sides)]
    for i in range(sides):
        a, b = ring[i], ring[(i + 1) % sides]
        bm.faces.new((a, b, top))
        bm.faces.new((b, a, bottom))
    bm.to_mesh(mesh)
    bm.free()
    obj = _link(bpy.data.objects.new(name, mesh))
    obj.location = location
    obj.rotation_euler = Euler(rotation)
    if material:
        _assign(obj, material)
    return obj


def leaf(name, length=0.5, width=0.18, curl=0.15, location=(0, 0, 0), rotation=(0, 0, 0),
         material=None, segments=4):
    """Simple curved leaf strip (double sided via two faces per quad)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rows = []
    for i in range(segments + 1):
        t = i / segments
        w = width * math.sin(math.pi * t) * 0.5 + 0.005
        z = curl * (t ** 2)
        rows.append((bm.verts.new((-w, t * length, z)), bm.verts.new((w, t * length, z))))
    for i in range(segments):
        a, b = rows[i]
        c, d = rows[i + 1]
        bm.faces.new((a, b, d, c))
    bm.to_mesh(mesh)
    bm.free()
    obj = _link(bpy.data.objects.new(name, mesh))
    obj.location = location
    obj.rotation_euler = Euler(rotation)
    if material:
        _assign(obj, material)
    return obj


def join(name, objects):
    """Joins objects into one mesh (fewer draw calls in Godot)."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    return obj


# ---------------------------------------------------------------- rig

def armature(name, bones):
    """bones: list of (bone_name, head(xyz), tail(xyz), parent_name or None)."""
    data = bpy.data.armatures.new(name)
    obj = _link(bpy.data.objects.new(name, data))
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for bname, head, tail, parent in bones:
        eb = data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        if parent:
            eb.parent = made[parent]
        made[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def skin_nearest(mesh_obj, arm_obj, falloff=0.25):
    """Deterministic skinning: each vertex weighted by distance to bone segments."""
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj
    mw = mesh_obj.matrix_world
    bones = [(b.name, arm_obj.matrix_world @ b.head_local, arm_obj.matrix_world @ b.tail_local)
             for b in arm_obj.data.bones]
    groups = {n: mesh_obj.vertex_groups.new(name=n) for n, _, _ in bones}
    for v in mesh_obj.data.vertices:
        p = mw @ v.co
        dists = []
        for n, h, t in bones:
            seg = t - h
            k = max(0.0, min(1.0, (p - h).dot(seg) / max(seg.length_squared, 1e-9)))
            dists.append((n, (p - (h + seg * k)).length))
        dists.sort(key=lambda x: x[1])
        best = dists[0][1]
        ws = [(n, 1.0 / (1e-4 + d)) for n, d in dists[:2] if d <= best + falloff]
        total = sum(w for _, w in ws)
        for n, w in ws:
            groups[n].add([v.index], w / total, "REPLACE")


def animate(arm_obj, anim_name, length, keys, events=None, loop=True):
    """Creates one animation as an NLA track named anim_name.

    keys: {bone: {frame: {"loc": (x,y,z), "rot": (x,y,z) euler radians, "scale": (x,y,z)}}}
    events: {"hit": frame}  -> exported in the asset manifest (e.g. attack impact frame).
    """
    ad = arm_obj.animation_data or arm_obj.animation_data_create()
    act = bpy.data.actions.new(anim_name)
    act.use_fake_user = True
    ad.action = act
    for bname, frames in keys.items():
        pb = arm_obj.pose.bones[bname]
        pb.rotation_mode = "XYZ"
        for frame, tr in sorted(frames.items()):
            pb.location = tr.get("loc", (0, 0, 0))
            pb.rotation_euler = tr.get("rot", (0, 0, 0))
            pb.scale = tr.get("scale", (1, 1, 1))
            for path in ("location", "rotation_euler", "scale"):
                pb.keyframe_insert(path, frame=frame)
    # reset pose so the next animation starts clean
    for pb in arm_obj.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)
    track = ad.nla_tracks.new()
    track.name = anim_name
    strip = track.strips.new(anim_name, 1, act)
    strip.name = anim_name
    if hasattr(strip, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
        strip.action_slot = act.slots[0]
    ad.action = None
    act["rl_loop"] = bool(loop)
    act["rl_length"] = length
    EVENTS[anim_name] = dict(events or {})
    return act
