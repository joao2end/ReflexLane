extends "res://tests/_support/contract_test.gd"
## D-131 (1): os projeteis dos inimigos nao mostram linha/faixa de trajeto no chao.
## Cobre o atirador, o Atordoador e o arco do Gosmento. Ficam: o projetil e o rastro dele, o
## aviso de disparo no proprio atirador (is_winding_up + animacao de ataque + emblema) e a marca
## de queda da gosma (area de impacto, nao trajeto). Contrato: tests/CONTRATO_d131_trajeto_alcance.md.
## O escape continua conferido pelos bots (D-105: tests/kiting/test_monstros_d105.gd, o bot le
## is_winding_up e os projeteis, nunca o no Telegraph).

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const ELO: String = "ouro"
const RANGED: String = "ranged"
const GOO: String = "goo"
const STUNNER: String = "stunner"
const TELEGRAPH: String = "Telegraph"
## Faixa no chao = geometria baixa (<= 0.25 m), comprida (>= 2 m) e fina (comprimento >= 4x a largura).
const STRIP_MAX_HEIGHT: float = 0.25
const STRIP_MIN_LENGTH: float = 2.0
const STRIP_MIN_ASPECT: float = 4.0
const MAX_SECONDS: float = 14.0
## Nos visiveis permitidos dentro de um projetil / de uma gosma em voo (por nome do no ou do ancestral).
const PROJECTILE_ALLOWED: PackedStringArray = ["ProjectileVfx", "Shadow", "Sphere"]
const GOO_ALLOWED: PackedStringArray = ["ProjectileVfx", "LandingMark", "Blob"]


func _frames(seconds: float) -> int:
	return int(round(seconds * float(Engine.physics_ticks_per_second)))


func _mode(type: String) -> Node:
	var p: Object = KitingSubmodes.params(ELO, "misto")
	var field: String = {RANGED: "ranged_attack_range", GOO: "goo_attack_range", STUNNER: "stun_attack_range"}[type]
	if p == null or not need_prop(p, field):
		return null
	var reach: float = float(p.get(field))
	var m: Node = spawn_mode(SCENE, {"elo": ELO, "player_pos": [0, 0, 0], "pickups": false,
		"enemies": [{"pos": [reach + 3.0, 0, 0], "type": type}], "enemies_passive": false})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_player", "get_enemies", "get_projectiles", "get_goo_throws"]:
		if not need_method(m, meth):
			return null
	return m


func _has_ancestor_named(n: Node, names: PackedStringArray, stop: Node) -> bool:
	var cur: Node = n
	while cur != null and cur != stop:
		if names.has(str(cur.name)):
			return true
		cur = cur.get_parent()
	return false


func _is_ground_strip(g: GeometryInstance3D) -> bool:
	var box: AABB = g.global_transform * g.get_aabb()
	var length: float = maxf(box.size.x, box.size.z)
	var width: float = maxf(minf(box.size.x, box.size.z), 0.01)
	return box.size.y <= STRIP_MAX_HEIGHT and length >= STRIP_MIN_LENGTH and length / width >= STRIP_MIN_ASPECT


func _visible_geometry(root: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		if g.is_visible_in_tree():
			out.append(g)
	return out


## O que, neste quadro, seria uma linha/faixa de trajeto (vazio = nada). Tres redes:
## (1) no "Telegraph" visivel em qualquer inimigo; (2) faixa comprida e baixa visivel num inimigo;
## (3) em projeteis e gosmas em voo, qualquer geometria visivel fora da lista do contrato.
func _path_nodes(m: Node) -> PackedStringArray:
	var bad: PackedStringArray = PackedStringArray()
	for e: Variant in m.call(&"get_enemies") as Array:
		var en: Node = e as Node
		if en == null:
			continue
		for n: Node in en.find_children(TELEGRAPH, "Node3D", true, false):
			if (n as Node3D).is_visible_in_tree():
				bad.append("%s/%s" % [en.name, n.name])
		for g: GeometryInstance3D in _visible_geometry(en):
			if _is_ground_strip(g):
				bad.append("%s/%s (faixa no chao)" % [en.name, g.name])
	for v: Variant in m.call(&"get_projectiles") as Array:
		var pr: Node = v as Node
		for g: GeometryInstance3D in _visible_geometry(pr):
			if not _has_ancestor_named(g, PROJECTILE_ALLOWED, pr):
				bad.append("projetil/%s" % g.name)
	for v: Variant in m.call(&"get_goo_throws") as Array:
		var gt: Node = v as Node
		for g: GeometryInstance3D in _visible_geometry(gt):
			if not _has_ancestor_named(g, GOO_ALLOWED, gt):
				bad.append("gosma/%s" % g.name)
	return bad


## Joga um ciclo inteiro (telegrafia, disparo, voo, acerto) conferindo todo quadro.
## Devolve {"winding", "flew", "path", "core", "trail", "mark", "emblem"}.
func _run_cycle(m: Node) -> Dictionary:
	var hero: Node3D = m.call(&"get_player") as Node3D
	hero.call(&"grant_invulnerability", 1.0e6)
	var seen: Dictionary = {"winding": false, "flew": false, "path": PackedStringArray(), "core": false,
		"trail": false, "mark": false, "emblem": true}
	var shooter: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	for i: int in _frames(MAX_SECONDS):
		await get_tree().physics_frame
		if not is_instance_valid(m):
			break
		if bool(shooter.call(&"is_winding_up")):
			seen["winding"] = true
			var emblem: Node3D = shooter.find_child("Emblem", true, false) as Node3D
			if emblem == null or not emblem.is_visible_in_tree():
				seen["emblem"] = false
		var bad: PackedStringArray = _path_nodes(m)
		var found: PackedStringArray = seen["path"]
		for b: String in bad:
			if not found.has(b):
				found.append(b)
		seen["path"] = found
		var shots: Array = m.call(&"get_projectiles") as Array
		var throws: Array = m.call(&"get_goo_throws") as Array
		for v: Variant in shots + throws:
			seen["flew"] = true
			var vfx: Node = (v as Node).find_child("ProjectileVfx", true, false)
			if vfx != null:
				if not _visible_geometry(vfx).is_empty():
					seen["core"] = true
				if vfx.find_child("Trail", true, false) != null:
					seen["trail"] = true
		for v: Variant in throws:
			var mk: Node3D = (v as Node).find_child("LandingMark", true, false) as Node3D
			if mk != null and mk.is_visible_in_tree() and not _visible_geometry(mk).is_empty():
				seen["mark"] = true
		if bool(seen["flew"]) and shots.is_empty() and throws.is_empty():
			break
	return seen


func _check_cycle(type: String) -> Dictionary:
	var m: Node = _mode(type)
	if m == null:
		return {}
	var seen: Dictionary = await _run_cycle(m)
	assert_true(bool(seen["winding"]), "%s: telegrafou (is_winding_up) no atirador" % type)
	assert_true(bool(seen["emblem"]), "%s: o aviso no proprio atirador (emblema) fica visivel na telegrafia" % type)
	assert_true(bool(seen["flew"]), "%s: disparou (sanidade do ciclo)" % type)
	assert_eq(seen["path"], PackedStringArray(),
		"D-131: %s sem linha/faixa de trajeto no chao em nenhum quadro do ciclo" % type)
	return seen


func test_atirador_sem_linha_de_trajeto_no_ciclo_inteiro() -> void:
	var seen: Dictionary = await _check_cycle(RANGED)
	if seen.is_empty():
		return
	assert_true(bool(seen["core"]), "o projetil do atirador continua visivel (bola de fogo)")
	assert_true(bool(seen["trail"]), "o rastro do projetil continua (no Trail do ProjectileVfx)")


func test_atordoador_sem_linha_de_trajeto_no_ciclo_inteiro() -> void:
	var seen: Dictionary = await _check_cycle(STUNNER)
	if seen.is_empty():
		return
	assert_true(bool(seen["core"]), "o projetil atordoante continua visivel")
	assert_true(bool(seen["trail"]), "o rastro do projetil atordoante continua")


func test_gosmento_sem_linha_de_trajeto_mas_com_a_marca_de_queda() -> void:
	var seen: Dictionary = await _check_cycle(GOO)
	if seen.is_empty():
		return
	assert_true(bool(seen["core"]), "a gosma em voo continua visivel (blob com rastro)")
	assert_true(bool(seen["mark"]), "a marca da area de queda continua (area de impacto, nao trajeto; D-131)")


## O no Telegraph some do inimigo (ou nunca fica visivel): fora da telegrafia tambem.
func test_inimigos_a_distancia_nao_tem_telegraph_visivel_parados() -> void:
	for type: String in [RANGED, GOO, STUNNER]:
		var m: Node = _mode(type)
		if m == null:
			return
		await get_tree().physics_frame
		await get_tree().physics_frame
		for e: Variant in m.call(&"get_enemies") as Array:
			var tel: Node3D = (e as Node).find_child(TELEGRAPH, true, false) as Node3D
			assert_true(tel == null or not tel.is_visible_in_tree(), "%s: Telegraph ausente ou invisivel" % type)
