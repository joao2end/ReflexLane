"""Minion do farm: Puglin do Bestiary da Quaternius (D-040, D-042).
Variacao de cor 1 (textura embutida no .glb). Reduzido para <= 4.000 triangulos e
animado com a Universal Animation Library (retarget em vendor.retarget)."""
import vendor

META = {
    "name": "puglin",
    "kind": "minion",
    "source": "quaternius:bestiary (Puglin, cor 1) + quaternius:universal_animation_library (UAL1_Standard)",
    "budget": {"tris": 4000, "bones": 65, "materials": 2},
}
CLIPS = {
    "idle": "Idle_Loop",
    "walk": "Walk_Loop",
    "attack": "Sword_Attack",
    "hit": "Hit_Chest",
    "death": "Death01",
}


def build(rl):
    arm, meshes = vendor.import_gltf(vendor.path("bestiary", "Puglin.glb"))
    arm.name = "Puglin"
    body = vendor.join(meshes, "Puglin")
    mat = next(s.material for s in body.material_slots if s.material is not None)
    vendor.merge_materials(body, mat)
    vendor.cleanup_materials([body])
    mat.name = "Puglin"
    vendor.tag_vendor(mat, "quaternius:bestiary")
    vendor.finish(arm, [body], META["budget"]["tris"])
    vendor.add_clips(rl, arm, CLIPS, hit_fraction=0.45)
    return arm
