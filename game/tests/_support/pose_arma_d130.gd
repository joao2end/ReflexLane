extends RefCounted
## D-130: medidas da arma na mao da heroina a partir das transformacoes globais (apoio dos
## testes `tests/arte/test_arma_na_mao_d130.gd` e da cena de capturas `tests/visual/d130_poses.tscn`).
## Contrato: tests/CONTRATO_arma_na_mao_d130.md. Nao e teste (nao comeca com test_).
##
## Tudo e medido com a pose ATUAL do esqueleto: a transformacao do modelo da arma e recomposta a
## partir do osso (Skeleton3D.global_transform * get_bone_global_pose(hand_r)) e da posicao do
## modelo relativa ao BoneAttachment3D, porque o BoneAttachment3D so acompanha o osso quando o
## esqueleto avisa (mesma conta do HeroFx._muzzle_now, D-126).

const HAND_BONE: String = "hand_r"
## Osso do peito: o "plano do corpo" passa por ele, perpendicular a frente da heroina.
const CHEST_BONE: String = "spine_03"
const CHEST_FALLBACK: String = "spine_02"
const SLOT_NODE: String = "ArmaNaMao"
const MUZZLE_NODE: String = "Boca"
const GRIP_KEY: String = "grip"


static func skeleton(p: Node) -> Skeleton3D:
	return p.find_child("Skeleton3D", true, false) as Skeleton3D


static func bone_pos(sk: Skeleton3D, bone: String) -> Vector3:
	var i: int = sk.find_bone(bone)
	if i < 0:
		return Vector3.INF
	return (sk.global_transform * sk.get_bone_global_pose(i)).origin


static func chest_pos(sk: Skeleton3D) -> Vector3:
	var c: Vector3 = bone_pos(sk, CHEST_BONE)
	return c if c.is_finite() else bone_pos(sk, CHEST_FALLBACK)


## Frente da heroina no chao (unitaria): o eixo +Z do no "Model" (o modelo olha para +Z e
## UnitModel.face() so gira em Y).
static func facing(p: Node) -> Vector3:
	var model: Node3D = p.find_child("Model", false, false) as Node3D
	var z: Vector3 = model.global_basis.z if model != null else Vector3.FORWARD
	z.y = 0.0
	return z.normalized() if z.length_squared() > 1e-6 else Vector3(0.0, 0.0, 1.0)


## Modelo da arma visivel no ArmaNaMao (null se nao houver).
static func held_model(p: Node) -> Node3D:
	var slot: Node3D = p.find_child(SLOT_NODE, true, false) as Node3D
	if slot == null:
		return null
	for c: Node in slot.get_children():
		var n: Node3D = c as Node3D
		if n != null and n.visible and n.has_meta("arma"):
			return n
	return null


static func _attachment_of(n: Node) -> BoneAttachment3D:
	var cur: Node = n
	while cur != null:
		if cur is BoneAttachment3D:
			return cur as BoneAttachment3D
		cur = cur.get_parent()
	return null


## Transformacao global de `n` (sob o BoneAttachment3D da mao) com a pose atual do esqueleto.
static func posed(n: Node3D) -> Transform3D:
	var att: BoneAttachment3D = _attachment_of(n)
	var sk: Skeleton3D = att.get_parent() as Skeleton3D if att != null else null
	if sk == null or att.get_bone_idx() < 0:
		return n.global_transform
	var bone: Transform3D = sk.global_transform * sk.get_bone_global_pose(att.get_bone_idx())
	return bone * (att.global_transform.affine_inverse() * n.global_transform)


static func meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		out.append(c as MeshInstance3D)
	return out


## Vertices (pontos das faces) da arma, globais, com a pose atual.
static func vertices(model: Node3D) -> PackedVector3Array:
	var out: PackedVector3Array = []
	var root_inv: Transform3D = model.global_transform.affine_inverse()
	var root_posed: Transform3D = posed(model)
	for mi: MeshInstance3D in meshes(model):
		if mi.mesh == null:
			continue
		var t: Transform3D = root_posed * (root_inv * mi.global_transform)
		for v: Vector3 in mi.mesh.get_faces():
			out.append(t * v)
	return out


static func aabb_of(points: PackedVector3Array) -> AABB:
	if points.is_empty():
		return AABB()
	var box: AABB = AABB(points[0], Vector3.ZERO)
	for v: Vector3 in points:
		box = box.expand(v)
	return box


## AABB do modelo no espaco do proprio .glb (sem a transformacao da raiz).
static func local_aabb(model: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for mi: MeshInstance3D in meshes(model):
		if mi.mesh == null:
			continue
		var t: Transform3D = Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != model:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b: AABB = t * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Eixo longo do modelo (maior lado da caixa local), global e unitario, com a pose atual.
static func long_axis(model: Node3D) -> Vector3:
	var s: Vector3 = local_aabb(model).size
	var local: Vector3 = Vector3.RIGHT
	if s.y >= s.x and s.y >= s.z:
		local = Vector3.UP
	elif s.z >= s.x and s.z >= s.y:
		local = Vector3.BACK
	return (posed(model).basis * local).normalized()


## Distancia de `point` a superficie da arma (triangulos, nao so vertices), com a pose atual.
static func surface_distance(model: Node3D, point: Vector3) -> float:
	var best: float = INF
	var v: PackedVector3Array = vertices(model)
	var i: int = 0
	while i + 2 < v.size():
		best = minf(best, closest_on_triangle(point, v[i], v[i + 1], v[i + 2]).distance_to(point))
		i += 3
	return best


## Ponto do triangulo abc mais perto de p (Ericson, Real-Time Collision Detection 5.1.5).
static func closest_on_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var ac: Vector3 = c - a
	var ap: Vector3 = p - a
	var d1: float = ab.dot(ap)
	var d2: float = ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp: Vector3 = p - b
	var d3: float = ab.dot(bp)
	var d4: float = ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc: float = d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp: Vector3 = p - c
	var d5: float = ab.dot(cp)
	var d6: float = ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb: float = d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va: float = d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var denom: float = 1.0 / (va + vb + vc)
	return a + ab * (vb * denom) + ac * (vc * denom)


## Ponto de empunhadura global: `grip` dos dados (espaco local do .glb) levado pela pose atual.
static func grip_global(model: Node3D, grip: Vector3) -> Vector3:
	return posed(model) * grip


static func muzzle_global(model: Node3D) -> Vector3:
	var b: Node3D = model.get_node_or_null(MUZZLE_NODE) as Node3D
	return posed(model) * b.position if b != null else Vector3.INF


## Uma linha com todas as medidas (para o relatorio e para as mensagens dos testes).
static func describe(p: Node, aim: Vector3 = Vector3.ZERO) -> Dictionary:
	var sk: Skeleton3D = skeleton(p)
	var model: Node3D = held_model(p)
	var out: Dictionary = {}
	if sk == null or model == null:
		return out
	var f: Vector3 = facing(p)
	var dir: Vector3 = aim if aim.length_squared() > 1e-6 else f
	var hand: Vector3 = bone_pos(sk, HAND_BONE)
	var chest: Vector3 = chest_pos(sk)
	var verts: PackedVector3Array = vertices(model)
	var box: AABB = aabb_of(verts)
	var boca: Vector3 = muzzle_global(model)
	var right: Vector3 = Vector3.UP.cross(f).normalized() * -1.0
	var far_w: float = -INF
	for v: Vector3 in verts:
		far_w = maxf(far_w, (v - chest).dot(dir))
	out["hand_fwd"] = (hand - chest).dot(f)
	out["hand_side"] = (hand - chest).dot(right)
	out["hand_up"] = hand.y - chest.y
	out["center_fwd"] = (box.get_center() - chest).dot(f)
	out["center_side"] = (box.get_center() - chest).dot(right)
	out["center_up"] = box.get_center().y - chest.y
	out["hand_to_surface"] = surface_distance(model, hand)
	out["boca_fwd"] = (boca - chest).dot(dir)
	out["hand_aim"] = (hand - chest).dot(dir)
	out["far_weapon_aim"] = far_w
	var ax: Vector3 = long_axis(model)
	out["axis_up"] = ax.y
	out["axis_fwd"] = ax.dot(f)
	var tip: Vector3 = (boca - hand).normalized()
	out["tip_up"] = tip.y
	out["tip_fwd"] = tip.dot(f)
	return out


static func fmt(d: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k: Variant in d:
		parts.append("%s=%.2f" % [k, float(d[k])])
	return " ".join(parts)
