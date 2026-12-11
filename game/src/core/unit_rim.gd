class_name UnitRim
extends RefCounted
## D-076: rim light on the units, done by the material (no extra light: D-063 keeps a
## single DirectionalLight3D). The .glb materials are shared by every instance of a
## model, so turning the rim on in place costs nothing per unit or per frame; it runs
## once per material (the rest are skipped). Stealth ghost variants are duplicated from
## these materials, so they keep the rim. Numbers: GraphicsParams.rim_amount/rim_tint.


## Turns the rim on in every BaseMaterial3D visible under `root` (surface overrides,
## else the mesh's own materials). Non-BaseMaterial3D materials are left alone.
static func apply(root: Node) -> void:
	var p: GraphicsParams = GraphicsParams.get_params()
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		if mi.material_override != null:
			set_rim(mi.material_override, p)
			continue
		for si: int in mi.mesh.get_surface_count():
			set_rim(mi.get_active_material(si), p)


static func set_rim(mat: Material, p: GraphicsParams) -> void:
	var b: BaseMaterial3D = mat as BaseMaterial3D
	if b == null or (b.rim_enabled and b.rim == p.rim_amount and b.rim_tint == p.rim_tint):
		return
	b.rim_enabled = true
	b.rim = p.rim_amount
	b.rim_tint = p.rim_tint
