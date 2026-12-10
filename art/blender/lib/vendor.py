"""Helpers for vendor (Quaternius) models: import, texture fix-up, decimate and
animation retarget from the Universal Animation Library (D-040, D-041, D-042).

Rules:
- Vendor models keep their own textures (D-042). Their materials are tagged with
  "rl_vendor" (source pack) instead of "rl_palette"; build.py validates them by that tag.
- The project palette (D-019) applies to the team indicator (blue/red ground ring,
  drawn by the game) and effects, never to the vendor textures.
- Everything is deterministic: same files in, same model out.
"""
import logging
import os

import bpy
from mathutils import Quaternion, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
VENDOR = os.path.join(ROOT, "art", "vendor", "quaternius")
UAL = os.path.join(VENDOR, "animation_library", "UAL1_Standard.glb")


def path(*parts):
    return os.path.join(VENDOR, *parts)


# ---------------------------------------------------------------- import

def import_gltf(filepath):
    """Imports a glTF/glb. Returns (armature, [meshes]). Drops the importer's bone-shape helper."""
    before = set(bpy.data.objects)
    # Some vendor .gltf files point at textures under another path/name (fixed by
    # fix_images); the importer logs those to stderr, which scripts/assets.ps1 treats
    # as a failure. Silence the importer's logging while importing.
    logging.disable(logging.CRITICAL)
    try:
        bpy.ops.import_scene.gltf(filepath=filepath)
    finally:
        logging.disable(logging.NOTSET)
    new = [o for o in bpy.data.objects if o not in before]
    arm = next((o for o in new if o.type == "ARMATURE"), None)
    meshes = []
    for o in new:
        if o.type == "MESH" and o.parent is arm and arm is not None:
            meshes.append(o)
        elif o.type == "MESH":
            bpy.data.objects.remove(o)
    return arm, meshes


def fix_images(subst=None):
    """Repoints images whose file is missing: same name under Textures/, or a substitute.
    subst: {"missing basename fragment": "replacement fragment"}."""
    subst = subst or {}
    for img in bpy.data.images:
        if img.packed_file is not None or not img.filepath:
            continue
        fp = bpy.path.abspath(img.filepath)
        if os.path.exists(fp):
            continue
        d, base = os.path.split(fp)
        candidates = [base, base.replace("_png.png", ".png")]
        for a, b in subst.items():
            candidates += [c.replace(a, b) for c in list(candidates)]
        for c in candidates:
            for folder in (d, os.path.join(d, "Textures")):
                cand = os.path.join(folder, c)
                if os.path.exists(cand):
                    img.filepath = cand
                    img.reload()
                    break
            else:
                continue
            break
        else:
            raise FileNotFoundError(f"textura do vendor nao encontrada: {fp}")


def tag_vendor(material, source):
    """Marks a vendor material (keeps its textures, D-042)."""
    material["rl_vendor"] = source
    return material


def rebind(mesh, arm):
    """Skins `mesh` to `arm` (same Quaternius rig, same rest pose)."""
    mesh.parent = arm
    mesh.matrix_parent_inverse.identity()
    for m in mesh.modifiers:
        if m.type == "ARMATURE":
            m.object = arm


def remove_armature(arm):
    data = arm.data
    bpy.data.objects.remove(arm)
    if data.users == 0:
        bpy.data.armatures.remove(data)


def keep_faces_weighted_to(mesh, bones, min_weight=0.5):
    """Deletes faces whose vertices are not mostly skinned to `bones` (e.g. keep only the head)."""
    idx = {mesh.vertex_groups[b].index for b in bones if b in mesh.vertex_groups}
    keep = []
    for v in mesh.data.vertices:
        w = sum(g.weight for g in v.groups if g.group in idx)
        keep.append(w >= min_weight)
    _select_only(mesh)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for p in mesh.data.polygons:
        p.select = not all(keep[i] for i in p.vertices)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.delete(type="FACE")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.delete_loose()
    bpy.ops.object.mode_set(mode="OBJECT")


def join(meshes, name):
    """Joins meshes (same armature) into one object (fewer draw calls)."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    return obj


def merge_materials(mesh, keep):
    """Every slot of `mesh` whose name starts with `keep`'s base name points to `keep`."""
    base = keep.name.split(".")[0]
    for slot in mesh.material_slots:
        if slot.material is not None and slot.material.name.split(".")[0] == base:
            slot.material = keep


def replace_material(mesh, old_base, new):
    for slot in mesh.material_slots:
        if slot.material is not None and slot.material.name.split(".")[0] == old_base:
            slot.material = new


def cleanup_materials(meshes):
    """Removes duplicate/empty slots so each material appears once per mesh."""
    for o in meshes:
        first = {}
        remap = []
        for i, slot in enumerate(o.material_slots):
            remap.append(first.setdefault(slot.material.name if slot.material else "", i))
        for p in o.data.polygons:
            p.material_index = remap[p.material_index]
        _select_only(o)
        bpy.ops.object.material_slot_remove_unused()
    for m in list(bpy.data.materials):
        if m.users == 0:
            bpy.data.materials.remove(m)


def _select_only(obj):
    if bpy.context.object is not None and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


# ---------------------------------------------------------------- decimate

def tris(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def decimate_to(meshes, target):
    """Collapse-decimates every mesh by the same ratio so the total fits `target` triangles.
    Applied for real (build.py exports with export_apply=False). Returns the final total."""
    for o in meshes:
        if o.data.shape_keys is not None:
            _select_only(o)
            bpy.ops.object.shape_key_remove(all=True)
    total = sum(tris(o) for o in meshes)
    for _ in range(6):
        if total <= target:
            break
        for o in meshes:
            _select_only(o)
            mod = o.modifiers.new("Decimate", "DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = target / total * 0.98
            mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
            bpy.ops.object.modifier_apply(modifier=mod.name)
        total = sum(tris(o) for o in meshes)
    return total


# ---------------------------------------------------------------- animation

def _fcurves(action):
    if hasattr(action, "fcurves"):
        return list(action.fcurves)
    out = []
    for layer in action.layers:
        for strip in layer.strips:
            for cb in strip.channelbags:
                out.extend(cb.fcurves)
    return out


def _bone_of(data_path):
    return data_path.split('"')[1] if data_path.startswith("pose.bones[") else None


def _sample(action):
    """{bone: {"rot": [fcurve x4], "loc": [fcurve x3]}} of a UAL action."""
    out = {}
    for fc in _fcurves(action):
        b = _bone_of(fc.data_path)
        if b is None:
            continue
        prop = fc.data_path.rsplit(".", 1)[1]
        entry = out.setdefault(b, {"rot": [None] * 4, "loc": [None] * 3})
        if prop == "rotation_quaternion":
            entry["rot"][fc.array_index] = fc
        elif prop == "location":
            entry["loc"][fc.array_index] = fc
    return out


def _eval_q(curves, frame, default):
    if any(c is None for c in curves):
        return default.copy()
    return Quaternion([c.evaluate(frame) for c in curves]).normalized()


def _eval_v(curves, frame):
    return Vector([c.evaluate(frame) if c is not None else 0.0 for c in curves])


def _new_action(name, arm):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    slot = act.slots.new(id_type="OBJECT", name=arm.name)
    layer = act.layers.new("Layer")
    strip = layer.strips.new(type="KEYFRAME")
    return act, slot, strip.channelbag(slot, ensure=True)


def _write(cb, data_path, index, frames, values):
    fc = cb.fcurves.new(data_path, index=index)
    fc.keyframe_points.add(len(frames))
    co = []
    for f, v in zip(frames, values):
        co += [f, v]
    fc.keyframe_points.foreach_set("co", co)
    for k in fc.keyframe_points:
        k.interpolation = "LINEAR"
    fc.update()


class Library:
    """The UAL source rig + its actions, imported once per build."""

    def __init__(self):
        before = set(bpy.data.actions)
        self.arm, meshes = import_gltf(UAL)
        self.actions = [a.name for a in bpy.data.actions if a not in before]
        for m in meshes:
            bpy.data.objects.remove(m)
        self.arm.hide_set(True)
        self.rest = {b.name: b.matrix_local.to_quaternion() for b in self.arm.data.bones}
        self.parent = {b.name: (b.parent.name if b.parent else None) for b in self.arm.data.bones}
        self.pelvis_h = self.arm.data.bones["pelvis"].head_local.z

    def remove(self):
        remove_armature(self.arm)
        self.arm = None
        return self.actions


def retarget(lib, arm, clip, name, start=None, end=None):
    """Copies UAL clip `clip` onto `arm` as NLA track `name`.

    The rigs share bone names but not rest orientations (the Imp/Puglin spines differ by
    up to ~60 deg), so rotations are moved in armature space: each bone gets the same
    armature-space rotation delta from rest as the source bone,
        L_tgt = Rt^-1 * Dp^-1 * D * Rt,   D = (source pose rot) * Rs^-1
    and the pelvis translation is scaled by the pelvis height ratio. Other location keys
    are dropped (they only restate the UAL bone offsets). Returns (action, frame count).
    """
    src = bpy.data.actions[clip]
    curves = _sample(src)
    f0, f1 = src.frame_range
    f0 = int(round(f0 if start is None else start))
    f1 = int(round(f1 if end is None else end))
    frames = list(range(f0, f1 + 1))
    tgt_rest = {b.name: b.matrix_local.to_quaternion() for b in arm.data.bones}
    tgt_parent = {b.name: (b.parent.name if b.parent else None) for b in arm.data.bones}
    scale = arm.data.bones["pelvis"].head_local.z / lib.pelvis_h

    # Source armature-space pose rotations per frame (parents before children).
    order = [b.name for b in lib.arm.data.bones]  # Blender keeps parents first
    rots = {n: [] for n in tgt_rest}
    pelvis_loc = []
    for f in frames:
        pose = {}
        for n in order:
            rs = lib.rest[n]
            c = curves.get(n)
            local = _eval_q(c["rot"], f, Quaternion()) if c else Quaternion()
            p = lib.parent[n]
            if p is None:
                pose[n] = rs @ local
            else:
                pose[n] = pose[p] @ lib.rest[p].inverted() @ rs @ local
        delta = {n: pose[n] @ lib.rest[n].inverted() for n in order}
        for n, rt in tgt_rest.items():
            d = delta.get(n, Quaternion())
            p = tgt_parent[n]
            dp = delta.get(p, Quaternion()) if p else Quaternion()
            q = rt.inverted() @ dp.inverted() @ d @ rt
            q.normalize()
            prev = rots[n][-1] if rots[n] else None
            if prev is not None and prev.dot(q) < 0.0:
                q.negate()
            rots[n].append(q)
        c = curves.get("pelvis")
        loc = _eval_v(c["loc"], f) if c else Vector()
        # source local offset -> armature space -> scaled -> target local
        arm_delta = lib.rest["pelvis"] @ loc
        pelvis_loc.append(tgt_rest["pelvis"].inverted() @ (arm_delta * scale))

    act, slot, cb = _new_action(name, arm)
    rel = [f - f0 + 1 for f in frames]
    for n, qs in rots.items():
        dp = f'pose.bones["{n}"].rotation_quaternion'
        for i in range(4):
            _write(cb, dp, i, rel, [q[i] for q in qs])
    for i in range(3):
        _write(cb, 'pose.bones["pelvis"].location', i, rel, [v[i] for v in pelvis_loc])

    ad = arm.animation_data or arm.animation_data_create()
    track = ad.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, act)
    strip.name = name
    if hasattr(strip, "action_slot"):
        strip.action_slot = slot
    ad.action = None
    return act, len(frames)


def drop_library_actions(names):
    for n in names:
        a = bpy.data.actions.get(n)
        if a is not None:
            bpy.data.actions.remove(a)


LOOPING = ("idle", "walk")


def add_clips(rl, arm, clips, hit_fraction=0.45):
    """clips: {project name: UAL clip}. Imports the UAL once, retargets every clip onto
    `arm` as NLA tracks, records the attack "hit" event and removes the UAL rig."""
    lib = Library()
    used = {}
    for name, clip in clips.items():
        act, n = retarget(lib, arm, clip, name)
        act["rl_loop"] = name in LOOPING
        act["rl_length"] = n
        act["rl_source_clip"] = clip
        events = {"hit": max(1, int(round(n * hit_fraction)))} if name == "attack" else {}
        rl.EVENTS[name] = events
        used[name] = clip
    drop_library_actions(lib.remove())
    return used


MAX_TEXTURE = 1024


def shrink_textures(size=MAX_TEXTURE):
    """Scales vendor textures down to `size` px (iso camera at ~1/4 screen; smaller glb/VRAM)."""
    for img in bpy.data.images:
        if img.users == 0 or img.size[0] <= size:
            continue
        w, h = img.size
        k = size / max(w, h)
        img.scale(max(1, int(w * k)), max(1, int(h * k)))


def finish(arm, meshes, budget_tris):
    """Decimates to the budget (with a small margin), shrinks textures and puts the feet on z = 0."""
    total = decimate_to(meshes, int(budget_tris * 0.97))
    shrink_textures()
    lo = min((o.matrix_world @ Vector(c)).z for o in meshes for c in o.bound_box)
    if abs(lo) > 0.001:
        arm.location.z -= lo
    return total
