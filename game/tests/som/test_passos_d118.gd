extends "res://tests/_support/contract_test.gd"
## D-118: passos reais da heroina no Kiting. Gravacoes Kenney Impact Sounds (footstep_*, CC0),
## variacoes sem repetir seguido, conjunto por tipo de chao (pedra/laje x grama/terra), cadencia
## ligada a velocidade, baixos, sem som parada/Flash/Q/atordoada/congelada/pausada, sem alocacao
## por quadro. Unidade `Footsteps` (res://src/core/footsteps.gd) + integracao no modo.
## Contrato: tests/CONTRATO_som.md, secao D-118.

const WAV = preload("res://tests/_support/audio_wav.gd")

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const SONS_DATA: String = "res://data/sons.tres"
const PASSOS_DATA: String = "res://data/passos.tres"
const FOOTSTEPS: String = "res://src/core/footsteps.gd"
const CREDITOS: String = "res://assets/sons/CREDITOS.md"
const GROUPS: PackedStringArray = ["stone", "grass"]
## Gravacao Kenney de origem de cada grupo (citada na linha de CREDITOS.md).
const SOURCE_PREFIX: Dictionary = {"stone": "footstep_concrete", "grass": "footstep_grass"}
const MIN_VARIANTS: int = 3
const STEP_MAX_S: float = 0.30
const STEP_MIN_DB: float = -20.0
const STEP_MAX_DB: float = -18.0
## Passos ficam abaixo do lancamento de fogo da heroina (nivel ativo + banco), em dB.
const BELOW_HERO_SHOT_DB: float = 2.0
const MAX_STEP_VOICES: float = 2.0
const DT: float = 1.0 / 60.0
const SPEED: float = 5.0
const SEED_MAP: int = 7001
const SEARCH_HALF: int = 60
const RUN_LEN: float = 12.0
const ALLOC_FORBIDDEN: PackedStringArray = [".new(", ".duplicate(", ".instantiate(", "load(", "Array(", ".append(",
	".push_back(", ".push_front(", ".insert(", ".resize(", "= []", "= {}"]


# --- apoio ------------------------------------------------------------------

func _params() -> Resource:
	if not ResourceLoader.exists(PASSOS_DATA):
		fail_test("contrato: falta %s (FootstepParams)" % PASSOS_DATA)
		return null
	var p: Resource = load(PASSOS_DATA) as Resource
	if p == null:
		fail_test("contrato: %s nao carregou" % PASSOS_DATA)
		return null
	for prop: String in ["stride_length", "ground_groups", "variants"]:
		if not need_prop(p, prop):
			return null
	return p


func _bank() -> Resource:
	return load(SONS_DATA) as Resource


func _bank_db(bank: Resource, ev: String) -> float:
	return float(bank.get("volume_db")) + float((bank.get("volumes") as Dictionary).get(ev, 0.0))


func _footsteps(p: Resource) -> RefCounted:
	var s: GDScript = need_script(FOOTSTEPS)
	if s == null:
		return null
	var f: Variant = s.new(p)
	if not (f is RefCounted) or not need_method(f, "tick"):
		return null
	return f as RefCounted


func _events_of(p: Resource, group: String) -> PackedStringArray:
	var v: Dictionary = p.get("variants") as Dictionary
	return PackedStringArray(v.get(group, PackedStringArray()))


func _all_events(p: Resource) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for g: String in GROUPS:
		out.append_array(_events_of(p, g))
	return out


func _stride(p: Resource) -> float:
	return float(p.get("stride_length"))


## Passos tocados em `seconds` andando a `speed` sobre `terrain` (a unidade, quadro a quadro).
func _walk(f: RefCounted, speed: float, terrain: String, seconds: float) -> Array[String]:
	var out: Array[String] = []
	var n: int = int(seconds / DT)
	for i: int in n:
		var ev: String = str(f.call(&"tick", DT, speed, terrain))
		if ev != "":
			out.append(ev)
	return out


func _step_logs() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in Log.find("sfx"):
		if str(e["ev"]).begins_with("step_"):
			out.append(str(e["ev"]))
	return out


# --- 1. dados e arquivos ----------------------------------------------------

func test_dados_dos_passos_dois_conjuntos_com_3_ou_mais_variacoes() -> void:
	var p: Resource = _params()
	var bank: Resource = _bank()
	if p == null or bank == null:
		return
	assert_between(_stride(p), 1.2, 3.0, "D-118: stride_length (m por passo) entre 1,2 e 3,0")
	var sounds: Dictionary = bank.get("sounds") as Dictionary
	var files: Dictionary = {}
	for g: String in GROUPS:
		var evs: PackedStringArray = _events_of(p, g)
		assert_gte(evs.size(), MIN_VARIANTS, "D-118: grupo '%s' tem %d+ variacoes" % [g, MIN_VARIANTS])
		for ev: String in evs:
			assert_true(ev.begins_with("step_"), "D-118: evento de passo '%s' comeca com step_" % ev)
			assert_true(sounds.has(ev), "D-118: evento '%s' mapeado em sons.tres" % ev)
			var path: String = str(sounds.get(ev, ""))
			assert_false(files.has(path), "D-118: '%s' tem arquivo proprio (nao repete o de '%s')" % [ev, str(files.get(path, ""))])
			files[path] = ev
	var groups: Dictionary = p.get("ground_groups") as Dictionary
	assert_eq(str(groups.get("laje", "")), "stone", "D-118: laje -> stone")
	assert_eq(str(groups.get("grama", "")), "grass", "D-118: grama -> grass")
	assert_eq(str(groups.get("trilha", "")), "grass", "D-118: trilha (terra) -> grass")
	for t: Variant in groups:
		assert_has(GROUPS, str(groups[t]), "D-118: terreno '%s' mapeia para um dos grupos %s" % [t, GROUPS])


func test_passos_vem_de_gravacoes_kenney_de_pegadas_citadas_nos_creditos() -> void:
	var p: Resource = _params()
	var bank: Resource = _bank()
	if p == null or bank == null:
		return
	var sounds: Dictionary = bank.get("sounds") as Dictionary
	var text: String = FileAccess.get_file_as_string(CREDITOS) if FileAccess.file_exists(CREDITOS) else ""
	for g: String in GROUPS:
		for ev: String in _events_of(p, g):
			var file: String = str(sounds.get(ev, "")).get_file()
			var line: String = ""
			for l: String in text.split("\n"):
				if file != "" and l.contains(file):
					line = l
					break
			if line == "":
				fail_test("D-118: CREDITOS.md nao cita %s (evento '%s')" % [file, ev])
				continue
			assert_true(line.contains("Kenney Impact Sounds"), "D-118: %s vem do pacote Kenney Impact Sounds: %s" % [file, line])
			assert_true(line.contains(str(SOURCE_PREFIX[g])), "D-118: %s (grupo %s) vem de %s_*.ogg: %s" % [file, g, str(SOURCE_PREFIX[g]), line])
			assert_true(line.contains("CC0"), "D-118: %s e CC0: %s" % [file, line])


func test_passos_sao_curtos_baixos_e_cabem_no_orcamento_de_vozes() -> void:
	var p: Resource = _params()
	var bank: Resource = _bank()
	if p == null or bank == null:
		return
	var sounds: Dictionary = bank.get("sounds") as Dictionary
	var hero_w: Dictionary = WAV.load_wav(str(sounds.get("hero_shot", "")))
	var hero_level: float = NAN
	if bool(hero_w["ok"]):
		hero_level = WAV.active_level_db(hero_w["samples"] as PackedFloat64Array, int(hero_w["rate"])) + _bank_db(bank, "hero_shot")
	var longest: float = 0.0
	for ev: String in _all_events(p):
		var db: float = _bank_db(bank, ev)
		assert_between(db, STEP_MIN_DB, STEP_MAX_DB, "D-118: '%s' fica baixo no banco (%.1f dB, entre %.0f e %.0f; D-058)" % [ev, db, STEP_MIN_DB, STEP_MAX_DB])
		var st: AudioStream = load(str(sounds.get(ev, ""))) as AudioStream
		if st == null:
			fail_test("D-118: '%s' sem stream" % ev)
			continue
		longest = maxf(longest, st.get_length())
		assert_between(st.get_length(), 0.05, STEP_MAX_S, "D-118: '%s' e um passo curto (%.2f s)" % [ev, st.get_length()])
		var w: Dictionary = WAV.load_wav(str(sounds.get(ev, "")))
		if bool(w["ok"]) and not is_nan(hero_level):
			var lv: float = WAV.active_level_db(w["samples"] as PackedFloat64Array, int(w["rate"])) + db
			assert_lte(lv, hero_level - BELOW_HERO_SHOT_DB, "D-118: '%s' (%.1f dB) fica %.0f dB abaixo do lancamento da heroina (%.1f dB)" % [ev, lv, BELOW_HERO_SHOT_DB, hero_level])
	# vozes simultaneas = passos por segundo x duracao; sobra voz para o resto (pool fixo)
	var steps_per_s: float = (SPEED * 2.0) / _stride(p)  # ate o dobro da velocidade base (W + Heal)
	assert_lte(steps_per_s * longest, MAX_STEP_VOICES, "D-118: passos ocupam no maximo %.0f vozes (%.1f passos/s x %.2f s)" % [MAX_STEP_VOICES, steps_per_s, longest])
	assert_gt(longest, 0.0, "pre-condicao: ha passos mapeados")


# --- 2. unidade Footsteps ---------------------------------------------------

func test_cadencia_segue_a_velocidade() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var f: RefCounted = _footsteps(p)
	if f == null:
		return
	var slow: int = _walk(f, SPEED, "laje", 10.0).size()
	var want: float = 10.0 * SPEED / _stride(p)
	assert_between(float(slow), want - 1.5, want + 1.5, "D-118: a %.1f m/s dao ~%.1f passos em 10 s (deu %d)" % [SPEED, want, slow])
	var f2: RefCounted = _footsteps(p)
	var fast: int = _walk(f2, SPEED * 1.5, "laje", 10.0).size()
	assert_between(float(fast), want * 1.5 - 1.5, want * 1.5 + 1.5, "D-118: a 1,5x da velocidade (W) a cadencia sobe 1,5x (deu %d)" % fast)
	assert_gt(fast, slow, "D-118: mais rapido, mais passos")


func test_parada_ou_velocidade_zero_nao_toca_nada() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var f: RefCounted = _footsteps(p)
	if f == null:
		return
	assert_eq(_walk(f, 0.0, "laje", 3.0).size(), 0, "D-118: velocidade 0 nao toca passo")
	_walk(f, SPEED, "laje", 1.0)
	_walk(f, 0.0, "laje", 1.0)
	assert_eq(_walk(f, 0.0, "laje", 2.0).size(), 0, "D-118: parou, silencio")


func test_conjunto_por_tipo_de_chao() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var f: RefCounted = _footsteps(p)
	if f == null:
		return
	var stone: PackedStringArray = _events_of(p, "stone")
	var grass: PackedStringArray = _events_of(p, "grass")
	var on_laje: Array[String] = _walk(f, SPEED, "laje", 8.0)
	assert_gt(on_laje.size(), 4, "pre-condicao: andou na laje")
	for ev: String in on_laje:
		assert_has(stone, ev, "D-118: na laje toca so passo de pedra (tocou %s)" % ev)
	var on_grama: Array[String] = _walk(f, SPEED, "grama", 8.0)
	assert_gt(on_grama.size(), 4, "pre-condicao: andou na grama")
	for ev: String in on_grama:
		assert_has(grass, ev, "D-118: na grama toca so passo de grama (tocou %s)" % ev)
	var on_trilha: Array[String] = _walk(f, SPEED, "trilha", 8.0)
	assert_gt(on_trilha.size(), 4, "pre-condicao: andou na trilha")
	for ev: String in on_trilha:
		assert_has(grass, ev, "D-118: na trilha (terra) toca passo do conjunto grass (tocou %s)" % ev)
	# qualquer outro terreno (e um id desconhecido) cai num dos dois conjuntos, nunca em silencio
	for t: String in ["rocha", "clareira", "floresta", "agua", "desconhecido"]:
		var got: Array[String] = _walk(f, SPEED, t, 4.0)
		assert_gt(got.size(), 2, "D-118: terreno '%s' toca passos" % t)
		for ev: String in got:
			assert_has(_all_events(p), ev, "D-118: '%s' toca um evento de passo (tocou %s)" % [t, ev])


func test_variacoes_sem_repetir_seguido_e_todas_usadas() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var f: RefCounted = _footsteps(p)
	if f == null:
		return
	for t: String in ["laje", "grama"]:
		var seq: Array[String] = _walk(f, SPEED, t, 60.0)
		assert_gt(seq.size(), 50, "pre-condicao: muitos passos em %s" % t)
		var used: Dictionary = {}
		for i: int in seq.size():
			used[seq[i]] = true
			if i > 0:
				assert_ne(seq[i], seq[i - 1], "D-118: passo %d em %s repete o anterior (%s)" % [i, t, seq[i]])
		assert_gte(used.size(), MIN_VARIANTS, "D-118: em %s usa pelo menos %d variacoes diferentes (usou %d)" % [t, MIN_VARIANTS, used.size()])


func test_nao_repete_ao_parar_e_recomecar() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var f: RefCounted = _footsteps(p)
	if f == null:
		return
	var last: String = ""
	for round: int in 20:
		var seq: Array[String] = _walk(f, SPEED, "laje", 1.5)
		for ev: String in seq:
			assert_ne(ev, last, "D-118: dois passos iguais seguidos (%s)" % ev)
			last = ev
		_walk(f, 0.0, "laje", 0.3)  # parou e recomecou: ainda nao repete o ultimo
	assert_ne(last, "", "pre-condicao: tocou passos")


func test_sem_alocacao_por_quadro_na_unidade() -> void:
	var p: Resource = _params()
	if p == null:
		return
	if not FileAccess.file_exists(FOOTSTEPS):
		fail_test("contrato: falta o script %s" % FOOTSTEPS)
		return
	var src: String = FileAccess.get_file_as_string(FOOTSTEPS)
	var body: String = ""
	var in_fn: bool = false
	for line: String in src.split("\n"):
		if line.begins_with("func ") or line.begins_with("static func "):
			in_fn = not (line.begins_with("func _init") or line.begins_with("func reset"))
		elif not line.begins_with("\t") and line.strip_edges() != "" and not line.begins_with("#"):
			in_fn = false
		if in_fn:
			body += line.get_slice("#", 0) + "\n"
	for bad: String in ALLOC_FORBIDDEN:
		assert_false(body.contains(bad), "D-118: as funcoes por quadro de footsteps.gd nao usam '%s' (D-002)" % bad)
	var f: RefCounted = _footsteps(p)
	if f == null:
		return
	_walk(f, SPEED, "laje", 5.0)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	_walk(f, SPEED, "laje", 10.0)
	_walk(f, SPEED, "grama", 10.0)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_COUNT)), before, "D-118: 20 s de passos nao criam objetos")


# --- 3. integracao no modo (chao vindo de get_terrain_field().type_at) --------------

func _mode() -> Node:
	var cfg: Dictionary = {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [], "enemies_passive": true, "map_seed": SEED_MAP}
	Log.clear_buffer()
	var m: Node = spawn_mode(KITING, cfg)
	if m == null:
		return null
	for meth: String in ["get_player", "get_terrain_field", "is_walkable", "pause", "is_paused"]:
		if not need_method(m, meth):
			return null
	return m


## Trecho reto de `RUN_LEN` m todo andavel e todo do tipo `type` (dominante no campo): [inicio, fim] ou [].
func _find_run(m: Node, type: String) -> Array[Vector3]:
	var field: TerrainField = m.call(&"get_terrain_field") as TerrainField
	var dirs: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(0.707, 0.707), Vector2(-0.707, 0.707)]
	for r: int in range(0, SEARCH_HALF, 3):
		for k: int in 16:
			var a: float = TAU * float(k) / 16.0
			var o: Vector2 = Vector2(cos(a), sin(a)) * float(r)
			for d: Vector2 in dirs:
				var ok: bool = true
				var s: float = 0.0
				while s <= RUN_LEN + 1.5:
					var q: Vector2 = o + d * s
					if not bool(m.call(&"is_walkable", q.x, q.y)) or field.type_at(q.x, q.y) != type:
						ok = false
						break
					s += 0.5
				if ok:
					return [Vector3(o.x, 0, o.y), Vector3(o.x + d.x * RUN_LEN, 0, o.y + d.y * RUN_LEN)]
	return []


func _walk_run(m: Node, type: String, w_active: bool = false) -> Dictionary:
	var run: Array[Vector3] = _find_run(m, type)
	if run.is_empty():
		fail_test("pre-condicao: acha um trecho reto de %.0f m de '%s' em ate %d m da origem (map_seed %d)" % [RUN_LEN, type, SEARCH_HALF, SEED_MAP])
		return {}
	var player: Node3D = m.call(&"get_player") as Node3D
	player.global_position = run[0]
	player.call(&"stop")
	await wait_physics_frames(3)
	Log.clear_buffer()
	if w_active:
		player.call(&"cast_w")
	player.call(&"command_move", run[1])
	var t0: Vector3 = player.global_position
	await wait_until(func() -> bool: return player.global_position.distance_to(run[1]) < 0.3, 8.0)
	var dist: float = t0.distance_to(player.global_position)
	return {"dist": dist, "steps": _step_logs(), "player": player}


func test_andar_na_laje_toca_passos_de_pedra_na_cadencia_da_velocidade() -> void:
	var m: Node = _mode()
	var p: Resource = _params()
	if m == null or p == null:
		return
	var r: Dictionary = await _walk_run(m, "laje")
	if r.is_empty():
		return
	var steps: Array[String] = r["steps"]
	var want: float = float(r["dist"]) / _stride(p)
	assert_gt(float(r["dist"]), RUN_LEN * 0.8, "pre-condicao: andou o trecho")
	assert_between(float(steps.size()), want - 1.5, want + 1.5, "D-118: %.1f m a %.2f m/passo = ~%.1f passos (tocou %d)" % [float(r["dist"]), _stride(p), want, steps.size()])
	for ev: String in steps:
		assert_has(_events_of(p, "stone"), ev, "D-118: na laje (type_at) toca passo de pedra (%s)" % ev)


func test_andar_na_grama_toca_passos_de_grama() -> void:
	var m: Node = _mode()
	var p: Resource = _params()
	if m == null or p == null:
		return
	var r: Dictionary = await _walk_run(m, "grama")
	if r.is_empty():
		return
	var steps: Array[String] = r["steps"]
	assert_gt(steps.size(), 3, "pre-condicao: tocou passos na grama")
	for ev: String in steps:
		assert_has(_events_of(p, "grass"), ev, "D-118: na grama (type_at) toca passo de grama (%s)" % ev)


func test_com_w_a_cadencia_acompanha_a_velocidade_maior() -> void:
	var m: Node = _mode()
	var p: Resource = _params()
	if m == null or p == null:
		return
	var r: Dictionary = await _walk_run(m, "laje", true)
	if r.is_empty():
		return
	var steps: Array[String] = r["steps"]
	var want: float = float(r["dist"]) / _stride(p)
	assert_between(float(steps.size()), want - 1.5, want + 1.5, "D-118: com o W os passos seguem a distancia (~%.1f, tocou %d)" % [want, steps.size()])


func test_parada_nao_toca_passos() -> void:
	var m: Node = _mode()
	if m == null:
		return
	await wait_physics_frames(5)
	Log.clear_buffer()
	await wait_seconds(2.0)
	assert_eq(_step_logs().size(), 0, "D-118: parada nao toca passos")


func test_flash_e_q_parados_nao_tocam_passos() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	await wait_physics_frames(5)
	Log.clear_buffer()
	player.call(&"cast_flash", player.global_position + Vector3(0, 0, 6))
	await wait_seconds(1.0)
	assert_eq(_step_logs().size(), 0, "D-118: o Flash (teletransporte) nao toca passos")
	player.call(&"cast_q", player.global_position + Vector3(4, 0, 0))
	await wait_seconds(1.0)
	assert_eq(_step_logs().size(), 0, "D-118: o avanco do Q nao toca passos (o Q mantem o proprio som)")


func test_atordoada_ou_congelada_nao_toca_passos() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	await wait_physics_frames(5)
	Log.clear_buffer()
	player.call(&"apply_stun", 1.0)
	player.call(&"command_move", player.global_position + Vector3(5, 0, 0))
	await wait_seconds(0.9)
	assert_eq(_step_logs().size(), 0, "D-118: atordoada nao toca passos")
	await wait_seconds(0.6)
	player.call(&"stop")
	player.call(&"set_frozen", true)
	Log.clear_buffer()
	player.call(&"command_move", player.global_position + Vector3(0, 0, 5))
	await wait_seconds(1.0)
	assert_eq(_step_logs().size(), 0, "D-118: congelada nao toca passos")
	player.call(&"set_frozen", false)


func test_pausado_nao_toca_passos() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	await wait_physics_frames(5)
	player.call(&"command_move", player.global_position + Vector3(8, 0, 0))
	await wait_seconds(0.8)
	assert_gt(_step_logs().size(), 0, "pre-condicao: andando toca passos")
	m.call(&"pause")
	assert_true(bool(m.call(&"is_paused")), "pre-condicao: pausou")
	await wait_physics_frames(2)
	Log.clear_buffer()
	await wait_seconds(1.5)
	assert_eq(_step_logs().size(), 0, "D-118: pausado nao toca passos")


func test_andando_nao_aumenta_o_pool_de_vozes() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	var sfx: Node = get_tree().root.get_node_or_null(^"Sfx")
	if sfx == null or not need_method(sfx, "pool_size"):
		return
	var pool: int = int(sfx.call(&"pool_size"))
	player.call(&"command_move", player.global_position + Vector3(10, 0, 0))
	Log.clear_buffer()
	await wait_seconds(2.5)
	assert_gt(_step_logs().size(), 0, "pre-condicao: tocou passos andando")
	assert_eq(int(sfx.call(&"pool_size")), pool, "D-118: o pool de vozes nao cresce com os passos (D-002)")
