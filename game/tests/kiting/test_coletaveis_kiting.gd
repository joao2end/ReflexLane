extends "res://tests/_support/contract_test.gd"
## D-093: armas e aprimoramentos coletaveis no mapa do Kiting. Itens em pontos fixos fora
## da clareira central (dados em res://data/coletaveis_kiting.tres); passar por cima (dentro
## do raio) coleta; o item some (D-133: nao reaparece; caem dos inimigos). Armas: uma por vez,
## pegar outra troca, a padrao volta ao reiniciar a fase. Aprimoramentos: 20 s, pegar de novo
## renova (sem acumular). Itens na nevoa so aparecem dentro da visao (D-075/D-078). O
## BalanceRunner joga sem itens (bots nao coletam).
## Contrato completo: tests/CONTRATO_coletaveis_kiting.md.
## D-115 (tests/CONTRATO_mundo_aberto.md): sem pontos fixos; os itens ficam espalhados perto da heroina
## no mundo aberto (regras em test_mundo_aberto_jogo). Saiu test_pontos_fixos_andaveis_fora_da_clareira_e_espalhados;
## as partidas fixam map_seed.
## D-116 (tests/CONTRATO_arsenal_d116.md): as armas (e seus numeros da D-093) vivem em res://data/arsenal.tres e
## entram pela montagem; a arma padrao e o Jato d'Agua ("jato_agua"); o reinicio de fase mantem a arma na mao.
## Testes de arma deste arquivo passam a pegar a arma do arsenal (equip_weapon) em vez do mapa.
## D-127 (tests/CONTRATO_coletaveis_kiting.md, secao D-127): refina a D-116. As armas podem cair no mapa,
## mas so as ja liberadas (com o save novo so o padrao: nenhuma arma no mapa); no maximo 6 itens ao mesmo
## tempo e reaparecimento de 60 s ou mais. Os testes novos da D-127 ficam em test_coletaveis_d127.gd.
## D-133 (tests/CONTRATO_coletaveis_kiting.md, secao D-133): os itens NAO ficam mais espalhados no mapa nem
## reaparecem por tempo: caem dos inimigos destruidos (test_drops_d133.gd). Neste arquivo, os testes que
## precisam de um item no chao pedem `"seed_items": true` em _mode(): o helper solta os 3 aprimoramentos
## com `KitingPickups.drop_item(id, x, z)` e a vida longa (`pickup_lifetime_seconds`). Saiu o que era de
## pontos/reaparecimento (ver a tabela do contrato).
## D-157 (tests/CONTRATO_melhorias_d157.md): os 3 aprimoramentos viram melhorias PERMANENTES na partida (pilhas
## com retorno decrescente e teto, sem duracao): saem buff_seconds, start_buff e get_buff_time_left; entram
## add_upgrade/get_upgrade_stacks/get_upgrade_bonus. Os testes de duracao/renovacao/fim do aprimoramento viraram
## testes de pilha; os de formula usam o bonus da pilha; o reinicio de fase mantem as pilhas. Numeros, curva,
## chefe e HUD das pilhas ficam em test_melhorias_d157.gd.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/coletaveis_kiting.tres"
const SET_SCRIPT: String = "res://src/core/pickup_set.gd"
const ITEM_SCRIPT: String = "res://src/core/pickup_item.gd"
const PICKUPS_SCRIPT: String = "res://src/modes/kiting/kiting_pickups.gd"
const BALANCE_RUNNER: String = "res://src/sim/balance_runner.gd"
const KITING_BOT: String = "res://src/sim/kiting_bot.gd"
const AUGMENTS: String = "res://data/aprimoramentos.tres"
const SOUNDS: String = "res://data/sons.tres"
## D-116: as armas vivem no arsenal.
const ARSENAL: String = "res://data/arsenal.tres"
const PICKUPS_NODE: String = "Pickups"
const ARENA_NODE: String = "Arena3D"
const DEFAULT_WEAPON: String = "jato_agua"  # D-116 (era "padrao")
const LOG_CAT: String = "pickup"

const KIND_WEAPON: String = "arma"
const KIND_BUFF: String = "aprimoramento"
const ARCO: String = "arco_longo"
const BESTA: String = "besta_rapida"
const CANHAO: String = "canhao_mare"
const VELOCIDADE: String = "velocidade"
const RECARGA: String = "recarga"
const ATAQUE: String = "ataque"
const WEAPON_IDS: PackedStringArray = [ARCO, BESTA, CANHAO]
## D-127: as armas do arsenal (D-116) que podem cair no mapa quando liberadas.
const ARSENAL_WEAPON_IDS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const BUFF_IDS: PackedStringArray = [VELOCIDADE, RECARGA, ATAQUE]

## D-093: numeros das armas. [range_mult, attack_speed_mult, damage_mult]
const WEAPON_NUMBERS: Dictionary = {
	ARCO: [1.4, 0.85, 1.0],
	BESTA: [1.0, 1.5, 0.7],
	CANHAO: [1.0, 0.8, 1.4],
}
## Canhao: projetil mais lento (fator da velocidade) e area pequena (raio, m).
const CANNON_SPEED_MIN: float = 0.4
const CANNON_SPEED_MAX: float = 0.8
const CANNON_AOE_MIN: float = 1.5
const CANNON_AOE_MAX: float = 3.0
## D-093: aprimoramentos. id -> [buff_stat, buff_mult]
const BUFF_NUMBERS: Dictionary = {
	VELOCIDADE: ["move_speed", 1.25],
	RECARGA: ["cooldown_mult", 0.7],
	ATAQUE: ["attack_speed", 1.3],
}
const BUFF_SECONDS: float = 20.0
## D-127: o reaparecimento passou de 30 s para 60 s ou mais (era [15, 60]).
const RESPAWN_MIN: float = 60.0
const RESPAWN_MAX: float = 120.0
const RADIUS_MIN: float = 0.8
const RADIUS_MAX: float = 2.0
const EPS: float = 0.001

## Pontos: fora da clareira central (|x|, |z| <= 15, CONTRATO_mapa_kiting.md), dentro do
## mapa com folga, andaveis com folga em volta, afastados entre si e espalhados.
const CLEARING: float = 15.0
## D-115: semente fixa do mundo das partidas deste teste.
const MAP_SEED: int = 1001
const BOUNDS_MARGIN: float = 1.0
const CLEARANCE: float = 0.5
const CLEARANCE_DIRS: int = 8
const MIN_SPACING: float = 4.0
const MIN_QUADRANTS: int = 3
const MAX_SPAWNS: int = 24

const FRAME: float = 1.0 / 60.0
const SLOTS: PackedStringArray = ["q", "w", "e", "r", "d", "f"]
## Sem alocacao por frame (mesma regra de tests/kiting/test_nevoa_guerra.gd).
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "refresh", "_refresh",
]
const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}|Image\\.create|\\.get_image\\(|\\.duplicate"
const PICKUPS_API: PackedStringArray = ["get_count", "get_item_id", "get_point", "is_available",
	"get_lifetime_left", "get_visual", "get_active_count", "drop_item"]
const PLAYER_API: PackedStringArray = ["equip_weapon", "get_weapon_id", "add_upgrade",
	"get_upgrade_stacks", "get_upgrade_bonus", "get_attack_range", "get_attack_interval", "get_attack_projectile_speed",
	"get_attack_aoe_radius", "attack_damage", "current_move_speed", "cooldown_duration"]


func before_each() -> void:
	super()
	Log.clear_buffer()


## Os modos deste arquivo tocam sons (Sfx) e deixam recursos sendo liberados aos poucos:
## espera em tempo real (o audio nao segue o --fixed-fps) ate a contagem de Objects ficar
## estavel por SETTLE_STABLE_MS, para nada ser liberado no meio dos testes de alocacao que
## rodam depois (tests/perf/*_sem_alocacao.gd contam Objects).
const SETTLE_MIN_MS: int = 3000
const SETTLE_STABLE_MS: int = 1500
const SETTLE_MAX_MS: int = 15000


func after_all() -> void:
	Log.clear_buffer()
	var t0: int = Time.get_ticks_msec()
	var last: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var stable_since: int = t0
	while Time.get_ticks_msec() - t0 < SETTLE_MAX_MS:
		await get_tree().process_frame
		var now: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var t: int = Time.get_ticks_msec()
		if now != last:
			last = now
			stable_since = t
		if t - t0 >= SETTLE_MIN_MS and t - stable_since >= SETTLE_STABLE_MS:
			break


# === helpers ======================================================================

func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _data() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato D-093: falta o recurso %s" % DATA)
		return null
	var d: Resource = load(DATA)
	if d == null:
		fail_test("contrato D-093: %s nao carregou" % DATA)
		return null
	for prop: String in ["items", "pickup_radius"]:  # D-157: buff_seconds saiu
		if not need_prop(d, prop):
			return null
	return d


func _items(d: Resource) -> Array:
	return d.get("items") as Array


func _spawns(d: Resource) -> Array:
	return d.get("spawns") as Array


func _item(d: Resource, id: String) -> Resource:
	if WEAPON_IDS.has(id) or id == DEFAULT_WEAPON:
		return _weapon(id)
	if d == null:
		return null
	for v: Variant in _items(d):
		var it: Resource = v as Resource
		if it != null and str(it.get("id")) == id:
			return it
	fail_test("contrato D-093: %s nao tem o item '%s'" % [DATA, id])
	return null


## D-116: arma do arsenal (res://data/arsenal.tres).
func _weapon(id: String) -> Resource:
	if not ResourceLoader.exists(ARSENAL):
		fail_test("contrato D-116: falta o recurso %s" % ARSENAL)
		return null
	var a: Resource = load(ARSENAL)
	if a == null or not a.has_method("get_weapon"):
		fail_test("contrato D-116: %s sem get_weapon(id)" % ARSENAL)
		return null
	var w: Resource = a.call(&"get_weapon", id) as Resource
	if w == null:
		fail_test("contrato D-116: %s nao tem a arma '%s'" % [ARSENAL, id])
	return w


func _mode(cfg: Dictionary = {}) -> Node:
	# D-115: semente de mapa fixa (sem ela cada partida e outro mundo).
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]],
		"enemies_passive": true, "map_seed": MAP_SEED}
	var seed_items: bool = bool(cfg.get("seed_items", false))
	full.merge(cfg, true)
	full.erase("seed_items")
	if seed_items and not full.has("pickup_lifetime_seconds"):
		full["pickup_lifetime_seconds"] = 9999.0
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_pickups", "get_player", "get_fog", "get_enemies", "get_map_bounds",
			"is_walkable", "get_ground_height", "get_hud"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	if seed_items:
		# D-133: nada cai sozinho; o teste solta os 3 aprimoramentos perto da heroina (7 m, 3 direcoes).
		var pk: Node = m.call(&"get_pickups") as Node
		if pk != null and need_method(pk, "drop_item"):
			var k: int = 0
			for id: String in BUFF_IDS:
				var a: float = TAU * float(k) / 3.0 + 0.4
				k += 1
				if int(pk.call(&"drop_item", id, cos(a) * 7.0, sin(a) * 7.0)) < 0:
					fail_test("drop_item('%s') devolveu -1 com o chao vazio" % id)
		await _step(2)
	return m


func _pickups(m: Node) -> Node:
	if m == null:
		return null
	var pk: Node = m.call(&"get_pickups") as Node
	if pk == null:
		fail_test("contrato D-093: get_pickups() devolveu null com os itens ligados")
		return null
	for meth: String in PICKUPS_API:
		if not need_method(pk, meth):
			return null
	return pk


func _player(m: Node) -> Node3D:
	if m == null:
		return null
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in PLAYER_API:
		if not need_method(p, meth):
			return null
	return p


func _index_of(pk: Node, id: String) -> int:
	for i: int in int(pk.call(&"get_count")):
		if str(pk.call(&"get_item_id", i)) == id:
			return i
	fail_test("contrato D-093: nenhum ponto do mapa tem o item '%s'" % id)
	return -1


func _point(pk: Node, i: int) -> Vector3:
	return pk.call(&"get_point", i) as Vector3


## Poe a heroina parada em (x, z), na altura do chao.
func _place(m: Node, p: Node3D, x: float, z: float) -> void:
	p.call(&"stop")
	p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	p.reset_physics_interpolation()


static func _ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Coloca a heroina em cima do item i e espera ate 3 frames pela coleta.
func _collect(m: Node, pk: Node, p: Node3D, i: int) -> bool:
	var q: Vector3 = _point(pk, i)
	_place(m, p, q.x, q.z)
	for k: int in 3:
		await get_tree().physics_frame
		if not bool(pk.call(&"is_available", i)):
			return true
	return false


## Um ponto andavel a `dist` m de `q` (16 direcoes), ou null.
func _walkable_around(m: Node, q: Vector3, dist: float) -> Variant:
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0
		var x: float = q.x + cos(a) * dist
		var z: float = q.z + sin(a) * dist
		if bool(m.call(&"is_walkable", x, z)):
			return Vector3(x, 0.0, z)
	return null


## Leva a heroina a um ponto andavel a 3-5 m do item i de onde a nevoa o ve. Devolve true.
func _stand_in_sight(m: Node, p: Node3D, fog: Node, q: Vector3, radius: float) -> bool:
	for dist: float in [3.0, 4.0, 5.0, radius + 1.0]:
		if dist <= radius + 0.3:
			continue
		for k: int in 16:
			var a: float = TAU * float(k) / 16.0
			var x: float = q.x + cos(a) * dist
			var z: float = q.z + sin(a) * dist
			if not bool(m.call(&"is_walkable", x, z)):
				continue
			_place(m, p, x, z)
			fog.call(&"refresh")
			if bool(fog.call(&"is_point_visible", q.x, q.z)):
				return true
	return false


func _enemy(m: Node, i: int) -> Node3D:
	var list: Array = m.call(&"get_enemies") as Array
	if i >= list.size():
		fail_test("esperava pelo menos %d inimigos" % (i + 1))
		return null
	return list[i] as Node3D


static func _functions(source: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("^(\\s*)(static\\s+)?func\\s+(\\w+)")
	var lines: PackedStringArray = source.split("\n")
	var i: int = 0
	while i < lines.size():
		var mt: RegExMatch = re.search(lines[i])
		if mt == null:
			i += 1
			continue
		var indent: int = mt.get_string(1).length()
		var fname: String = mt.get_string(3)
		var body: PackedStringArray = PackedStringArray()
		var j: int = i + 1
		while j < lines.size():
			var l: String = lines[j]
			var stripped: String = l.strip_edges()
			if stripped != "" and not stripped.begins_with("#"):
				var ind: int = l.length() - l.lstrip("\t ").length()
				if ind <= indent:
					break
			var hash_at: int = l.find("#")
			body.append(l.substr(0, hash_at) if hash_at >= 0 else l)
			j += 1
		out[fname] = "\n".join(body)
		i = j
	return out


static func _per_frame(fname: String) -> bool:
	for pre: String in PER_FRAME_PREFIXES:
		if fname.begins_with(pre):
			return true
	return false


## Material emissivo de um GeometryInstance3D (override, superficie ou material do mesh).
static func _emissive_material(g: GeometryInstance3D) -> Material:
	var mats: Array[Material] = []
	if g.material_override != null:
		mats.append(g.material_override)
	var mi: MeshInstance3D = g as MeshInstance3D
	if mi != null and mi.mesh != null:
		for s: int in mi.mesh.get_surface_count():
			var sm: Material = mi.get_surface_override_material(s)
			if sm == null:
				sm = mi.mesh.surface_get_material(s)
			if sm != null:
				mats.append(sm)
	for mat: Material in mats:
		var std: BaseMaterial3D = mat as BaseMaterial3D
		if std != null and std.emission_enabled:
			return mat
		if mat is ShaderMaterial:
			return mat
	return null


static func _geometry(n: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	if n is GeometryInstance3D:
		out.append(n as GeometryInstance3D)
	for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
		out.append(c as GeometryInstance3D)
	return out


## "Assinatura" do visual: mesh e cor do primeiro desenho emissivo.
static func _signature(visual: Node) -> Array:
	for g: GeometryInstance3D in _geometry(visual):
		var mat: Material = _emissive_material(g)
		if mat == null:
			continue
		var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else null
		var color: Color = Color.BLACK
		var std: BaseMaterial3D = mat as BaseMaterial3D
		if std != null:
			color = std.emission
		var size: Vector3 = mesh.get_aabb().size if mesh != null else Vector3.ZERO
		var cls: String = mesh.get_class() if mesh != null else ""
		return [cls, size, color, mat]
	return []


static func _icon_content(n: Node) -> Variant:
	if n is TextureRect:
		return (n as TextureRect).texture
	if n is Label:
		return (n as Label).text
	return null


static func _numbers_in(text: String) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var re: RegEx = RegEx.create_from_string("\\d+")
	for mt: RegExMatch in re.search_all(text):
		out.append(int(mt.get_string()))
	return out


static func _visible_in_tree(n: Node) -> bool:
	var c: Node = n
	while c != null:
		if c is CanvasItem and not (c as CanvasItem).visible:
			return false
		if c is CanvasLayer and not (c as CanvasLayer).visible:
			return false
		c = c.get_parent()
	return true


# === dados ========================================================================

func test_dados_existem_com_raio_e_duracao() -> void:
	need_script(SET_SCRIPT)
	need_script(ITEM_SCRIPT)
	var d: Resource = _data()
	if d == null:
		return
	var radius: float = float(d.get("pickup_radius"))
	assert_between(radius, RADIUS_MIN, RADIUS_MAX, "pickup_radius (m) em [%s, %s]" % [RADIUS_MIN, RADIUS_MAX])
	assert_false("buff_seconds" in d, "D-157: as melhorias nao tem mais duracao (buff_seconds saiu)")
	assert_true(d.has_method("get_item"), "PickupSet.get_item(id)")
	# D-133: o que cai (chance, teto, vida) esta em test_drops_d133.gd; aqui so a lista de itens (D-127):
	# os 3 aprimoramentos sempre; o resto, so armas do arsenal (caem so se liberadas).
	var ids: PackedStringArray = PackedStringArray()
	for v: Variant in _items(d):
		var it: Resource = v as Resource
		var id: String = str(it.get("id"))
		ids.append(id)
		if not BUFF_IDS.has(id):
			assert_eq(str(it.get("kind")), KIND_WEAPON, "D-127: item que nao e aprimoramento e arma (%s)" % id)
			assert_true(ARSENAL_WEAPON_IDS.has(id), "D-127: a arma '%s' e uma das 7 do arsenal" % id)
	for id: String in BUFF_IDS:
		assert_true(ids.has(id), "D-116/D-127: o aprimoramento %s pode cair" % id)


func test_dados_armas_da_d093() -> void:
	var d: Resource = _data()
	if d == null:
		return
	for id: String in WEAPON_IDS:
		var it: Resource = _item(d, id)
		if it == null:
			continue
		for prop: String in ["range_mult", "attack_speed_mult", "damage_mult",
				"projectile_speed_mult", "aoe_radius"]:
			if not need_prop(it, prop):
				return
		var nums: Array = WEAPON_NUMBERS[id]
		assert_almost_eq(float(it.get("range_mult")), float(nums[0]), EPS, "%s: alcance" % id)
		assert_almost_eq(float(it.get("attack_speed_mult")), float(nums[1]), EPS, "%s: velocidade de ataque" % id)
		assert_almost_eq(float(it.get("damage_mult")), float(nums[2]), EPS, "%s: dano" % id)
		if id == CANHAO:
			assert_between(float(it.get("projectile_speed_mult")), CANNON_SPEED_MIN, CANNON_SPEED_MAX,
					"canhao: projetil mais lento")
			assert_between(float(it.get("aoe_radius")), CANNON_AOE_MIN, CANNON_AOE_MAX, "canhao: area pequena (m)")
		else:
			assert_almost_eq(float(it.get("projectile_speed_mult")), 1.0, EPS, "%s: projetil normal" % id)
			assert_almost_eq(float(it.get("aoe_radius")), 0.0, EPS, "%s: sem area" % id)


func test_dados_aprimoramentos_da_d093() -> void:
	var d: Resource = _data()
	if d == null:
		return
	for id: String in BUFF_IDS:
		var it: Resource = _item(d, id)
		if it == null:
			continue
		if not need_prop(it, "kind") or not need_prop(it, "buff_stat"):
			return
		var nums: Array = BUFF_NUMBERS[id]
		assert_eq(str(it.get("kind")), KIND_BUFF, "%s e aprimoramento" % id)
		assert_eq(str(it.get("buff_stat")), str(nums[0]), "%s: atributo" % id)
		# D-157: o multiplicador fixo de 20 s deu lugar a pilhas (stack_bonus/stack_decay/stack_cap);
		# os numeros estao em test_melhorias_d157.gd.


func test_cada_item_tem_nome_icone_cor_e_som() -> void:
	var d: Resource = _data()
	if d == null:
		return
	var bank: Resource = load(SOUNDS)
	var sounds: Dictionary = bank.get("sounds") as Dictionary
	var names: Dictionary = {}
	var weapon_sounds: Dictionary = {}
	var buff_sounds: Dictionary = {}
	for v: Variant in _items(d):
		var it: Resource = v as Resource
		var id: String = str(it.get("id"))
		for prop: String in ["name", "icon", "color", "sound"]:
			if not need_prop(it, prop):
				return
		var nm: String = str(it.get("name")).strip_edges()
		assert_ne(nm, "", "%s: nome" % id)
		assert_false(names.has(nm), "%s: nome repetido '%s'" % [id, nm])
		names[nm] = true
		var icon: Variant = it.get("icon")
		assert_true((icon is Texture2D) or (icon is String and str(icon) != ""), "%s: icone (Texture2D ou texto)" % id)
		assert_true(it.get("color") is Color, "%s: cor" % id)
		var snd: String = str(it.get("sound"))
		assert_true(sounds.has(snd), "%s: som '%s' existe em %s" % [id, snd, SOUNDS])
		if str(it.get("kind")) == KIND_WEAPON:
			weapon_sounds[snd] = true
		else:
			buff_sounds[snd] = true
	for snd: String in weapon_sounds:
		assert_false(buff_sounds.has(snd), "armas e aprimoramentos soam diferente ('%s' nos dois)" % snd)


func test_modo_monta_o_pool_e_comeca_vazio() -> void:
	need_script(PICKUPS_SCRIPT)
	var d: Resource = _data()
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	if pk == null or d == null or not need_prop(d, "max_items"):
		return
	assert_eq(pk.name, StringName(PICKUPS_NODE), "no dos itens chama Pickups")
	assert_eq(pk.get_parent(), m, "Pickups e filho direto do modo (fora do Arena3D)")
	# D-133: nada no mapa no inicio; o pool tem uma vaga por item possivel ao mesmo tempo (max_items).
	assert_eq(int(pk.call(&"get_count")), int(d.get("max_items")), "o pool tem max_items vagas")
	assert_eq(int(pk.call(&"get_active_count")), 0, "D-133: nenhum item no chao no inicio")
	for i: int in int(pk.call(&"get_count")):
		assert_false(bool(pk.call(&"is_available", i)), "vaga %d livre" % i)
		var vis: Node3D = pk.call(&"get_visual", i) as Node3D
		assert_not_null(vis, "get_visual(%d)" % i)
		if vis != null:
			assert_true(pk.is_ancestor_of(vis), "visual da vaga %d fica sob Pickups" % i)
			assert_false(vis.is_visible_in_tree(), "vaga vazia nao e desenhada")
	var arena: Node = m.find_child(ARENA_NODE, false, false)
	if arena != null:
		assert_false(arena.is_ancestor_of(pk), "itens fora do Arena3D (geometria do mapa = layout)")
	var p: Node3D = _player(m)
	if p != null:
		assert_eq(str(p.call(&"get_weapon_id")), DEFAULT_WEAPON, "comeca com a arma padrao")


func test_heroina_alcanca_e_coleta_cada_item_solto() -> void:
	var m: Node = await _mode({"seed_items": true})
	var pk: Node = _pickups(m)
	var p: Node3D = _player(m)
	if pk == null or p == null:
		return
	p.call(&"grant_invulnerability", 3600.0)
	var speed: float = num(p, "move_speed")
	for i: int in int(pk.call(&"get_count")):
		if not bool(pk.call(&"is_available", i)):
			continue  # ja coletado no caminho de outro
		_place(m, p, 0.0, 0.0)
		var q: Vector3 = _point(pk, i)
		var limit: int = int(ceil(((3.0 * _ground_dist(q, Vector3.ZERO) + 12.0) / speed + 3.0) * 60.0))
		p.call(&"command_move", q)
		var ok: bool = false
		for f: int in limit:
			await get_tree().physics_frame
			if not bool(pk.call(&"is_available", i)):
				ok = true
				break
		assert_true(ok, "a heroina chega e coleta o item %d (%s) em %s" % [i, pk.call(&"get_item_id", i), q])


# === coleta, respawn, troca, duracao ===============================================

func test_passar_por_cima_coleta_so_dentro_do_raio() -> void:
	var d: Resource = _data()
	var m: Node = await _mode({"seed_items": true})
	var pk: Node = _pickups(m)
	var p: Node3D = _player(m)
	if pk == null or p == null or d == null:
		return
	var radius: float = float(d.get("pickup_radius"))
	var i: int = _index_of(pk, VELOCIDADE)
	if i < 0:
		return
	var q: Vector3 = _point(pk, i)
	var out: Variant = _walkable_around(m, q, radius + 0.3)
	assert_not_null(out, "ponto andavel a raio + 0,3 m do item")
	if out == null:
		return
	var o: Vector3 = out as Vector3
	_place(m, p, o.x, o.z)
	await _step(5)
	assert_true(bool(pk.call(&"is_available", i)), "fora do raio (%s m) nao coleta" % (radius + 0.3))
	var inside: Vector3 = q + (o - q).normalized() * (radius - 0.2)
	_place(m, p, inside.x, inside.z)
	await _step(2)
	assert_false(bool(pk.call(&"is_available", i)), "dentro do raio (%s m) coleta em ate 2 frames" % (radius - 0.2))
	assert_eq(int(p.call(&"get_upgrade_stacks", VELOCIDADE)), 1, "coletar aplica o item (D-157: 1 pilha)")


func test_item_coletado_some_e_nao_reaparece() -> void:
	var m: Node = await _mode({"seed_items": true})
	var pk: Node = _pickups(m)
	var p: Node3D = _player(m)
	if pk == null or p == null:
		return
	var i: int = _index_of(pk, ATAQUE)
	if i < 0:
		return
	assert_eq(int(pk.call(&"get_active_count")), 3, "3 itens soltos")
	assert_true(await _collect(m, pk, p, i), "coletou")
	var vis: Node3D = pk.call(&"get_visual", i) as Node3D
	assert_false(vis.is_visible_in_tree(), "item coletado some")
	assert_eq(int(pk.call(&"get_active_count")), 2, "a vaga volta ao pool")
	_place(m, p, 0.0, 0.0)
	await _step(60 * 70)  # 70 s: D-133, nada reaparece por tempo (o item solto tem vida 9999 s)
	assert_false(bool(pk.call(&"is_available", i)), "D-133: nao ha reaparecimento")
	assert_eq(int(pk.call(&"get_active_count")), 2, "continuam so os 2 que nao foram pegos")
	assert_eq(Log.find(LOG_CAT, "respawned").size(), 0, "nenhum evento respawned")


func test_sem_reaparecimento_nos_dados_nem_no_modo() -> void:
	var d: Resource = _data()
	if d == null:
		return
	assert_false("respawn_seconds" in d, "D-133: PickupSet.respawn_seconds saiu")
	var s: GDScript = need_script(PICKUPS_SCRIPT)
	if s != null:
		var code: String = ""
		for l: String in s.source_code.split("\n"):
			if not l.strip_edges().begins_with("#"):
				code += l.substr(0, maxi(l.find(" #"), 0) if l.find(" #") >= 0 else l.length()).to_lower() + "\n"
		assert_false(code.contains("respawn"), "D-133: o codigo de kiting_pickups.gd nao tem mais reaparecimento")
		assert_false(code.contains("recall") or code.contains("scatter"), "D-133: nem recall nem espalhamento")


## D-116: as armas nao estao mais no mapa; trocar de arma e equip_weapon (montagem / teclas 1 e 2).
func test_arma_troca_com_equip_weapon_e_loga() -> void:
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null:
		return
	p.call(&"equip_weapon", _weapon(ARCO))
	assert_eq(str(p.call(&"get_weapon_id")), ARCO, "equipou o Arco Longo")
	p.call(&"equip_weapon", _weapon(BESTA))
	assert_eq(str(p.call(&"get_weapon_id")), BESTA, "uma arma por vez: a besta substitui o arco")
	var base_range: float = num(p, "attack_range")
	assert_almost_eq(float(p.call(&"get_attack_range")), base_range, EPS, "o bonus do arco saiu com a troca")
	var ev: Array[Dictionary] = Log.find(LOG_CAT, "weapon_change")
	assert_eq(ev.size(), 2, "log pickup/weapon_change a cada troca")
	if ev.size() == 2:
		assert_eq(str((ev[0]["data"] as Dictionary).get("from", "")), DEFAULT_WEAPON, "1a troca: from")
		assert_eq(str((ev[0]["data"] as Dictionary).get("to", "")), ARCO, "1a troca: to")
		assert_eq(str((ev[1]["data"] as Dictionary).get("from", "")), ARCO, "2a troca: from")
		assert_eq(str((ev[1]["data"] as Dictionary).get("to", "")), BESTA, "2a troca: to")
	assert_eq(Log.find(LOG_CAT, "collected").size(), 0, "D-116: nenhuma arma coletada no mapa")
	# Pegar a arma que ja esta na mao nao e troca.
	p.call(&"equip_weapon", _weapon(BESTA))
	await _step(1)
	assert_eq(Log.find(LOG_CAT, "weapon_change").size(), 2, "mesma arma de novo nao loga troca")


## D-116: a arma vem da montagem; o reinicio de fase mantem a arma na mao (antes, D-093: voltava a
## padrao). D-157: as melhorias sao permanentes na partida, entao o reinicio de fase tambem as mantem
## (antes, D-037: os aprimoramentos acabavam).
func test_reinicio_de_fase_mantem_a_arma_e_as_melhorias() -> void:
	var d: Resource = _data()
	var m: Node = await _mode({"weapons": [CANHAO]})
	var p: Node3D = _player(m)
	if p == null or d == null:
		return
	p.call(&"add_upgrade", _item(d, VELOCIDADE))
	p.call(&"add_upgrade", _item(d, ATAQUE))
	var bv: float = float(p.call(&"get_upgrade_bonus", VELOCIDADE))
	var ba: float = float(p.call(&"get_upgrade_bonus", ATAQUE))
	await _step(1)
	assert_eq(str(p.call(&"get_weapon_id")), CANHAO)
	p.call(&"take_hit", 1.0, "teste", "auto")
	await _step(2)
	var run: Object = m.call(&"get_run") as Object
	assert_gte(int(run.get("phase_restarts")), 1, "o acerto reiniciou a fase (D-023)")
	assert_eq(str(p.call(&"get_weapon_id")), CANHAO, "D-116: a arma da montagem continua no reinicio")
	assert_eq(int(p.call(&"get_upgrade_stacks", VELOCIDADE)), 1, "D-157: a melhoria continua no reinicio")
	assert_eq(int(p.call(&"get_upgrade_stacks", ATAQUE)), 1, "D-157: a melhoria continua no reinicio")
	var nums: Array = WEAPON_NUMBERS[CANHAO]
	assert_almost_eq(float(p.call(&"attack_damage")), num(p, "base_attack_damage") * float(nums[2]), EPS, "dano do canhao, sem R")
	assert_almost_eq(float(p.call(&"get_attack_interval")), num(p, "attack_cooldown") / (float(nums[1]) * (1.0 + ba)), EPS,
			"intervalo do canhao com a melhoria de ataque")
	assert_almost_eq(float(p.call(&"current_move_speed")), num(p, "move_speed") * (1.0 + bv), EPS, "velocidade com a melhoria")


## D-157 (antes: aprimoramento de 20 s que pegar de novo renovava sem acumular): cada coleta soma uma
## pilha permanente, que nao expira; nada de buff_start/buff_end.
func test_melhoria_coletada_acumula_e_nao_expira() -> void:
	var m: Node = await _mode({"seed_items": true})
	var pk: Node = _pickups(m)
	var p: Node3D = _player(m)
	if pk == null or p == null:
		return
	var i: int = _index_of(pk, VELOCIDADE)
	if i < 0:
		return
	assert_true(await _collect(m, pk, p, i), "coletou")
	assert_eq(int(p.call(&"get_upgrade_stacks", VELOCIDADE)), 1, "1 pilha")
	var b1: float = float(p.call(&"get_upgrade_bonus", VELOCIDADE))
	var base: float = num(p, "move_speed")
	assert_gt(b1, 0.0, "a pilha da bonus")
	assert_almost_eq(float(p.call(&"current_move_speed")), base * (1.0 + b1), EPS, "velocidade com a pilha")
	await _step(60 * 22)  # 22 s: mais que os 20 s do antigo aprimoramento
	assert_eq(int(p.call(&"get_upgrade_stacks", VELOCIDADE)), 1, "D-157: nao expira")
	assert_almost_eq(float(p.call(&"current_move_speed")), base * (1.0 + b1), EPS, "o bonus continua")
	var q: Vector3 = p.global_position
	var j: int = int(pk.call(&"drop_item", VELOCIDADE, q.x, q.z))
	assert_gte(j, 0, "caiu outra melhoria de velocidade")
	await _step(3)
	assert_eq(int(p.call(&"get_upgrade_stacks", VELOCIDADE)), 2, "pegar de novo soma (nao renova)")
	var b2: float = float(p.call(&"get_upgrade_bonus", VELOCIDADE))
	assert_gt(b2, b1, "2 pilhas valem mais que 1")
	assert_lt(b2, 2.0 * b1, "retorno decrescente: a 2a vale menos que a 1a")
	assert_eq(Log.find(LOG_CAT, "buff_start").size(), 0, "D-157: sem buff_start")
	assert_eq(Log.find(LOG_CAT, "buff_end").size(), 0, "D-157: sem buff_end")
	assert_eq(Log.find(LOG_CAT, "collected").size(), 2, "log pickup/collected a cada coleta")


func test_coleta_toca_o_som_do_item() -> void:
	var d: Resource = _data()
	var m: Node = await _mode({"seed_items": true})
	var pk: Node = _pickups(m)
	var p: Node3D = _player(m)
	if pk == null or p == null or d == null:
		return
	for id: String in [VELOCIDADE, RECARGA]:  # D-116: so aprimoramentos no mapa
		var i: int = _index_of(pk, id)
		if i < 0:
			continue
		var snd: String = str(_item(d, id).get("sound"))
		var n0: int = Log.find("sfx", snd).size()
		assert_true(await _collect(m, pk, p, i), "coletou %s" % id)
		assert_eq(Log.find("sfx", snd).size(), n0 + 1, "%s toca o som '%s' uma vez" % [id, snd])


## D-133: o determinismo da queda (mesmos itens nos mesmos pontos) esta em test_drops_d133.gd.
func test_coleta_deterministica_do_mesmo_item() -> void:
	var counts: Array = []
	for r: int in 2:
		Log.clear_buffer()
		var m: Node = await _mode({"seed_items": true})
		var pk: Node = _pickups(m)
		var p: Node3D = _player(m)
		if pk == null or p == null:
			return
		var pts: Array = []
		for i: int in int(pk.call(&"get_count")):
			if bool(pk.call(&"is_available", i)):
				pts.append([str(pk.call(&"get_item_id", i)), _point(pk, i)])
		var i0: int = _index_of(pk, RECARGA)
		assert_true(await _collect(m, pk, p, i0), "coletou")
		counts.append([pts, float(p.call(&"get_upgrade_bonus", RECARGA))])
		m.queue_free()
		await _step(1)
	assert_eq(counts[0][0], counts[1][0], "mesmos itens nos mesmos pontos")
	assert_almost_eq(float(counts[0][1]), float(counts[1][1]), 0.0001, "mesmo bonus da melhoria (D-157)")


# === contas dos atributos ========================================================

func test_formulas_de_cada_arma() -> void:
	var d: Resource = _data()
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null or d == null:
		return
	var rng: float = num(p, "attack_range")
	var cd: float = num(p, "attack_cooldown")
	var dmg: float = num(p, "base_attack_damage")
	var kit: Resource = p.get("kit") as Resource
	var pspeed: float = float(kit.get("attack_projectile_speed"))
	assert_almost_eq(float(p.call(&"get_attack_range")), rng, EPS, "padrao: alcance base")
	assert_almost_eq(float(p.call(&"get_attack_interval")), cd, EPS, "padrao: intervalo base")
	assert_almost_eq(float(p.call(&"attack_damage")), dmg, EPS, "padrao: dano base")
	assert_almost_eq(float(p.call(&"get_attack_projectile_speed")), pspeed, EPS, "padrao: projetil do kit")
	assert_almost_eq(float(p.call(&"get_attack_aoe_radius")), 0.0, EPS, "padrao: sem area")
	for id: String in WEAPON_IDS:
		var it: Resource = _item(d, id)
		p.call(&"equip_weapon", it)
		var nums: Array = WEAPON_NUMBERS[id]
		assert_eq(str(p.call(&"get_weapon_id")), id)
		assert_almost_eq(float(p.call(&"get_attack_range")), rng * float(nums[0]), EPS, "%s: alcance" % id)
		assert_almost_eq(float(p.call(&"get_attack_interval")), cd / float(nums[1]), EPS, "%s: intervalo = base / vel. de ataque" % id)
		assert_almost_eq(float(p.call(&"attack_damage")), dmg * float(nums[2]), EPS, "%s: dano" % id)
		assert_almost_eq(float(p.call(&"get_attack_projectile_speed")), pspeed * float(it.get("projectile_speed_mult")), EPS,
				"%s: velocidade do projetil" % id)
		assert_almost_eq(float(p.call(&"get_attack_aoe_radius")), float(it.get("aoe_radius")), EPS, "%s: area" % id)
	p.call(&"equip_weapon", null)
	assert_eq(str(p.call(&"get_weapon_id")), DEFAULT_WEAPON, "equip_weapon(null) volta a padrao")
	assert_almost_eq(float(p.call(&"get_attack_range")), rng, EPS, "padrao de novo")
	assert_almost_eq(num(p, "attack_range"), rng, EPS, "attack_range continua o valor base do elo")
	assert_almost_eq(num(p, "attack_cooldown"), cd, EPS, "attack_cooldown continua o valor base do elo")


func test_formulas_dos_aprimoramentos_e_combinacoes() -> void:
	var d: Resource = _data()
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null or d == null:
		return
	var cd: float = num(p, "attack_cooldown")
	var speed: float = num(p, "move_speed")
	var base_cd: Dictionary = {}
	for s: String in SLOTS:
		base_cd[s] = float(p.call(&"cooldown_duration", s))
	# D-157: uma pilha de cada melhoria; o bonus (fracao) vem de get_upgrade_bonus (numeros em test_melhorias_d157).
	p.call(&"add_upgrade", _item(d, VELOCIDADE))
	var bv: float = float(p.call(&"get_upgrade_bonus", VELOCIDADE))
	assert_gt(bv, 0.0, "a pilha de velocidade da bonus")
	assert_almost_eq(float(p.call(&"current_move_speed")), speed * (1.0 + bv), EPS, "velocidade x (1 + bonus)")
	p.call(&"add_upgrade", _item(d, ATAQUE))
	var ba: float = float(p.call(&"get_upgrade_bonus", ATAQUE))
	assert_almost_eq(float(p.call(&"get_attack_interval")), cd / (1.0 + ba), EPS, "intervalo / (1 + bonus de ataque)")
	p.call(&"add_upgrade", _item(d, RECARGA))
	var br: float = float(p.call(&"get_upgrade_bonus", RECARGA))
	for s: String in SLOTS:
		assert_almost_eq(float(p.call(&"cooldown_duration", s)), float(base_cd[s]) * (1.0 - br), EPS, "recarga x (1 - bonus) em %s" % s)
	# Arma + melhoria de ataque: multiplicam.
	p.call(&"equip_weapon", _item(d, BESTA))
	assert_almost_eq(float(p.call(&"get_attack_interval")), cd / (1.5 * (1.0 + ba)), EPS, "besta x ataque")
	p.call(&"equip_weapon", _item(d, ARCO))
	assert_almost_eq(float(p.call(&"get_attack_interval")), cd / (0.85 * (1.0 + ba)), EPS, "arco x ataque")
	p.call(&"equip_weapon", _item(d, CANHAO))
	assert_almost_eq(float(p.call(&"get_attack_interval")), cd / (0.8 * (1.0 + ba)), EPS, "canhao x ataque")
	# Recarga x cartas (cooldown_mult, D-067): multiplicativo.
	var aug: Resource = null
	for v: Variant in (load(AUGMENTS) as Resource).get("augments") as Array:
		if str((v as Resource).get("id")) == "recarga_comum":
			aug = v as Resource
	assert_not_null(aug, "carta recarga_comum")
	if aug != null:
		p.call(&"apply_augment", aug)
		for s: String in SLOTS:
			assert_almost_eq(float(p.call(&"cooldown_duration", s)), float(base_cd[s]) * 0.8 * (1.0 - br), EPS,
					"recarga x carta -20%% em %s" % s)
	# Velocidade x W (D-069): multiplica tambem.
	var kit: Resource = p.get("kit") as Resource
	p.call(&"cast_w")
	await _step(1)
	assert_almost_eq(float(p.call(&"current_move_speed")), speed * (1.0 + float(kit.get("w_speed_bonus"))) * (1.0 + bv), EPS,
			"velocidade x W")


func test_arco_longo_ataca_de_mais_longe() -> void:
	var d: Resource = _data()
	for armed: bool in [false, true]:
		var m: Node = await _mode({"enemies": [[6.9, 0, 0]]})
		var p: Node3D = _player(m)
		if p == null or d == null:
			return
		var base_range: float = num(p, "attack_range")
		var e: Node3D = _enemy(m, 0)
		var dist: float = _ground_dist(e.global_position, p.global_position)
		assert_between(dist, base_range * 1.1, base_range * 1.35, "inimigo alem do alcance base, dentro do arco")
		if armed:
			p.call(&"equip_weapon", _item(d, ARCO))
		var start: Vector3 = p.global_position
		p.call(&"command_attack", e)
		await _step(3)
		if armed:
			assert_gt(float(p.call(&"attack_cooldown_remaining")), 0.0, "arco: atira sem andar")
			assert_lt(_ground_dist(p.global_position, start), 0.05, "arco: nao precisou se aproximar")
		else:
			assert_almost_eq(float(p.call(&"attack_cooldown_remaining")), 0.0, EPS, "padrao: ainda fora do alcance")
			assert_gt(_ground_dist(p.global_position, start), 0.1, "padrao: anda ate o alcance")
		m.queue_free()
		await _step(1)


func test_intervalo_real_entre_ataques_segue_a_arma_e_o_aprimoramento() -> void:
	var d: Resource = _data()
	var m: Node = await _mode({"enemies": [[3, 0, 0]]})
	var p: Node3D = _player(m)
	if p == null or d == null:
		return
	p.call(&"equip_weapon", _item(d, BESTA))
	p.call(&"add_upgrade", _item(d, ATAQUE))
	var want: float = num(p, "attack_cooldown") / (1.5 * (1.0 + float(p.call(&"get_upgrade_bonus", ATAQUE))))
	assert_almost_eq(float(p.call(&"get_attack_interval")), want, EPS)
	p.call(&"command_attack", _enemy(m, 0))
	var f: int = 0
	while float(p.call(&"attack_cooldown_remaining")) <= 0.0 and f < 30:
		await get_tree().physics_frame
		f += 1
	assert_almost_eq(float(p.call(&"attack_cooldown_remaining")), want, FRAME + EPS, "o ataque poe o intervalo da arma x aprimoramento")
	# Frames ate o proximo disparo (o tempo volta a subir).
	var prev: float = float(p.call(&"attack_cooldown_remaining"))
	var frames: int = 0
	while frames < 120:
		await get_tree().physics_frame
		frames += 1
		var now: float = float(p.call(&"attack_cooldown_remaining"))
		if now > prev + EPS:
			break
		prev = now
	assert_almost_eq(float(frames) * FRAME, want, 2.0 * FRAME, "tempo real entre dois ataques")


func test_dano_real_do_ataque_segue_a_arma() -> void:
	var d: Resource = _data()
	for id: String in [BESTA, CANHAO]:
		var m: Node = await _mode({"enemies": [[3, 0, 0]]})
		var p: Node3D = _player(m)
		if p == null or d == null:
			return
		p.call(&"equip_weapon", _item(d, id))
		var e: Node3D = _enemy(m, 0)
		var hp0: float = num(e, "hp")
		p.call(&"command_attack", e)
		var f: int = 0
		while num(e, "hp") >= hp0 and f < 120:
			await get_tree().physics_frame
			f += 1
		var want: float = num(p, "base_attack_damage") * float((WEAPON_NUMBERS[id] as Array)[2])
		assert_almost_eq(hp0 - num(e, "hp"), want, 0.01, "%s: dano real do 1o acerto" % id)
		m.queue_free()
		await _step(1)


func test_velocidade_real_com_aprimoramento() -> void:
	var d: Resource = _data()
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null or d == null:
		return
	p.call(&"add_upgrade", _item(d, VELOCIDADE))
	p.call(&"add_upgrade", _item(d, VELOCIDADE))
	var factor: float = 1.0 + float(p.call(&"get_upgrade_bonus", VELOCIDADE))
	var start: Vector3 = p.global_position
	p.call(&"command_move", start + Vector3(8.0, 0.0, 0.0))
	await _step(2)
	var a: Vector3 = p.global_position
	await _step(30)
	var moved: float = _ground_dist(p.global_position, a)
	assert_almost_eq(moved, num(p, "move_speed") * factor * 30.0 * FRAME, 0.05, "anda mais rapido de verdade com as pilhas (D-157)")


func test_recarga_real_com_aprimoramento() -> void:
	var d: Resource = _data()
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null or d == null:
		return
	var kit: Resource = p.get("kit") as Resource
	p.call(&"add_upgrade", _item(d, RECARGA))
	var f: float = 1.0 - float(p.call(&"get_upgrade_bonus", RECARGA))
	p.call(&"cast_w")
	p.call(&"cast_q", p.global_position + Vector3(2.0, 0.0, 0.0))
	assert_almost_eq(float(p.call(&"cooldown_remaining", "w")), float(kit.get("w_cooldown")) * f, EPS, "W: recarga reduzida pela pilha")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "q")), float(kit.get("q_cooldown")) * f, EPS, "Q: recarga reduzida pela pilha")


func test_canhao_projetil_mais_lento() -> void:
	var d: Resource = _data()
	var frames: Dictionary = {}
	var mult: float = 1.0
	for id: String in ["", CANHAO]:
		var m: Node = await _mode({"enemies": [[5, 0, 0]]})
		var p: Node3D = _player(m)
		if p == null or d == null:
			return
		if id != "":
			p.call(&"equip_weapon", _item(d, id))
			mult = float(_item(d, id).get("projectile_speed_mult"))
		var e: Node3D = _enemy(m, 0)
		var hp0: float = num(e, "hp")
		p.call(&"command_attack", e)
		var f: int = 0
		while num(e, "hp") >= hp0 and f < 240:
			await get_tree().physics_frame
			f += 1
		frames[id] = f
		m.queue_free()
		await _step(1)
	var kit_speed: float = float((load("res://data/kit_jogavel.tres") as Resource).get("attack_projectile_speed"))
	var extra: float = (5.0 / (kit_speed * mult) - 5.0 / kit_speed) * 60.0
	assert_gte(float(frames[CANHAO]), float(frames[""]) + extra * 0.6,
			"canhao: o projetil leva mais tempo ate o alvo (%s vs %s frames)" % [frames[CANHAO], frames[""]])


func test_canhao_dano_em_area_so_no_raio() -> void:
	var d: Resource = _data()
	if d == null:
		return
	var aoe: float = float(_item(d, CANHAO).get("aoe_radius"))
	if aoe <= 0.0:
		fail_test("canhao sem aoe_radius")
		return
	var far: float = aoe + 1.0
	for id: String in [CANHAO, "", ARCO, BESTA]:
		var m: Node = await _mode({"enemies": [[4, 0, 0], [4, 0, 1.1], [4, 0, -far]]})
		var p: Node3D = _player(m)
		if p == null:
			return
		if id != "":
			p.call(&"equip_weapon", _item(d, id))
		var a: Node3D = _enemy(m, 0)
		var b: Node3D = _enemy(m, 1)
		var c: Node3D = _enemy(m, 2)
		assert_lt(_ground_dist(a.global_position, b.global_position), aoe, "B dentro da area de A")
		assert_gt(_ground_dist(a.global_position, c.global_position), aoe, "C fora da area de A")
		var hp_a: float = num(a, "hp")
		var hp_b: float = num(b, "hp")
		var hp_c: float = num(c, "hp")
		var dmg: float = float(p.call(&"attack_damage"))
		p.call(&"command_attack", a)
		var f: int = 0
		while num(a, "hp") >= hp_a and f < 240:
			await get_tree().physics_frame
			f += 1
		await _step(2)
		var tag: String = id if id != "" else DEFAULT_WEAPON
		assert_almost_eq(hp_a - num(a, "hp"), dmg, 0.01, "%s: alvo leva o dano" % tag)
		if id == CANHAO:
			assert_almost_eq(hp_b - num(b, "hp"), dmg, 0.01, "canhao: vizinho dentro do raio leva o mesmo dano")
		else:
			assert_almost_eq(num(b, "hp"), hp_b, EPS, "%s: sem dano em area" % tag)
		assert_almost_eq(num(c, "hp"), hp_c, EPS, "%s: fora do raio nao leva dano" % tag)
		m.queue_free()
		await _step(1)


# === visual, nevoa, HUD ============================================================

func test_itens_na_nevoa_so_aparecem_dentro_da_visao() -> void:
	var d: Resource = _data()
	var m: Node = await _mode({"seed_items": true})
	var pk: Node = _pickups(m)
	var p: Node3D = _player(m)
	if pk == null or p == null or d == null:
		return
	var fog: Node = m.call(&"get_fog") as Node
	fog.call(&"refresh")
	await _step(6)
	# D-133: um item solto longe dela (fora da visao) para conferir a nevoa.
	var far: Variant = null
	for dist: float in [90.0, 70.0, 110.0, 60.0]:
		for k: int in 24:
			var a: float = TAU * float(k) / 24.0
			if far == null and bool(m.call(&"is_walkable", cos(a) * dist, sin(a) * dist)):
				far = Vector2(cos(a) * dist, sin(a) * dist)
	if far != null:
		pk.call(&"drop_item", "recarga", (far as Vector2).x, (far as Vector2).y)
		await _step(3)
	var hidden: int = 0
	for i: int in int(pk.call(&"get_count")):
		if not bool(pk.call(&"is_available", i)):
			continue
		var q: Vector3 = _point(pk, i)
		var vis: Node3D = pk.call(&"get_visual", i) as Node3D
		if not bool(fog.call(&"is_point_visible", q.x, q.z)):
			hidden += 1
			assert_false(vis.is_visible_in_tree(), "item %d fora da visao nao e desenhado" % i)
	assert_gt(hidden, 0, "algum item comeca fora da visao")
	var i0: int = _index_of(pk, RECARGA)  # D-116: so aprimoramentos no mapa
	if i0 < 0:
		return
	var q0: Vector3 = _point(pk, i0)
	assert_true(_stand_in_sight(m, p, fog, q0, float(d.get("pickup_radius"))), "achou um ponto de onde ver o item")
	await _step(6)
	assert_true(bool(pk.call(&"is_available", i0)), "nao coletou de longe")
	assert_true((pk.call(&"get_visual", i0) as Node3D).is_visible_in_tree(), "item dentro da visao aparece")
	# Coletado dentro da visao: continua escondido ate reaparecer.
	assert_true(await _collect(m, pk, p, i0), "coletou")
	fog.call(&"refresh")
	await _step(6)
	assert_false((pk.call(&"get_visual", i0) as Node3D).is_visible_in_tree(), "coletado nao aparece mesmo na visao")


func test_cada_item_tem_visual_emissivo_distinto_e_animado() -> void:
	var d: Resource = _data()
	var m: Node = await _mode({"seed_items": true})
	var pk: Node = _pickups(m)
	var p: Node3D = _player(m)
	if pk == null or p == null or d == null:
		return
	var fog: Node = m.call(&"get_fog") as Node
	var sigs: Dictionary = {}
	for id: String in BUFF_IDS:  # D-116: as armas sairam do mapa
		var i: int = _index_of(pk, id)
		if i < 0:
			continue
		var vis: Node3D = pk.call(&"get_visual", i) as Node3D
		var sig: Array = _signature(vis)
		assert_false(sig.is_empty(), "%s: tem desenho emissivo (StandardMaterial3D com emissao ou ShaderMaterial)" % id)
		if sig.is_empty():
			continue
		sigs[id] = sig
		# Animado: dentro da visao, gira ou flutua.
		var q: Vector3 = _point(pk, i)
		if not _stand_in_sight(m, p, fog, q, float(d.get("pickup_radius"))):
			fail_test("%s: nao achou ponto de onde ver o item" % id)
			continue
		await _step(2)
		var geo: Array[GeometryInstance3D] = _geometry(vis)
		var before: Array[Transform3D] = []
		for g: GeometryInstance3D in geo:
			before.append(g.global_transform)
		await _step(20)
		var moved: bool = false
		for k: int in geo.size():
			var t: Transform3D = geo[k].global_transform
			if t.origin.distance_to(before[k].origin) > 0.005 or not t.basis.is_equal_approx(before[k].basis):
				moved = true
		assert_true(moved, "%s: o visual gira/flutua" % id)
	var ids: Array = sigs.keys()
	for a: int in ids.size():
		for b: int in range(a + 1, ids.size()):
			var sa: Array = sigs[ids[a]]
			var sb: Array = sigs[ids[b]]
			var same_mesh: bool = sa[0] == sb[0] and (sa[1] as Vector3).is_equal_approx(sb[1] as Vector3)
			var ca: Color = sa[2]
			var cb: Color = sb[2]
			var color_diff: float = Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length()
			assert_true(not same_mesh or color_diff >= 0.15,
					"%s e %s precisam ser diferentes (forma ou cor emissiva)" % [ids[a], ids[b]])


## D-157: as melhorias nao tem mais tempo; o HUD mostra as pilhas (UpgradeStacks, detalhes em test_melhorias_d157).
func test_hud_mostra_arma_e_pilhas_das_melhorias() -> void:
	var d: Resource = _data()
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null or d == null:
		return
	var label: Label = m.find_child("WeaponLabel", true, false) as Label
	var icon: Node = m.find_child("WeaponIcon", true, false)
	var stacks: Node = m.find_child("UpgradeStacks", true, false)
	assert_not_null(label, "Label WeaponLabel no HUD do modo")
	assert_not_null(icon, "WeaponIcon (TextureRect ou Label) no HUD do modo")
	assert_not_null(stacks, "D-157: UpgradeStacks (Control) no HUD do modo")
	if label == null or icon == null or stacks == null:
		return
	assert_true(_visible_in_tree(label), "nome da arma visivel")
	assert_true(_visible_in_tree(icon), "icone da arma visivel")
	var jato: Resource = _weapon(DEFAULT_WEAPON)
	if jato == null:
		return
	assert_true(label.text.contains(str(jato.get("name"))), "mostra a arma padrao (Jato d'Agua, D-116)")
	var icons: Array = [_icon_content(icon)]
	assert_not_null(icons[0], "icone com textura ou texto")
	for id: String in WEAPON_IDS:
		p.call(&"equip_weapon", _item(d, id))
		await _step(2)
		var nm: String = str(_item(d, id).get("name"))
		assert_true(label.text.contains(nm), "WeaponLabel mostra '%s' (tem '%s')" % [nm, label.text])
		var c: Variant = _icon_content(icon)
		assert_false(icons.has(c), "%s: icone proprio" % id)
		icons.append(c)
	p.call(&"add_upgrade", _item(d, VELOCIDADE))
	p.call(&"add_upgrade", _item(d, VELOCIDADE))
	p.call(&"add_upgrade", _item(d, ATAQUE))
	await _step(2)
	var vn: String = str(_item(d, VELOCIDADE).get("name"))
	var shown: Dictionary = {}
	for n: Node in stacks.find_children("*", "Control", true, false):
		if n.has_meta(&"upgrade_id") and (n as Control).is_visible_in_tree():
			shown[str(n.get_meta(&"upgrade_id"))] = true
	assert_true(shown.has(VELOCIDADE) and shown.has(ATAQUE), "as melhorias com pilhas aparecem no HUD (%s)" % [shown.keys()])
	assert_false(shown.has(RECARGA), "sem pilhas de recarga, a entrada dela nao aparece")
	await _step(60 * 21)
	shown.clear()
	for n: Node in stacks.find_children("*", "Control", true, false):
		if n.has_meta(&"upgrade_id") and (n as Control).is_visible_in_tree():
			shown[str(n.get_meta(&"upgrade_id"))] = true
	assert_true(shown.has(VELOCIDADE), "D-157: %s continua no HUD depois de 21 s (nao expira)" % vn)


# === performance ==================================================================

func test_itens_em_pool_sem_criar_nos() -> void:
	var m: Node = await _mode({"seed_items": true})
	var pk: Node = _pickups(m)
	var p: Node3D = _player(m)
	if pk == null or p == null:
		return
	var ids0: Dictionary = {}
	for n: Node in pk.find_children("*", "", true, false):
		ids0[n.get_instance_id()] = true
	var i: int = _index_of(pk, ATAQUE)
	if i < 0:
		return
	for k: int in 2:
		assert_true(await _collect(m, pk, p, i), "coletou (%d)" % k)
		_place(m, p, 0.0, 0.0)
		i = int(pk.call(&"drop_item", ATAQUE, 6.0 + float(k), 6.0))
		assert_gte(i, 0, "caiu de novo (%d)" % k)
		await _step(2)
	var ids1: Dictionary = {}
	for n: Node in pk.find_children("*", "", true, false):
		ids1[n.get_instance_id()] = true
	assert_eq(ids1.size(), ids0.size(), "coletar/soltar nao cria nem apaga nos")
	for id: int in ids0:
		assert_true(ids1.has(id), "os mesmos nos (pool): nada recriado")


func test_atualizacao_dos_itens_nao_aloca_por_frame() -> void:
	var s: GDScript = need_script(PICKUPS_SCRIPT)
	if s == null:
		return
	var funcs: Dictionary = _functions(s.source_code)
	var bad: RegEx = RegEx.create_from_string(FORBIDDEN)
	var problems: PackedStringArray = PackedStringArray()
	var has_tick: bool = false
	for fname: String in funcs:
		if not _per_frame(fname):
			continue
		has_tick = true
		for hit: RegExMatch in bad.search_all(str(funcs[fname])):
			problems.append("%s(): '%s'" % [fname, hit.get_string()])
	assert_true(has_tick, "os itens se atualizam por _physics_process/_process/tick/update")
	assert_eq(problems.size(), 0, "alocacao nas funcoes por frame dos itens:\n  %s" % "\n  ".join(problems))


# === balanceamento ======================================================

func test_sem_itens_com_pickups_false() -> void:
	var m: Node = await _mode({"pickups": false})
	if m == null:
		return
	assert_null(m.call(&"get_pickups"), "pickups=false: get_pickups() devolve null")
	assert_null(m.find_child(PICKUPS_NODE, true, false), "pickups=false: nada montado")
	await _step(10)
	assert_eq(Log.find(LOG_CAT).size(), 0, "pickups=false: nenhum evento de item")


func test_balance_runner_desliga_os_itens() -> void:
	var s: GDScript = need_script(BALANCE_RUNNER)
	if s == null:
		return
	var runner: Object = s.new()
	var mode: Node = runner.call(&"_start", "res://src/modes/kiting/kiting_mode.tscn", self, "bronze") as Node
	if mode == null:
		fail_test("BalanceRunner._start nao devolveu o modo")
		return
	var ok_method: bool = need_method(mode, "get_pickups")
	if ok_method:
		assert_null(mode.call(&"get_pickups"), "D-093: o BalanceRunner joga sem itens")
	assert_null(mode.find_child(PICKUPS_NODE, true, false), "D-093: nenhum item montado na simulacao")
	runner.call(&"_finish", mode, self)


func test_bot_nao_conhece_os_itens() -> void:
	var s: GDScript = need_script(KITING_BOT)
	if s == null:
		return
	var src: String = s.source_code.to_lower()
	assert_false(src.contains("pickup"), "D-093: o bot nao coleta itens")
	assert_false(src.contains("coletave"), "D-093: o bot nao coleta itens")
	assert_false(src.contains("weapon"), "D-093: o bot nao usa armas")

