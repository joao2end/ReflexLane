extends "res://tests/_support/arsenal.gd"
## D-160: engasgo no PRIMEIRO uso de habilidades/efeitos e na entrada da partida.
## Contrato: tests/CONTRATO_engasgo_d160.md. Parte HEADLESS (o headless nao compila pipeline de GPU):
##   1. A partida entregue pela tela de carregamento ja chega pre-aquecida: is_prewarm_done() verdadeiro
##      na entrega (scene_requested) e nenhuma copia de pre-aquecimento (no ModePrewarm) na arvore do
##      modo em nenhum quadro jogavel. Hoje o Prewarm.attach roda no _ready do modo, ja com a partida
##      valendo: as ~30 compilacoes e os ~135 ms do quadro logo depois de "carregamento: fim" (D-150).
##   2. Cobertura do pre-aquecimento por efeito (o "registro"): cada efeito e provocado de verdade e todo
##      material/shader que aparece visivel durante a partida tem que estar coberto pelo que o
##      pre-aquecimento desenha (get_prewarm_list() expandida, Player.get_prewarmed_materials() ou o
##      que ja estava visivel na entrega). A falha lista, por efeito, o que faltou.
## A medida de verdade (compilacoes de pipeline e quadros > 33 ms) e a checagem renderizada
## tests/perf/engasgo_d160.tscn (shot.ps1), que este teste nao substitui.

const MODE_PATH: String = "res://src/modes/kiting/kiting_mode.tscn"
const FLOW_PATH: String = "res://src/ui/flow.gd"
const LOADING_PATH: String = "res://src/ui/carregamento.tscn"
const PREWARM_NODE: String = "ModePrewarm"
const SEED: int = 1001
const LEVEL: String = "facil"
const KILL: float = 1.0e9
const MAX_LOAD_FRAMES: int = 4000
const AFTER_HANDOVER_FRAMES: int = 30
## Quadros de fisica entre um efeito e o proximo (o efeito inteiro aparece e some).
const GAP: int = 45
const LONG_GAP: int = 120
## Inimigos parados perto da heroina (no alcance das armas e das habilidades).
const NEAR_ENEMIES: Array = [[4.0, 0.0, 0.0], [0.0, 0.0, 5.0], [-5.0, 0.0, -2.0], [3.0, 0.0, -4.0]]
## Propriedades que nao mudam a variante de shader de um material embutido.
const KEY_SKIP: PackedStringArray = ["render_priority", "resource_local_to_scene", "resource_name",
	"resource_path", "resource_scene_unique_id"]

var _root: Node
## Chaves (variante de shader) cobertas pelo pre-aquecimento.
var _covered: Dictionary = {}
## Chave -> "descricao (onde)" do que apareceu sem cobertura, por efeito: efeito -> {chave: texto}.
var _missing: Dictionary = {}
var _effect: String = "entrada"


# --- chave de variante de shader ---------------------------------------------------

## Pipelines nascem por variante de shader, nao por instancia de material: ShaderMaterial = o Shader;
## material embutido (BaseMaterial3D, ParticleProcessMaterial, CanvasItemMaterial...) = classe + todas
## as opcoes inteiras/booleanas gravadas (modo de transparencia, sombreamento, flags, recursos ligados).
static func shader_key(mat: Material) -> Variant:
	var sm: ShaderMaterial = mat as ShaderMaterial
	if sm != null:
		return sm.shader if sm.shader != null else mat
	var parts: PackedStringArray = [mat.get_class()]
	for p: Dictionary in mat.get_property_list():
		if (int(p["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var n: String = str(p["name"])
		if KEY_SKIP.has(n):
			continue
		var t: int = int(p["type"])
		if t == TYPE_BOOL or t == TYPE_INT:
			parts.append("%s=%s" % [n, str(mat.get(n))])
	return "|".join(parts)


static func describe(mat: Material) -> String:
	var sm: ShaderMaterial = mat as ShaderMaterial
	if sm != null:
		return "ShaderMaterial(%s)" % (sm.shader.resource_path if sm.shader != null and sm.shader.resource_path != "" else "shader embutido")
	var b: BaseMaterial3D = mat as BaseMaterial3D
	if b != null:
		return "%s cor=%s transp=%d unshaded=%s" % [mat.get_class(), b.albedo_color.to_html(), b.transparency,
			str(b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)]
	return mat.get_class()


# --- coleta de materiais ------------------------------------------------------------

## Todo material desenhado por `root` e filhos: overrides, overlay, materiais das superficies das
## malhas (tambem MultiMesh e passes de desenho das particulas), material de processo das particulas,
## material de CanvasItem (vinheta, cartas, HUD) e a cadeia next_pass. `only_visible`: so nos visiveis.
static func collect(root: Node, only_visible: bool, out: Dictionary, where_root: Node = null) -> void:
	var nodes: Array[Node] = root.find_children("*", "", true, false)
	nodes.push_front(root)
	for n: Node in nodes:
		var where: String = str(where_root.get_path_to(n)) if where_root != null and where_root.is_ancestor_of(n) else str(n.name)
		var ci: CanvasItem = n as CanvasItem
		if ci != null:
			if only_visible and not ci.is_visible_in_tree():
				continue
			_add_mat(out, ci.material, where)
			continue
		var g: GeometryInstance3D = n as GeometryInstance3D
		if g == null:
			continue
		if only_visible and not g.is_visible_in_tree():
			continue
		_add_mat(out, g.material_override, where)
		_add_mat(out, g.material_overlay, where)
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				_add_mat(out, mi.get_surface_override_material(s), where)
			_add_mesh(out, mi.mesh, where)
		var mm: MultiMeshInstance3D = g as MultiMeshInstance3D
		if mm != null and mm.multimesh != null and mm.multimesh.mesh != null:
			_add_mesh(out, mm.multimesh.mesh, where)
		var gp: GPUParticles3D = g as GPUParticles3D
		if gp != null:
			_add_mat(out, gp.process_material, where)
			for i: int in gp.draw_passes:
				_add_mesh(out, gp.get_draw_pass_mesh(i), where)
		var cp: CPUParticles3D = g as CPUParticles3D
		if cp != null and cp.mesh != null:
			_add_mesh(out, cp.mesh, where)


static func _add_mesh(out: Dictionary, mesh: Mesh, where: String) -> void:
	if mesh == null:
		return
	for s: int in mesh.get_surface_count():
		_add_mat(out, mesh.surface_get_material(s), where)
	var pm: PrimitiveMesh = mesh as PrimitiveMesh
	if pm != null:
		_add_mat(out, pm.material, where)


static func _add_mat(out: Dictionary, mat: Material, where: String) -> void:
	var guard: int = 0
	while mat != null and guard < 8:
		if not out.has(mat):
			out[mat] = where
		mat = mat.next_pass
		guard += 1


# --- inicio da partida e cobertura ----------------------------------------------------

func _cfg(extra: Dictionary) -> Dictionary:
	var cfg: Dictionary = {"level": LEVEL, "submode": "misto", "map_seed": SEED, "player_pos": [0, 0, 0],
		"enemies": NEAR_ENEMIES.duplicate(true), "enemies_passive": true, "pickups": false}
	cfg.merge(extra, true)
	return cfg


## Sobe o modo (como os testes de pre-aquecimento: add_child direto) e monta a cobertura:
## lista de pre-aquecimento expandida + materiais pre-aquecidos da heroina + o visivel na entrega.
func _start(cfg: Dictionary) -> Node:
	_covered.clear()
	_missing.clear()
	_effect = "entrada"
	var m: Node = spawn_mode(MODE_PATH, cfg)
	if m == null:
		return null
	_root = m
	var initial: Dictionary = {}
	collect(m, true, initial, m)
	for mat: Material in initial:
		_covered[shader_key(mat)] = true
	if not m.has_method(&"get_prewarm_list"):
		fail_test("contrato: o modo nao tem get_prewarm_list()")
		return m
	for item: Variant in m.call(&"get_prewarm_list") as Array:
		_cover_item(item)
	var player: Node = m.call(&"get_player") as Node
	if player != null and player.has_method(&"get_prewarmed_materials"):
		for item: Variant in player.call(&"get_prewarmed_materials") as Array:
			_cover_item(item)
	return m


func _cover_item(item: Variant) -> void:
	if item is Material:
		var one: Dictionary = {}
		_add_mat(one, item as Material, "")
		for mat: Material in one:
			_covered[shader_key(mat)] = true
	elif item is PackedScene:
		var inst: Node = (item as PackedScene).instantiate()
		var all: Dictionary = {}
		collect(inst, false, all)
		for mat: Material in all:
			_covered[shader_key(mat)] = true
		inst.free()


## Anota o que esta visivel agora e nao esta coberto, no efeito corrente.
func _scan() -> void:
	if not is_instance_valid(_root):
		return
	var seen: Dictionary = {}
	collect(_root, true, seen, _root)
	for mat: Material in seen:
		var k: Variant = shader_key(mat)
		if _covered.has(k):
			continue
		if not _missing.has(_effect):
			_missing[_effect] = {}
		var per: Dictionary = _missing[_effect]
		if not per.has(k):
			per[k] = "%s (em %s)" % [describe(mat), seen[mat]]


func _watch(frames: int) -> void:
	for i: int in frames:
		await wait_physics_frames(1)
		_scan()


func _assert_covered(what: String) -> void:
	var lines: PackedStringArray = []
	for eff: String in _missing:
		for k: Variant in _missing[eff]:
			lines.append("[%s] %s" % [eff, _missing[eff][k]])
	assert_eq(lines.size(), 0,
		"%s: apareceu na partida sem pre-aquecimento (nem na get_prewarm_list() expandida, nem em Player.get_prewarmed_materials(), nem visivel na entrega):\n  %s"
		% [what, "\n  ".join(lines)])


func _player() -> Player:
	return _root.call(&"get_player") as Player


func _alive() -> Array[Unit]:
	var out: Array[Unit] = []
	for v: Variant in _root.call(&"get_enemies") as Array:
		var u: Unit = v as Unit
		if u != null and is_instance_valid(u) and not u.is_dead():
			out.append(u)
	return out


func _nearest() -> Unit:
	var p: Vector3 = _player().global_position
	var best: Unit = null
	for u: Unit in _alive():
		if CHEFE.is_boss(u):
			continue
		if best == null or u.global_position.distance_to(p) < best.global_position.distance_to(p):
			best = u
	return best


func _toward_enemy(dist: float) -> Vector3:
	var p: Vector3 = _player().global_position
	var e: Unit = _nearest()
	var dir: Vector3 = Vector3.RIGHT if e == null else (e.global_position - p)
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.RIGHT
	return p + dir.normalized() * dist


# --- 1. entrada pela tela de carregamento ---------------------------------------------

func test_carregamento_entrega_a_partida_ja_preaquecida() -> void:
	var flow: GDScript = need_script(FLOW_PATH)
	var packed: PackedScene = need_scene(LOADING_PATH)
	if flow == null or packed == null:
		return
	var m: Node = flow.call(&"build_mode", "kiting", LEVEL, {"map_seed": SEED, "submode": "misto"}) as Node
	if m == null:
		fail_test("contrato: Flow.build_mode(kiting) devolveu null")
		return
	var s: Node = packed.instantiate()
	s.set("auto_navigate", false)
	s.call(&"setup", m)
	var got: Array[Node] = []
	var done_at_delivery: Array[bool] = []
	var has_api: bool = m.has_method(&"is_prewarm_done")
	s.connect(&"scene_requested", func(next: Node) -> void:
		got.append(next)
		done_at_delivery.append(has_api and bool(next.call(&"is_prewarm_done"))))
	add_child_autofree(s)
	var frames: int = 0
	while got.is_empty() and frames < MAX_LOAD_FRAMES:
		await get_tree().process_frame
		frames += 1
	assert_eq(got.size(), 1, "a tela de carregamento entrega a partida")
	if got.is_empty():
		if is_instance_valid(m) and m.get_parent() == null:
			m.free()
		return
	if not has_api:
		fail_test("contrato D-160: o modo nao tem is_prewarm_done() (pre-aquecimento terminado antes de mostrar a partida)")
	else:
		assert_true(done_at_delivery[0],
			"D-160: na entrega (scene_requested) o pre-aquecimento ja terminou: is_prewarm_done() verdadeiro")
	# O que o Flow faz na entrega (o modo pode ja estar na arvore, atras da tela, se o
	# implementador aqueceu assim; ai ele so troca de pai).
	if m.get_parent() != null:
		m.get_parent().remove_child(m)
	add_child_autofree(m)
	s.queue_free()
	var bad: PackedStringArray = []
	if m.find_child(PREWARM_NODE, true, false) != null:
		bad.append("logo na entrega (antes do 1o quadro)")
	for i: int in AFTER_HANDOVER_FRAMES:
		await wait_physics_frames(1)
		if not is_instance_valid(m):
			break
		if m.find_child(PREWARM_NODE, true, false) != null:
			bad.append("quadro %d" % (i + 1))
		if has_api and not bool(m.call(&"is_prewarm_done")):
			bad.append("is_prewarm_done() falso no quadro %d" % (i + 1))
	assert_eq(bad.size(), 0,
		"D-160: depois da entrega a partida e jogavel e nao pode desenhar copias de pre-aquecimento (%s) nem compilar nada: %s"
		% [PREWARM_NODE, ", ".join(bad)])


## Sem tela de carregamento (testes, cenas do harness), o modo ainda informa quando terminou.
func test_modo_informa_fim_do_preaquecimento() -> void:
	var m: Node = _start(_cfg({}))
	if m == null:
		return
	if not need_method(m, "is_prewarm_done"):
		return
	var done: bool = false
	for i: int in 120:
		await wait_physics_frames(1)
		if bool(m.call(&"is_prewarm_done")):
			done = true
			break
	assert_true(done, "D-160: is_prewarm_done() fica verdadeiro em ate 120 quadros mesmo sem a tela de carregamento")
	if done:
		assert_null(m.find_child(PREWARM_NODE, true, false),
			"D-160: com is_prewarm_done() verdadeiro nao sobra copia de pre-aquecimento na arvore")


# --- 2. cobertura por efeito -------------------------------------------------------------

func _armor_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	var a: Resource = arsenal()
	if a == null:
		return ARMOR_IDS
	for d: Resource in a.get("armors") as Array:
		out.append(str(d.get("id")))
	return out


func _weapon_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	var a: Resource = arsenal()
	if a == null:
		return WEAPON_IDS
	for d: Resource in a.get("weapons") as Array:
		out.append(str(d.get("id")))
	return out


## Q, W, E, R, D, F (e o ataque basico) de cada armadura (D-116/D-159), um por vez.
func _run_abilities(armor: String) -> void:
	var m: Node = _start(_cfg({"armor": armor}))
	if m == null:
		return
	var casts: Dictionary = {}
	_player().ability_cast.connect(func(slot: String) -> void: casts[slot] = true)
	await _watch(5)
	var p: Player = _player()
	_effect = "%s Q" % armor
	p.cast_q(_toward_enemy(3.0))
	await _watch(GAP)
	_effect = "%s W" % armor
	p.cast_w()
	await _watch(GAP)
	_effect = "%s E" % armor
	p.cast_e(_toward_enemy(1.0))
	await _watch(GAP)
	_effect = "%s R" % armor
	p.cast_r()
	await _watch(LONG_GAP)
	_effect = "%s D (Flash)" % armor
	p.cast_flash(_toward_enemy(3.0))
	await _watch(GAP)
	_effect = "%s F (Curar)" % armor
	p.cast_heal()
	await _watch(GAP)
	_effect = "%s ataque basico" % armor
	var e: Unit = _nearest()
	if e != null:
		p.command_attack(e)
	await _watch(LONG_GAP)
	for slot: String in ["q", "w", "e", "r", "d", "f"]:
		assert_true(casts.has(slot), "%s: a habilidade %s foi usada no teste (senao o teste nao prova nada)" % [armor, slot.to_upper()])
	_assert_covered("armadura %s" % armor)


func test_habilidades_da_armadura_traje_mare() -> void:
	await _run_abilities("traje_mare")


func test_habilidades_da_armadura_vento() -> void:
	await _run_abilities("armadura_vento")


func test_habilidades_da_armadura_pedra() -> void:
	await _run_abilities("armadura_pedra")


func test_habilidades_da_armadura_relampago() -> void:
	await _run_abilities("armadura_relampago")


func test_lista_de_armaduras_coberta_pelos_testes() -> void:
	var tested: PackedStringArray = ["traje_mare", "armadura_vento", "armadura_pedra", "armadura_relampago"]
	for id: String in _armor_ids():
		assert_true(tested.has(id), "D-160: armadura nova %s precisa de um teste de primeiro uso aqui" % id)


## Cada arma e o projetil/impacto dela (D-126, D-105), 3 por partida, trocando com select_weapon.
func test_cada_arma_e_projetil() -> void:
	var ids: PackedStringArray = _weapon_ids()
	assert_gt(ids.size(), 0, "arsenal com armas")
	var i: int = 0
	while i < ids.size():
		var group: Array = []
		for j: int in 3:
			if i + j < ids.size():
				group.append(ids[i + j])
		var m: Node = _start(_cfg({"weapons": group, "weapon_slots": 3}))
		if m == null:
			return
		var landed: Array[int] = [0]
		_player().attack_landed.connect(func(_t: Unit) -> void: landed[0] += 1)
		await _watch(5)
		for slot: int in group.size():
			_effect = "arma %s" % group[slot]
			_player().select_weapon(slot)
			var before: int = landed[0]
			for k: int in 3:
				var e: Unit = _nearest()
				if e != null:
					_player().command_attack(e)
				await _watch(60)
			assert_gt(landed[0], before, "a arma %s acertou no teste (senao o teste nao prova nada)" % group[slot])
		_assert_covered("armas %s" % ", ".join(group))
		m.queue_free()
		await wait_physics_frames(1)
		i += 3


## Marcador do clique (D-155), dano recebido (tremor + vinheta, D-148), impacto (flash + hit-stop,
## D-143), particulas (D-142), luz dinamica (D-144), orbes de XP e cartas (D-158 f2), formacao
## (D-138) e chefe (D-134), numa partida com inimigos ativos e subida de nivel.
func test_efeitos_da_partida() -> void:
	var m: Node = _start(_cfg({"enemies": [], "enemies_passive": false, "leveling": true,
		"xp_auto_collect": true, "weapon_slots": 3}))
	if m == null:
		return
	await _watch(5)
	var p: Player = _player()
	_effect = "marcador do clique (mover)"
	p.order_marked.emit(Player.ORDER_MOVE, p.global_position + Vector3(2.0, 0.0, 1.0), null)
	p.command_move(p.global_position + Vector3(2.0, 0.0, 1.0))
	await _watch(GAP)
	_effect = "marcador do clique (ataque)"
	var e: Unit = _nearest()
	if e != null:
		p.order_marked.emit(Player.ORDER_ATTACK, e.global_position, e)
		p.command_attack(e)
	await _watch(GAP)
	_effect = "dano recebido (tremor + vinheta)"
	var hits: Array[int] = [0]
	p.hit_taken.connect(func(_a: float, _k: String) -> void: hits[0] += 1)
	m.call(&"fire_shot", p.global_position + Vector3(4.0, 0.0, 0.0), p.global_position, "test")
	await _watch(GAP)
	assert_gt(hits[0], 0, "a heroina recebeu o projetil (senao a vinheta nao foi provocada)")
	p.grant_invulnerability(1.0e6)
	_effect = "impacto (flash + hit-stop) e particulas"
	var landed: Array[int] = [0]
	p.attack_landed.connect(func(_t: Unit) -> void: landed[0] += 1)
	for k: int in 4:
		var t: Unit = _nearest()
		if t != null:
			p.command_attack(t)
		await _watch(40)
	assert_gt(landed[0], 0, "a heroina acertou um inimigo (impacto provocado)")
	var formation_seen: bool = false
	var boss_seen: bool = false
	var cards_seen: bool = false
	var leveling: Object = m.call(&"get_leveling") as Object
	for r: int in 6:
		_effect = "abates, orbes de XP, formacao e chefe (rodada %d)" % r
		if str(m.call(&"get_formation_id")) != "":
			formation_seen = true
		for u: Unit in _alive():
			if CHEFE.is_boss(u):
				boss_seen = true
		CHEFE.kill_living(m)
		await _watch(GAP)
		if leveling != null:
			if not bool(leveling.call(&"is_choosing")):
				leveling.call(&"add_xp", 1.0e4)
			await _watch(10)
			if bool(leveling.call(&"is_choosing")):
				_effect = "cartas de nivel"
				cards_seen = true
				await _watch(20)
				leveling.call(&"choose_card", 0)
		await _watch(GAP)
		for u: Unit in _alive():
			if CHEFE.is_boss(u):
				boss_seen = true
		if str(m.call(&"get_formation_id")) != "":
			formation_seen = true
	assert_true(boss_seen, "o chefe apareceu no teste (D-134)")
	assert_true(formation_seen, "uma formacao apareceu no teste (D-138)")
	assert_true(cards_seen, "as cartas de nivel apareceram no teste (D-158 f2)")
	_assert_covered("efeitos da partida")
