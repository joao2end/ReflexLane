"""Calibration asset: validates the Blender -> glTF -> Godot pipeline.
A goo blob with a crystal crown and two leaves, 3-bone rig, idle + attack.
Not a game character (kind "calibracao")."""
import math

META = {
    "name": "calibracao",
    "kind": "calibracao",
    "budget": {"tris": 1500, "bones": 8, "materials": 3},
    "height": [0.8, 2.0],
}


def build(rl):
    goo = rl.mat("agua_base", emission_key="agua_acento", emission=0.6, roughness=0.15, name="goo")
    cry = rl.mat("cristal_base", emission_key="cristal_base", emission=1.5, roughness=0.2, metallic=0.1, name="crystal")
    plant = rl.mat("planta_base", roughness=0.7, name="plant")

    body = rl.blob("body", radius=0.5, location=(0, 0, 0.58), material=goo, squash=1.15, seed=3)
    spikes = [
        rl.crystal(f"spike{i}", height=0.45 - 0.08 * (i % 2), radius=0.09,
                   location=(0.18 * math.cos(i * 2.1), 0.18 * math.sin(i * 2.1), 1.0),
                   rotation=(0.35 * math.sin(i * 2.1), -0.35 * math.cos(i * 2.1), 0), material=cry)
        for i in range(3)
    ]
    leaves = [
        rl.leaf(f"leaf{i}", length=0.45, location=(0, 0, 0.45), rotation=(0.3, 0, i * math.pi), material=plant)
        for i in range(2)
    ]
    mesh = rl.join("calibracao", [body] + spikes + leaves)

    arm = rl.armature("rig", [
        ("root", (0, 0, 0), (0, 0, 0.3), None),
        ("body", (0, 0, 0.3), (0, 0, 0.9), "root"),
        ("crown", (0, 0, 0.9), (0, 0, 1.4), "body"),
    ])
    rl.skin_nearest(mesh, arm)

    rl.animate(arm, "idle", 30, {
        "body": {1: {}, 15: {"loc": (0, 0.04, 0), "scale": (1.04, 0.96, 1.04)}, 30: {}},
        "crown": {1: {}, 15: {"rot": (0, 0.15, 0)}, 30: {}},
    })
    rl.animate(arm, "attack", 18, {
        "body": {1: {}, 5: {"loc": (0, -0.05, 0.08), "scale": (1.1, 0.85, 1.1)},
                 8: {"loc": (0, 0.05, -0.25), "scale": (0.9, 1.15, 0.9)}, 18: {}},
        "crown": {1: {}, 8: {"rot": (0.6, 0, 0)}, 18: {}},
    }, events={"hit": 8}, loop=False)
    return arm
