"""Heroina jogavel: roupa Female_Ranger (Modular Character Outfits - Fantasy) + cabeca,
olhos, cabelo e sobrancelhas do Universal Base Characters, todos da Quaternius (D-041, D-042).

- Do Superhero_Female_FullBody fica so a cabeca (faces pesadas nos ossos Head/neck_01),
  como pede o Readme do pacote de roupas, para nao atravessar a roupa.
- A pele da cabeca usa o mesmo material da pele dos bracos da roupa (MI_Regular_Female):
  o UV da cabeca e o mesmo nos dois corpos base, e assim ficam 4 materiais (docs/arte.md).
- O cabelo/sobrancelha (MI_Hair_2) aponta para T_Hair_1, a unica textura de cabelo no repo.
- Reduzida para <= 15.000 triangulos e animada com a Universal Animation Library.
"""
import vendor

META = {
    "name": "heroina",
    "kind": "personagem",
    "source": "quaternius:outfits_fantasy (Female_Ranger) + quaternius:base_characters "
              "(cabeca Superhero_Female, Hair_Long, Eyebrows_Female) + "
              "quaternius:universal_animation_library (UAL1_Standard)",
    "budget": {"tris": 15000, "bones": 65, "materials": 4},
}
CLIPS = {
    "idle": "Idle_Loop",
    "walk": "Jog_Fwd_Loop",
    # D-130: estocada da mao direita (a da arma); o "hit" cai no pico da extensao.
    "attack": "Punch_Cross",
    "hit": "Hit_Chest",
    "death": "Death01",
    "cast_q": "Roll",
    "run": "Sprint_Loop",
    # D-091: jump off a ramp of the Reflexo road (takeoff, in the air, landing).
    "jump_start": "Jump_Start",
    # Not "jump_loop": the Godot importer strips a "_loop" suffix from clip names.
    "jump_air": "Jump_Loop",
    "jump_land": "Jump_Land",
}
HEAD_BONES = ("Head", "neck_01")
# D-130: pico da estocada do Punch_Cross (mao direita +0,68 m a frente do peito em 0,30-0,50 s de 1,0 s).
ATTACK_HIT_FRACTION = 0.4


def build(rl):
    arm, outfit = vendor.import_gltf(vendor.path("outfits_fantasy", "Female_Ranger.gltf"))
    arm.name = "Heroina"
    base_arm, base = vendor.import_gltf(vendor.path("base_characters", "Superhero_Female_FullBody.gltf"))
    hair_arm, hair = vendor.import_gltf(vendor.path("base_characters", "Hair_Long.gltf"))
    brow_arm, brows = vendor.import_gltf(vendor.path("base_characters", "Eyebrows_Female.gltf"))
    vendor.fix_images({"Hair_2": "Hair_1"})

    head = next(o for o in base if o.name.startswith("Superhero_Female"))
    eyes = next(o for o in base if o.name.startswith("Eyes"))
    for o in base:
        if o not in (head, eyes):
            vendor.bpy.data.objects.remove(o)
    vendor.keep_faces_weighted_to(head, HEAD_BONES)
    parts = outfit + [head, eyes] + hair + brows
    for o in parts:
        vendor.rebind(o, arm)
    for a in (base_arm, hair_arm, brow_arm):
        vendor.remove_armature(a)

    mats = vendor.bpy.data.materials
    skin = mats["MI_Regular_Female"]
    vendor.replace_material(head, "MI_Superhero_Female", skin)
    hair_mat = next(m for m in mats if m.name.startswith("MI_Hair_2"))
    for o in hair + brows:
        vendor.replace_material(o, "MI_Hair_2", hair_mat)

    body = vendor.join(parts, "Heroina")
    vendor.cleanup_materials([body])
    for m in body.data.materials:
        vendor.tag_vendor(m, "quaternius:outfits_fantasy+base_characters")
    vendor.finish(arm, [body], META["budget"]["tris"])
    vendor.add_clips(rl, arm, CLIPS, hit_fraction=ATTACK_HIT_FRACTION)
    return arm
