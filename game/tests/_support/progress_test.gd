extends "res://tests/_support/contract_test.gd"
## Utilitarios dos testes de progressao/historico (tests/CONTRATO_progressao_historico.md).
## Nunca toca no save real: cada teste usa user://test_progresso_<aleatorio>.json,
## apagado no after_each, e o caminho padrao do ProgressStore e restaurado.

## D-134: a fase so termina quando o chefe cai (apoio que mata os comuns e o chefe).
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const STORE: String = "res://src/core/progress_store.gd"
const MATCH_RESULT: String = "res://src/core/match_result.gd"
const MENU: String = "res://src/ui/menu.tscn"
const RESULT: String = "res://src/ui/resultado.tscn"
const HISTORY: String = "res://src/ui/historico.tscn"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
## D-136: niveis de dificuldade (ids) e nomes na tela; nomes de elo nao aparecem mais na UI.
const LEVELS: PackedStringArray = ["facil", "medio", "dificil", "expert"]
const LEVEL_NAMES: Dictionary = {"facil": "Fácil", "medio": "Médio", "dificil": "Difícil", "expert": "Expert"}
## Nomes de elo antigos (D-009): nenhum pode aparecer em menu, resultado, HUD ou historico.
const OLD_ELO_WORDS: PackedStringArray = [
	"ferro", "bronze", "prata", "ouro", "platina", "esmeralda", "diamante", "mestre", "desafiante",
]
const STORE_METHODS: Array[String] = [
	"get_path", "reload", "save", "append", "history", "recent",
	"kiting_level", "set_kiting_level", "level_of",
]

var _tmp_paths: Array[String] = []
var _overrode_default: bool = false


## Nao usa o isolamento global de contract_test.gd: estes testes controlam o caminho do save.
## Comeca cada teste com o caminho padrao real (cada teste troca por um arquivo temporario antes de gravar).
func before_each() -> void:
	if ResourceLoader.exists(STORE):
		var s: GDScript = load(STORE) as GDScript
		if s != null:
			s.call(&"set_default_path", "")


func after_each() -> void:
	if _overrode_default and ResourceLoader.exists(STORE):
		var s: GDScript = load(STORE) as GDScript
		if s != null and _has_static(s, "set_default_path"):
			s.call(&"set_default_path", _iso_progress_file)
	_overrode_default = false
	for p: String in _tmp_paths:
		var abs_path: String = ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(abs_path)
	_tmp_paths.clear()


# --- arquivo temporario / store ----------------------------------------------

func tmp_path() -> String:
	var p: String = unique_user_path("test_progresso", "json")
	_tmp_paths.append(p)
	return p


func write_raw(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(f, "nao consegui escrever o arquivo de teste %s" % path)
	if f != null:
		f.store_string(text)
		f.close()


func read_raw(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _has_static(s: GDScript, method: String) -> bool:
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name", "")) == method:
			return true
	return false


func store_script() -> GDScript:
	return need_script(STORE)


func need_static(s: GDScript, method: String) -> bool:
	if s == null:
		return false
	if not _has_static(s, method):
		fail_test("contrato: %s nao tem a funcao %s()" % [s.resource_path, method])
		return false
	return true


## Instancia ProgressStore lendo `path` e confere os metodos do contrato.
func new_store(path: String) -> Object:
	var s: GDScript = store_script()
	if s == null:
		return null
	var o: Object = s.new(path)
	for m: String in STORE_METHODS:
		if not need_method(o, m):
			return null
	return o


## Faz o caminho padrao do ProgressStore apontar para um arquivo temporario
## (assim menu, modos e telas usam o arquivo de teste). Devolve o caminho; "" se faltar o contrato.
func use_tmp_default() -> String:
	var s: GDScript = store_script()
	if s == null or not need_static(s, "set_default_path") or not need_static(s, "get_default_path"):
		return ""
	var p: String = tmp_path()
	s.call(&"set_default_path", p)
	_overrode_default = true
	assert_eq(str(s.call(&"get_default_path")), p, "set_default_path troca o caminho padrao")
	return p


# --- resultados (MatchResult, contrato D-047) ---------------------------------

func kiting_result(level: String, state: String, phases: int, restarts: int, seconds: float) -> Dictionary:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return {}
	return mr.call(&"kiting", level, state, phases, restarts, seconds) as Dictionary


## D-114: o Reflexo saiu do jogo, mas saves antigos ainda guardam resultados dele. Monta um
## resultado no formato que o Reflexo gravava (modo "reflexo", nota pela taxa de desvio).
func legacy_reflexo_result(elo: String, dodged: int, hit: int, avg_ms: float, seconds: float = 300.0) -> Dictionary:
	var total: int = dodged + hit
	var rate: float = float(dodged) / float(total) if total > 0 else 0.0
	var top: int = Rules.ELOS.size() - 1
	return {
		"mode": "reflexo", "elo_played": elo, "seconds": seconds, "state": "time_up",
		"dodged": dodged, "hit": hit, "dodge_rate": rate, "avg_reaction_ms": avg_ms,
		"rating": Rules.ELOS[clampi(floori(rate * float(top) + 0.000001), 0, top)],
	}


# --- navegacao (contrato D-047) ----------------------------------------------

func spawn_nav(path: String, cfg: Variant = null, setup: Variant = null) -> Node:
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not root.has_signal(&"scene_requested"):
		fail_test("contrato: %s nao tem o sinal scene_requested" % path)
		root.free()
		return null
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


func capture(n: Node) -> Array[Node]:
	var got: Array[Node] = []
	n.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	return got


func adopt(nodes: Array[Node], in_tree: bool = false) -> void:
	for n: Node in nodes:
		if n == null or not is_instance_valid(n) or n.is_inside_tree():
			continue
		if in_tree:
			add_child_autofree(n)
		else:
			autofree(n)


func _collect_buttons(n: Node, out: Array[Button]) -> void:
	if n is Button:
		out.append(n as Button)
	for c: Node in n.get_children():
		_collect_buttons(c, out)


## Botao cujo texto (sem acento/maiusculas) bate com algum dos textos dados; null se nao houver.
func find_button(root: Node, texts: Array) -> Button:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		var t: String = b.text.strip_edges().to_lower()
		for want: Variant in texts:
			if t == str(want).to_lower():
				return b
	return null


func need_button(root: Node, texts: Array) -> Button:
	var b: Button = find_button(root, texts)
	if b == null:
		fail_test("contrato: falta o botao %s em %s" % [str(texts), root])
	return b


func press(root: Node, texts: Array) -> bool:
	var b: Button = need_button(root, texts)
	if b == null:
		return false
	b.pressed.emit()
	return true


## Botao "ativo" = existe, visivel na arvore e habilitado.
func is_active(b: Button) -> bool:
	return b != null and b.is_visible_in_tree() and not b.disabled


func _collect_text(n: Node, out: Array[String]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is Label:
		out.append((n as Label).text)
	elif n is RichTextLabel:
		out.append((n as RichTextLabel).get_parsed_text())
	elif n is Button:
		out.append((n as Button).text)
	for c: Node in n.get_children():
		_collect_text(c, out)


func visible_text(n: Node) -> String:
	var parts: Array[String] = []
	_collect_text(n, parts)
	return "\n".join(parts)


func has_re(text: String, pattern: String) -> bool:
	var re: RegEx = RegEx.new()
	re.compile(pattern)
	return re.search(text.to_lower()) != null


# --- partidas de Kiting dirigidas pelo teste (mesmo jeito de tests/ui/test_resultado.gd) ---

func kiting_mode(level: String, phase: int = 1) -> Node:
	var cfg: Dictionary = {"level": level}
	if phase > 1:
		cfg["phase"] = phase
	var m: Node = spawn_nav(KITING, cfg)
	if m == null:
		return null
	for meth: String in ["get_result", "get_result_screen", "get_level", "get_run", "get_enemies"]:
		if not need_method(m, meth):
			return null
	return m


func win_kiting(m: Node) -> void:
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	# D-134: a fase 5 so termina com o chefe derrubado.
	await CHEFE.clear_phase(get_tree(), m)
	await wait_until(func() -> bool: return str(run.get("state")) == "won", 3.0)
	await wait_physics_frames(3)


func time_up_kiting(m: Node) -> void:
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	run.call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(3)


## Copia para um Array sem tipo de ints (compara series sem depender de Array[int] x Array).
func ints(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in (v as Array):
			out.append(int(x))
	return out


## D-136: nenhuma palavra de elo (palavra inteira, sem acento/maiusculas) no texto dado.
func assert_sem_elo(text: String, onde: String) -> void:
	var low: String = text.to_lower()
	for w: String in OLD_ELO_WORDS:
		assert_false(has_re(low, "\\b%s\\b" % w), "D-136: '%s' (nome de elo) apareceu em %s" % [w, onde])
	assert_false(has_re(low, "grão-mestre|grao-mestre|grao_mestre"), "D-136: Grao-Mestre apareceu em %s" % onde)
	assert_false(has_re(low, "\\belo\\b"), "D-136: a palavra 'elo' apareceu em %s" % onde)
