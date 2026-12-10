"""Inimigo do kiting: Imp do Bestiary da Quaternius (D-040, D-042).
Variacao de cor 1 (textura embutida no .glb). Reduzido para <= 8.000 triangulos e
animado com a Universal Animation Library (retarget em vendor.retarget)."""
import vendor

META = {
    "name": "imp",
    "kind": "inimigo",
    "source": "quaternius:bestiary (Imp, cor 1) + quaternius:universal_animation_library (UAL1_Standard)",
    "budget": {"tris": 8000, "bones": 65, "materials": 3},
}
CLIPS = {
    "idle": "Idle_Loop",
    "walk": "Walk_Loop",
    "attack": "Sword_Attack",
    "hit": "Hit_Chest",
    "death": "Death01",
}


def build(rl):
    arm, meshes = vendor.import_gltf(vendor.path("bestiary", "Imp.glb"))
    arm.name = "Imp"
    body = vendor.join(meshes, "Imp")
    mat = next(s.material for s in body.material_slots if s.material is not None)
    vendor.merge_materials(body, mat)
    vendor.cleanup_materials([body])
    mat.name = "Imp"
    vendor.tag_vendor(mat, "quaternius:bestiary")
    vendor.finish(arm, [body], META["budget"]["tris"])
    vendor.add_clips(rl, arm, CLIPS, hit_fraction=0.45)
    return arm
