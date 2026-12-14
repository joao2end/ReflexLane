extends "res://tests/_support/contract_test.gd"
## D-102: ESC pausa a partida (Kiting misto/survivor e Reflexo com estrada), em vez de
## voltar ao menu. Contrato: tests/CONTRATO_pausa_esc.md. Pausa no nivel do modo
## (nunca get_tree().paused, como a escolha de aprimoramento, D-060).
## Isolamento do save: contract_test.gd (user:// proprio, restaurado no after_each).

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const MENU: String = "res://src/ui/menu.tscn"
const OPCOES: String = "res://src/ui/opcoes.tscn"
const MODE_METHODS: PackedStringArray = [
	"is_paused", "pause", "resume", "get_pause_menu", "back_to_menu", "get_result",
]
const MENU_METHODS: PackedStringArray = [
	"press_continue", "press_options", "press_quit", "confirm_quit", "cancel_quit", "is_confirming_quit",
]
const BUTTONS: PackedStringArray = ["Continuar", "Opções", "Sair para o menu"]
## Perda minima (dB) da musica na pausa; o volume volta ao de antes ao continuar.
const DUCK_MIN_DB: float = 3.0
const EPS: float = 0.0001
const FRAMES_PAUSED: int = 60
const KINDS: PackedStringArray = ["misto", "survivor", "reflexo"]


# --- apoio ----------------------------------------------------------------------

func _cfg(kind: String) -> Dictionary:
	match kind:
		"misto":
			return {"elo": "bronze", "submode": "misto"}
		"survivor":
			return {"elo": "bronze", "submode": "survivor"}
	return {"elo": "ouro", "spawn": "auto", "spawn_interval": 0.6, "max_hits": 999,
			"augments": "off", "terrain": "auto", "seed": 7}


func _path(kind: String) -> String:
	return REFLEXO if kind == "reflexo" else KITING


## Modo configurado, sem trocar de cena (auto_navigate = false).
func _spawn(kind: String, api: bool = true) -> Node:
	var packed: PackedScene = need_scene(_path(kind))
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	root.set("auto_navigate", false)
	root.call(&"scenario_setup", _cfg(kind))
	add_child_autofree(root)
	if not api:
		return root
	for m: String in MODE_METHODS:
		if not need_method(root, m):
			return null
	return root


func _capture(n: Node) -> Array[Node]:
	var got: Array[Node] = []
	n.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	return got


func _free_captured(nodes: Array[Node]) -> void:
	for n: Node in nodes:
		if n != null and is_instance_valid(n) and not n.is_inside_tree():
			n.free()


func _esc() -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_ESCAPE
		ev.keycode = KEY_ESCAPE
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)


## Modo ja rodando: espera a partida andar (relogio e, no Reflexo, estrada).
func _running(kind: String, api: bool = true) -> Node:
	var m: Node = _spawn(kind, api)
	if m == null:
		return null
	m.set_meta(&"road0", _road(m))
	await wait_physics_frames(45)
	return m


func _clock(m: Node) -> float:
	if m.has_method(&"get_clock"):
		return float((m.call(&"get_clock") as Object).get("elapsed"))
	var run: Object = m.call(&"get_run") as Object
	return float((run.get("clock") as Object).get("elapsed"))


## Fotografia do que precisa ficar parado: relogio, posicao da heroina, inimigos / perigos
## (posicao e quantidade) e deslocamento da estrada.
func _snap(m: Node) -> Dictionary:
	var pos: Array[Vector3] = []
	var things: Array = []
	if m.has_method(&"get_active_skills"):
		things = m.call(&"get_active_skills")
	elif m.has_method(&"get_enemies"):
		things = m.call(&"get_enemies")
	for t: Variant in things:
		pos.append((t as Node3D).global_position)
	var road: float = _road(m)
	return {
		"clock": _clock(m), "road": road, "things": pos,
		"player": (m.call(&"get_player") as Node3D).global_position,
	}


## O que anda sozinho na estrada do Reflexo: o deslocamento da estrada (D-085) e, com a pista
## montada da D-113 (a estrada fica parada), a mare que vem por tras.
func _road(m: Node) -> float:
	var road: float = 0.0
	if m.has_method(&"get_road_offset"):
		road += float(m.call(&"get_road_offset"))
	if m.has_method(&"get_tide_progress"):
		road += float(m.call(&"get_tide_progress"))
	return road


func _same(a: Dictionary, b: Dictionary, what: String) -> void:
	assert_almost_eq(float(a["clock"]), float(b["clock"]), EPS, "%s: relogio da partida andou" % what)
	assert_almost_eq(float(a["road"]), float(b["road"]), EPS, "%s: a estrada andou" % what)
	var pa: Array = a["things"]
	var pb: Array = b["things"]
	assert_eq(pa.size(), pb.size(), "%s: surgiram/sumiram inimigos ou perigos" % what)
	for i: int in mini(pa.size(), pb.size()):
		assert_lt((pa[i] as Vector3).distance_to(pb[i] as Vector3), EPS, "%s: inimigo/perigo %d se moveu" % [what, i])
	assert_lt((a["player"] as Vector3).distance_to(b["player"] as Vector3), EPS, "%s: a heroina se moveu" % what)


func _menu_of(m: Node) -> Node:
	var menu: Node = m.call(&"get_pause_menu") as Node
	if menu == null:
		fail_test("contrato: get_pause_menu() devolveu null com a partida pausada")
		return null
	for meth: String in MENU_METHODS:
		if not need_method(menu, meth):
			return null
	return menu


func _collect_buttons(n: Node, out: Array[Button]) -> void:
	if n is Button:
		out.append(n as Button)
	for c: Node in n.get_children():
		_collect_buttons(c, out)


func _button_texts(root: Node) -> Array[String]:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	var out: Array[String] = []
	for b: Button in all:
		if b.is_visible_in_tree():
			out.append(b.text.strip_edges().to_lower())
	return out


func _music_db() -> float:
	var p: AudioStreamPlayer = MusicDirector.get_player()
	return p.volume_db if p != null else NAN


func _history_size() -> int:
	return (ProgressStore.new().history() as Array).size()


# --- estado inicial ------------------------------------------------------------

func test_partida_comeca_sem_pausa() -> void:
	for kind: String in KINDS:
		var m: Node = await _running(kind)
		if m == null:
			return
		assert_false(bool(m.call(&"is_paused")), "%s: a partida nao comeca pausada" % kind)
		var menu: Node = m.call(&"get_pause_menu") as Node
		if menu != null:
			assert_false(menu.is_visible_in_tree(), "%s: menu de pausa invisivel fora da pausa" % kind)


# --- ESC pausa (nao encerra) -----------------------------------------------------

func test_esc_pausa_e_nao_volta_ao_menu() -> void:
	for kind: String in KINDS:
		var m: Node = await _running(kind)
		if m == null:
			return
		var got: Array[Node] = _capture(m)
		await _esc()
		assert_true(bool(m.call(&"is_paused")), "%s: ESC deveria pausar" % kind)
		assert_eq(got.size(), 0, "%s: ESC nao deve pedir o menu (D-102)" % kind)
		assert_false(get_tree().paused, "%s: a pausa e do modo, nao de get_tree().paused" % kind)
		assert_eq((m.call(&"get_result") as Dictionary).size(), 0, "%s: pausar nao encerra a partida" % kind)
		_free_captured(got)


func test_menu_de_pausa_tem_os_tres_botoes() -> void:
	for kind: String in KINDS:
		var m: Node = await _running(kind)
		if m == null:
			return
		await _esc()
		var menu: Node = _menu_of(m)
		if menu == null:
			return
		assert_true(m.is_ancestor_of(menu), "%s: menu de pausa e descendente do modo" % kind)
		assert_true(menu.is_visible_in_tree(), "%s: menu de pausa visivel" % kind)
		var texts: Array[String] = _button_texts(menu)
		for b: String in BUTTONS:
			assert_true(texts.has(b.to_lower()), "%s: falta o botao \"%s\" (visiveis: %s)" % [kind, b, texts])


# --- congelamento -------------------------------------------------------------------

func test_nada_avanca_durante_a_pausa() -> void:
	for kind: String in KINDS:
		var m: Node = await _running(kind)
		if m == null:
			return
		var before: Dictionary = _snap(m)
		if kind == "reflexo":
			assert_gt(float(before["road"]), float(m.get_meta(&"road0", 0.0)), "pre-condicao: a estrada (D-113: a mare) ja andou antes da pausa")
		assert_gt(float(before["clock"]), 0.2, "pre-condicao: a partida ja andou antes da pausa")
		await _esc()
		var at_pause: Dictionary = _snap(m)
		await wait_physics_frames(FRAMES_PAUSED)
		_same(at_pause, _snap(m), "%s pausado por %d quadros" % [kind, FRAMES_PAUSED])
		assert_true(bool(m.call(&"is_paused")), "%s: continua pausado" % kind)


# --- retomar -------------------------------------------------------------------------

func _resume_continues(kind: String, via_esc: bool) -> void:
	var m: Node = await _running(kind)
	if m == null:
		return
	await _esc()
	var frozen: Dictionary = _snap(m)
	await wait_physics_frames(FRAMES_PAUSED)
	if via_esc:
		await _esc()
	else:
		var menu: Node = _menu_of(m)
		if menu == null:
			return
		menu.call(&"press_continue")
		await wait_physics_frames(2)
	assert_false(bool(m.call(&"is_paused")), "%s: deveria ter retomado" % kind)
	var menu_after: Node = m.call(&"get_pause_menu") as Node
	if menu_after != null:
		assert_false(menu_after.is_visible_in_tree(), "%s: menu de pausa some ao retomar" % kind)
	var resumed_at: float = _clock(m)
	# Continua de onde parou: nao zerou, nao pulou o tempo parado.
	assert_almost_eq(resumed_at, float(frozen["clock"]), 0.1, "%s: relogio retomou do ponto da pausa" % kind)
	await wait_physics_frames(30)
	var grown: float = _clock(m) - resumed_at
	assert_between(grown, 0.3, 0.7, "%s: depois de retomar o relogio anda (~0,5 s em 30 quadros), andou %.3f" % [kind, grown])
	if kind == "reflexo":
		assert_gt(_road(m), float(frozen["road"]), "reflexo: a estrada (D-113: a mare) voltou a andar")


func test_esc_de_novo_retoma_do_mesmo_ponto() -> void:
	for kind: String in KINDS:
		await _resume_continues(kind, true)


func test_botao_continuar_retoma_do_mesmo_ponto() -> void:
	for kind: String in KINDS:
		await _resume_continues(kind, false)


func test_pause_e_resume_por_metodo_sao_idempotentes() -> void:
	var m: Node = await _running("misto")
	if m == null:
		return
	m.call(&"resume")
	assert_false(bool(m.call(&"is_paused")), "resume() sem pausa nao faz nada")
	m.call(&"pause")
	m.call(&"pause")
	assert_true(bool(m.call(&"is_paused")))
	await wait_physics_frames(2)
	m.call(&"resume")
	assert_false(bool(m.call(&"is_paused")), "um resume() basta mesmo depois de dois pause()")


# --- Sair para o menu ---------------------------------------------------------------

func test_sair_pede_confirmacao_e_pode_cancelar() -> void:
	for kind: String in KINDS:
		var m: Node = await _running(kind)
		if m == null:
			return
		var got: Array[Node] = _capture(m)
		await _esc()
		var menu: Node = _menu_of(m)
		if menu == null:
			return
		assert_false(bool(menu.call(&"is_confirming_quit")), "%s: sem confirmacao antes de pedir" % kind)
		menu.call(&"press_quit")
		assert_true(bool(menu.call(&"is_confirming_quit")), "%s: Sair para o menu pede confirmacao" % kind)
		assert_eq(got.size(), 0, "%s: ainda nao saiu" % kind)
		assert_true(bool(m.call(&"is_paused")), "%s: continua pausado na confirmacao" % kind)
		menu.call(&"cancel_quit")
		assert_false(bool(menu.call(&"is_confirming_quit")), "%s: cancelar volta ao menu de pausa" % kind)
		assert_true(bool(m.call(&"is_paused")), "%s: cancelar nao retoma" % kind)
		assert_eq(got.size(), 0, "%s: cancelar nao sai" % kind)
		_free_captured(got)


func test_esc_na_confirmacao_cancela_sem_sair() -> void:
	var m: Node = await _running("misto")
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	await _esc()
	var menu: Node = _menu_of(m)
	if menu == null:
		return
	menu.call(&"press_quit")
	await _esc()
	assert_false(bool(menu.call(&"is_confirming_quit")), "ESC na confirmacao volta ao menu de pausa")
	assert_true(bool(m.call(&"is_paused")), "ESC na confirmacao nao retoma a partida")
	assert_eq(got.size(), 0, "ESC na confirmacao nao sai")
	_free_captured(got)


func test_confirmar_sair_vai_ao_menu_sem_gravar_resultado() -> void:
	for kind: String in KINDS:
		var m: Node = await _running(kind)
		if m == null:
			return
		var history_before: int = _history_size()
		var highest_before: String = ProgressStore.new().highest_elo()
		var got: Array[Node] = _capture(m)
		await _esc()
		var menu: Node = _menu_of(m)
		if menu == null:
			return
		menu.call(&"press_quit")
		menu.call(&"confirm_quit")
		await wait_physics_frames(2)
		assert_eq(got.size(), 1, "%s: confirmar pede o menu uma vez" % kind)
		if got.size() >= 1:
			assert_eq(got[0].scene_file_path, MENU, "%s: a proxima tela e o menu" % kind)
		assert_eq(_history_size(), history_before, "%s: sair pela pausa nao grava resultado no historico" % kind)
		assert_eq(ProgressStore.new().highest_elo(), highest_before, "%s: sair pela pausa nao muda o elo" % kind)
		assert_eq((m.call(&"get_result") as Dictionary).size(), 0, "%s: sem resultado montado" % kind)
		assert_null(m.call(&"get_result_screen"), "%s: sem tela de resultado" % kind)
		_free_captured(got)


# --- Opcoes ------------------------------------------------------------------------

func test_opcoes_abre_sem_sair_da_partida() -> void:
	var m: Node = await _running("misto")
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	await _esc()
	var menu: Node = _menu_of(m)
	if menu == null:
		return
	menu.call(&"press_options")
	await wait_physics_frames(2)
	var found: bool = false
	var stack: Array[Node] = [m]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.scene_file_path == OPCOES:
			found = true
			break
		stack.append_array(n.get_children())
	assert_true(found, "Opcoes aberta dentro do modo (cena %s)" % OPCOES)
	assert_true(bool(m.call(&"is_paused")), "a partida segue pausada com as Opcoes abertas")
	assert_eq(got.size(), 0, "abrir Opcoes pela pausa nao troca de cena")
	_free_captured(got)


func test_esc_dentro_das_opcoes_volta_ao_menu_de_pausa() -> void:
	var m: Node = await _running("misto")
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	await _esc()
	var menu: Node = _menu_of(m)
	if menu == null:
		return
	menu.call(&"press_options")
	await wait_physics_frames(2)
	await _esc()
	assert_true(bool(m.call(&"is_paused")), "ESC nas Opcoes nao retoma a partida")
	assert_eq(got.size(), 0, "ESC nas Opcoes nao sai da partida")
	assert_true(menu.is_visible_in_tree(), "ESC nas Opcoes fecha as Opcoes e volta ao menu de pausa")
	var open_options: bool = false
	var stack: Array[Node] = [m]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.scene_file_path == OPCOES and n.is_visible_in_tree():
			open_options = true
		stack.append_array(n.get_children())
	assert_false(open_options, "as Opcoes foram fechadas")
	_free_captured(got)


# --- ESC durante a escolha de aprimoramento (Reflexo) -------------------------------

func test_esc_na_escolha_de_aprimoramento_nao_faz_nada() -> void:
	var packed: PackedScene = need_scene(REFLEXO)
	if packed == null:
		return
	var m: Node = packed.instantiate()
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", {"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0],
			"augments": "manual", "seed": 1})
	add_child_autofree(m)
	for meth: String in MODE_METHODS:
		if not need_method(m, meth):
			return
	await wait_physics_frames(3)
	if not need_method(m, "open_augment_offer") or not need_method(m, "is_choosing_augment"):
		return
	m.call(&"open_augment_offer")
	assert_true(bool(m.call(&"is_choosing_augment")), "pre-condicao: a escolha esta aberta")
	var got: Array[Node] = _capture(m)
	await _esc()
	assert_false(bool(m.call(&"is_paused")), "ESC na escolha de aprimoramento nao pausa")
	assert_true(bool(m.call(&"is_choosing_augment")), "a tela de cartas continua aberta")
	assert_eq(got.size(), 0, "ESC na escolha de aprimoramento nao sai da partida")
	var menu: Node = m.call(&"get_pause_menu") as Node
	if menu != null:
		assert_false(menu.is_visible_in_tree(), "nenhum menu de pausa sobre as cartas")
	_free_captured(got)


# --- musica -------------------------------------------------------------------------

func test_musica_abaixa_na_pausa_e_volta_ao_continuar() -> void:
	for kind: String in KINDS:
		var m: Node = await _running(kind)
		if m == null:
			return
		var normal: float = _music_db()
		if is_nan(normal):
			pending("MusicDirector.get_player() indisponivel")
			return
		await _esc()
		await wait_physics_frames(20)
		assert_lt(_music_db(), normal - DUCK_MIN_DB, "%s: musica deveria baixar >= %.0f dB na pausa" % [kind, DUCK_MIN_DB])
		await _esc()
		await wait_physics_frames(20)
		assert_almost_eq(_music_db(), normal, 0.5, "%s: musica volta ao volume ao continuar" % kind)


func test_musica_volta_ao_sair_pela_pausa() -> void:
	var m: Node = await _running("misto")
	if m == null:
		return
	var normal: float = _music_db()
	if is_nan(normal):
		pending("MusicDirector.get_player() indisponivel")
		return
	var got: Array[Node] = _capture(m)
	await _esc()
	var menu: Node = _menu_of(m)
	if menu == null:
		return
	menu.call(&"press_quit")
	menu.call(&"confirm_quit")
	await wait_physics_frames(20)
	assert_almost_eq(_music_db(), normal, 0.5, "o volume da musica nao pode ficar baixo depois de sair da partida")
	_free_captured(got)


# --- guarda: fim de partida inalterado -------------------------------------------------

func test_esc_depois_do_fim_nao_abre_a_pausa() -> void:
	var m: Node = await _running("misto")
	if m == null:
		return
	(m.call(&"get_run") as Object).call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(4)
	assert_gt((m.call(&"get_result") as Dictionary).size(), 0, "pre-condicao: a partida acabou")
	var got: Array[Node] = _capture(m)
	await _esc()
	assert_false(bool(m.call(&"is_paused")), "com a tela de resultado aberta, ESC nao pausa a partida")
	_free_captured(got)


func test_pause_nao_age_depois_do_fim() -> void:
	var m: Node = await _running("misto")
	if m == null:
		return
	(m.call(&"get_run") as Object).call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(4)
	m.call(&"pause")
	assert_false(bool(m.call(&"is_paused")), "pause() depois do fim e ignorado")


func test_fim_de_partida_segue_gravando_resultado() -> void:
	var m: Node = await _running("misto", false)
	if m == null:
		return
	var before: int = _history_size()
	var got: Array[Node] = _capture(m)
	await _esc()
	await _esc()
	(m.call(&"get_run") as Object).call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(4)
	assert_eq(_history_size(), before + 1, "uma pausa seguida de retomada nao atrapalha o registro do fim da partida")
	assert_not_null(m.call(&"get_result_screen"), "a tela de resultado abre ao fim")
	_free_captured(got)


func test_back_to_menu_direto_continua_valendo() -> void:
	for kind: String in KINDS:
		var m: Node = await _running(kind, false)
		if m == null:
			return
		var got: Array[Node] = _capture(m)
		m.call(&"back_to_menu")
		assert_eq(got.size(), 1, "%s: back_to_menu() segue pedindo o menu (usado pela confirmacao)" % kind)
		_free_captured(got)

