extends "res://tests/_support/contract_test.gd"
## D-058: sons reais (Kenney, CC0) no lugar dos gerados (D-046) e cobertura maior:
## disparo do heroi, avanco do Q, inimigo atirando e clique de interface (D-114: o aviso
## do Reflexo saiu com o modo). Contrato: tests/CONTRATO_som.md (secao D-058).
## Como em test_sfx.gd, no headless o que se verifica e o log sfx/<evento> (D-021).

const SONS_DATA: String = "res://data/sons.tres"
const SONS_DIR: String = "res://assets/sons/"
const CREDITOS: String = "res://assets/sons/CREDITOS.md"
## D-118: origem dos sons de fogo (pacote CC0 da LEGIT Audio).
const LEGIT_MARK: String = "LEGIT Audio — Fire Staff Sound Effects (OpenGameArt)"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const MENU: String = "res://src/ui/menu.tscn"
const RESULT: String = "res://src/ui/resultado.tscn"
const HISTORY: String = "res://src/ui/historico.tscn"
const CONTROLS: String = "res://src/ui/controles.tscn"
const MATCH_RESULT: String = "res://src/core/match_result.gd"
const NEW_EVENTS: PackedStringArray = ["hero_shot", "q_dash", "enemy_shot", "ui_click"]
const MIN_LEN: float = 0.05
const MAX_LEN: float = 2.0
const MAX_DIR_BYTES: int = 15 * 1024 * 1024
const MIN_DB: float = -20.0
const MAX_DB: float = 0.0
## MD5 dos 11 .wav gerados por art/sons/gerar_sons.py antes de D-058 (nenhum pode continuar mapeado).
const GENERATED_MD5: PackedStringArray = [
	"2d02ee45ac5932b11abbc7d92b806d3c",  # ability_e.wav
	"646244e193371eddd21d60a4365bca61",  # ability_q.wav
	"98fa729aa51b2069341c6b28134d0757",  # ability_r.wav
	"138e444999a7a6c75267c8137ee3db8f",  # flash.wav
	"ba923ec0e2299749491e7c2e801583ff",  # heal.wav
	"f1fd06aa8745b90d9385175125d8c682",  # last_hit.wav
	"cf3757161cdd76d0ecef66751d3c6333",  # match_end.wav
	"99fd9fc9d02d39eb2a7f9e5829d194c2",  # phase_cleared.wav
	"2239eb4b5ca34496bbd1d3e8b3e4b8a6",  # phase_start.wav
	"c9a77c4252f1640ab041cab7f96c5577",  # player_attack.wav
	"bdff0152d5d8b014007765706ebc747f",  # player_hit.wav
]


# --- apoio ------------------------------------------------------------------

func _sfx() -> Node:
	var n: Node = get_tree().root.get_node_or_null(^"Sfx")
	if n == null:
		fail_test("contrato: autoload Sfx nao esta em /root/Sfx")
		return null
	for meth: String in ["play", "events", "stream_path"]:
		if not need_method(n, meth):
			return null
	return n


func _count(ev: String) -> int:
	return Log.find("sfx", ev).size()


## D-126: o disparo da heroina toca hero_shot_<arma> (a padrao, hero_shot_jato_agua), nunca o hero_shot puro.
func _count_shots() -> int:
	var n: int = 0
	for r: Dictionary in Log.find("sfx"):
		if str(r["ev"]).begins_with("hero_shot"):
			n += 1
	return n


func _mapped() -> Dictionary:
	var s: Node = _sfx()
	if s == null:
		return {}
	var out: Dictionary = {}
	for ev: String in s.call(&"events") as PackedStringArray:
		out[ev] = str(s.call(&"stream_path", ev))
	if out.is_empty():
		fail_test("mapa de sons vazio")
	return out


func _bank() -> Resource:
	if not ResourceLoader.exists(SONS_DATA):
		fail_test("contrato: falta %s" % SONS_DATA)
		return null
	return load(SONS_DATA) as Resource


func _kiting(enemies: Array, extra: Dictionary = {}) -> Node:
	var cfg: Dictionary = {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": enemies, "enemies_passive": true}
	cfg.merge(extra, true)
	Log.clear_buffer()
	var m: Node = spawn_mode(KITING, cfg)
	if m == null:
		return null
	if not need_method(m, "get_player") or not need_method(m, "get_enemies"):
		return null
	return m


## Cena navegavel (modo ou tela) com auto_navigate = false antes de entrar na arvore.
func _spawn_nav(path: String, cfg: Variant = null, setup: Variant = null) -> Node:
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	if cfg is Dictionary:
		if not need_method(root, "scenario_setup"):
			root.free()
			return null
		root.call(&"scenario_setup", cfg)
	if setup is Dictionary:
		if not need_method(root, "setup"):
			root.free()
			return null
		root.call(&"setup", setup)
	add_child_autofree(root)
	return root


func _buttons(root: Node) -> Array[Button]:
	var out: Array[Button] = []
	for c: Node in root.find_children("*", "Button", true, false):
		out.append(c as Button)
	return out


## Aperta o botao (sinal pressed) e confere que tocou exatamente um ui_click.
func _assert_click(b: Button, where: String) -> void:
	if b == null:
		fail_test("%s: nao achei o botao para apertar" % where)
		return
	Log.clear_buffer()
	b.pressed.emit()
	await wait_physics_frames(1)
	assert_eq(_count("ui_click"), 1, "D-058: apertar '%s' em %s toca ui_click uma vez" % [b.text, where])


# --- dados: eventos, arquivos reais, creditos, duracao, tamanho, volume ---------

func test_eventos_novos_estao_no_mapa() -> void:
	var map: Dictionary = _mapped()
	for ev: String in NEW_EVENTS:
		assert_true(map.has(ev), "D-058: falta o evento de som '%s' no mapa do Sfx" % ev)


func test_todo_arquivo_mapeado_fica_em_assets_sons() -> void:
	var map: Dictionary = _mapped()
	for ev: String in map:
		var path: String = str(map[ev])
		assert_true(path.begins_with(SONS_DIR), "som de '%s' deveria estar em %s (achei '%s')" % [ev, SONS_DIR, path])


func test_nenhum_som_gerado_continua_mapeado() -> void:
	var map: Dictionary = _mapped()
	for ev: String in map:
		var path: String = str(map[ev])
		if not FileAccess.file_exists(path):
			fail_test("som de '%s' aponta para arquivo inexistente: %s" % [ev, path])
			continue
		var md5: String = FileAccess.get_md5(path)
		assert_false(GENERATED_MD5.has(md5),
			"D-058: '%s' ainda usa um som gerado por gerar_sons.py (%s); troque por gravacao real (Kenney CC0)" % [ev, path])


func test_creditos_citam_kenney_e_cc0_para_cada_arquivo() -> void:
	var map: Dictionary = _mapped()
	if map.is_empty():
		return
	if not FileAccess.file_exists(CREDITOS):
		fail_test("contrato: falta %s" % CREDITOS)
		return
	var lines: PackedStringArray = FileAccess.get_file_as_string(CREDITOS).split("\n")
	for ev: String in map:
		var file: String = str(map[ev]).get_file()
		var line: String = ""
		for l: String in lines:
			if l.contains(file):
				line = l
				break
		if line == "":
			fail_test("CREDITOS.md nao cita o arquivo %s (evento '%s')" % [file, ev])
			continue
		if line.contains(LEGIT_MARK):
			# D-118: sons de fogo vem do pacote CC0 da LEGIT Audio (detalhes em test_fogo_d118.gd).
			assert_true(line.contains("CC0"), "D-118: a linha de %s nos creditos deveria dizer CC0: %s" % [file, line])
			assert_false(line.to_lower().contains("gerado"), "D-058: %s nao pode ser som gerado: %s" % [file, line])
			continue
		assert_true(line.contains("Kenney"), "D-058: a linha de %s nos creditos deveria citar o pacote Kenney: %s" % [file, line])
		assert_true(line.contains("CC0"), "D-058: a linha de %s nos creditos deveria dizer CC0: %s" % [file, line])
		assert_false(line.to_lower().contains("gerado"), "D-058: %s nao pode ser som gerado: %s" % [file, line])


func test_cada_som_dura_entre_50ms_e_2s() -> void:
	var map: Dictionary = _mapped()
	for ev: String in map:
		var path: String = str(map[ev])
		if not ResourceLoader.exists(path):
			fail_test("som de '%s' aponta para arquivo inexistente: %s" % [ev, path])
			continue
		var s: AudioStream = load(path) as AudioStream
		if s == null:
			fail_test("%s nao carregou como AudioStream" % path)
			continue
		var len_s: float = s.get_length()
		assert_true(len_s >= MIN_LEN and len_s <= MAX_LEN,
			"D-058: '%s' (%s) dura %.3f s; esperado entre %.2f e %.1f s" % [ev, path, len_s, MIN_LEN, MAX_LEN])


func test_pasta_de_sons_tem_menos_de_15_mb() -> void:
	var dir: DirAccess = DirAccess.open(SONS_DIR)
	if dir == null:
		fail_test("contrato: nao abriu %s" % SONS_DIR)
		return
	var total: int = 0
	var stack: Array[String] = [SONS_DIR]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub: String in DirAccess.get_directories_at(d):
			stack.append(d.path_join(sub))
		for f: String in DirAccess.get_files_at(d):
			if f.ends_with(".import"):
				continue
			var fa: FileAccess = FileAccess.open(d.path_join(f), FileAccess.READ)
			if fa != null:
				total += fa.get_length()
	assert_lt(total, MAX_DIR_BYTES, "D-058: game/assets/sons soma %d bytes (limite 15 MB)" % total)


func test_volume_por_evento_fica_entre_menos_20_e_0_db() -> void:
	var bank: Resource = _bank()
	if bank == null or not need_prop(bank, "volume_db"):
		return
	var base: float = float(bank.get("volume_db"))
	assert_true(base >= MIN_DB and base <= MAX_DB, "volume_db do banco (%.1f dB) fora de -20..0" % base)
	if not ("volumes" in bank):
		return  # opcional: sem ajuste por evento, vale so volume_db
	var vols: Dictionary = bank.get("volumes") as Dictionary
	var map: Dictionary = _mapped()
	for ev: Variant in vols:
		assert_true(map.has(str(ev)), "volumes cita evento desconhecido '%s'" % ev)
		var db: float = base + float(vols[ev])
		assert_true(db >= MIN_DB and db <= MAX_DB,
			"volume efetivo de '%s' = %.1f dB, fora de -20..0" % [ev, db])


# --- integracao: cada ocorrencia toca uma vez ----------------------------------

func test_disparo_do_heroi_toca_hero_shot_um_por_projetil() -> void:
	var m: Node = _kiting([[3, 0, 0]])
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	if not need_method(p, "get_fx"):
		return
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	Log.clear_buffer()
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return _count_shots() >= 1, 3.0)
	assert_gte(_count_shots(), 1, "D-058: lancar o ataque basico toca o hero_shot da arma (D-126)")
	await wait_until(func() -> bool: return Log.find("combat", "player_attack_landed").size() >= 1, 3.0)
	assert_gte(Log.find("combat", "player_attack_landed").size(), 1, "pre-condicao: o ataque acertou")
	p.call(&"stop")
	var fx: Object = p.call(&"get_fx") as Object
	await wait_until(func() -> bool: return int(fx.call(&"active_shots")) == 0, 3.0)
	await wait_physics_frames(1)
	var landed: int = Log.find("combat", "player_attack_landed").size()
	assert_eq(_count_shots(), landed, "D-058: um hero_shot por projetil lancado (todos chegaram)")
	assert_eq(_count("player_attack"), landed, "player_attack continua tocando na chegada")


func test_e_nao_toca_hero_shot() -> void:
	var m: Node = _kiting([[3, 0, 0]])
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	Log.clear_buffer()
	p.call(&"cast_e", e)
	await wait_physics_frames(2)
	assert_eq(_count("ability_e"), 1, "pre-condicao: E lancado")
	assert_eq(_count_shots(), 0, "D-058: o projetil do E nao toca o hero_shot da arma (D-126)")


func test_q_toca_q_dash_e_ability_q() -> void:
	var m: Node = _kiting([[-8, 0, -8]])
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	Log.clear_buffer()
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 5))
	await wait_physics_frames(1)
	assert_eq(_count("q_dash"), 1, "D-058: o avanco do Q toca q_dash")
	assert_eq(_count("ability_q"), 1, "ability_q continua logado no cast do Q")
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 5))
	await wait_physics_frames(1)
	assert_eq(_count("q_dash"), 1, "Q em recarga nao toca q_dash")


func test_atirador_do_kiting_toca_enemy_shot() -> void:
	var m: Node = _kiting([{"pos": [4, 0, 0], "type": "ranged"}], {"enemies_passive": false, "elo": "bronze"})
	if m == null:
		return
	await wait_until(func() -> bool: return Log.find("combat", "projectile_fired").size() >= 1, 8.0)
	await wait_physics_frames(1)
	var fired: int = Log.find("combat", "projectile_fired").size()
	assert_gte(fired, 1, "pre-condicao: o atirador disparou")
	assert_eq(_count("enemy_shot"), fired, "D-058: um enemy_shot por disparo do atirador")


func test_clique_no_menu_toca_ui_click() -> void:
	var menu: Node = _spawn_nav(MENU)
	if menu == null:
		return
	await wait_physics_frames(1)
	var pick: Button = null
	for b: Button in _buttons(menu):
		if b.toggle_mode:
			pick = b
			break
	await _assert_click(pick, "menu (selecao de modo)")


func test_clique_no_historico_toca_ui_click() -> void:
	var h: Node = _spawn_nav(HISTORY)
	if h == null:
		return
	await wait_physics_frames(1)
	var pick: Button = null
	for b: Button in _buttons(h):
		if b.toggle_mode:
			pick = b
			break
	await _assert_click(pick, "historico (selecao de modo)")


func test_clique_nos_controles_toca_ui_click() -> void:
	var c: Node = _spawn_nav(CONTROLS)
	if c == null:
		return
	await wait_physics_frames(1)
	var pick: Button = null
	for b: Button in _buttons(c):
		if b.text.to_lower().begins_with("restaurar"):
			pick = b
			break
	await _assert_click(pick, "controles (Restaurar padrao)")


func test_clique_no_resultado_toca_ui_click() -> void:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return
	var r: Dictionary = mr.call(&"kiting", "ouro", "time_up", 2, 1, 300.0) as Dictionary
	var s: Node = _spawn_nav(RESULT, null, r)
	if s == null:
		return
	var got: Array[Node] = []
	s.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	await wait_physics_frames(1)
	var pick: Button = null
	for b: Button in _buttons(s):
		if b.text == "Menu":
			pick = b
			break
	await _assert_click(pick, "resultado (Menu)")
	for n: Node in got:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
