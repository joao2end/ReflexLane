extends "res://tests/_support/contract_test.gd"
## D-029 + D-136: os numeros de cada NIVEL de dificuldade (Facil, Medio, Dificil, Expert; os
## numeros vem das linhas de calibracao bronze/ouro/diamante/desafiante de game/data/elos.tres)
## sao ajustados por simulacao, nao por chute. Um bot deterministico e headless joga o Kiting pela API
## publica do Player, com tempo de reacao e precisao configuraveis; o runner roda N
## partidas com semente por nivel, em passo fixo de fisica (sem esperar frames).
## Propriedades (D-010, D-024, D-036, D-054):
##   1. bot perfeito (0 ms, precisao 1) vence as 5 fases nos 4 niveis (inclusive o Expert);
##   2. bot com a reacao tipica do nivel vence o proprio nivel com taxa na faixa
##      [BAND_MIN, BAND_MAX] e vence o nivel acima (um degrau) com taxa menor;
##   3. a taxa de vitoria de um mesmo bot nunca sobe subindo a escada de niveis.
## D-077: o Farm saiu do jogo; a antiga propriedade 4 (lane, alavancas farm_*, faixas de
## CS/min, FarmBot, run_farm) foi apagada. A remocao e conferida em
## tests/guardrails/test_remocao_d077.gd.
## Balancear = o implementador ajusta game/data/elos.tres (linhas de origem) ate estes testes passarem.
## Contrato completo: tests/CONTRATO_balanceamento.md.

const RUNNER: String = "res://src/sim/balance_runner.gd"
const KITING_BOT: String = "res://src/sim/kiting_bot.gd"
const TOOL: String = "res://src/sim/balance_tool.gd"

## D-136: reacao media (ms) de um jogador tipico de cada nivel = a do elo de origem
## (bronze 400, ouro 300, diamante 200, desafiante 140). O runner expoe a mesma tabela
## (LEVEL_REACTION_MS).
const LEVELS: PackedStringArray = ["facil", "medio", "dificil", "expert"]
const TYPICAL_REACTION_MS: Dictionary = {"facil": 400.0, "medio": 300.0, "dificil": 200.0, "expert": 140.0}
## Precisao (fracao de comandos que saem como pretendido) do jogador tipico, igual em todos os niveis.
const TYPICAL_ACCURACY: float = 0.9
## Desvio padrao da reacao sorteada, como fracao da media (os dois bots).
const REACTION_JITTER: float = 0.2
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
## Bot lento para provar que a reacao importa.
const SLOW_REACTION_MS: float = 1000.0

## Faixa da taxa de vitoria do bot tipico no proprio nivel.
const BAND_MIN: float = 0.4
const BAND_MAX: float = 0.8
## Degraus acima do proprio nivel em que o bot tipico precisa vencer menos.
const HARDER_STEPS: int = 1
## Bot usado na checagem de monotonia (o tipico deste nivel).
const MONOTONIC_BOT_LEVEL: String = "medio"

const KITING_SEEDS: int = 10
const PERFECT_SEEDS: int = 2
const FIRST_SEED: int = 1

## Orcamento de tempo real, medido em 2026-12-10 na maquina do usuario, rodando esta
## suite pelo GUT com outros Godot headless em paralelo: 291 partidas de Kiting em 528 s
## (media 1,81 s, pior 2,90 s), mais ~13 s da tabela. D-077: as 24 partidas de Farm
## (178 s) sairam; o teto da suite caiu de 900 s para 700 s (~30% de folga).
## D-147: com as formacoes (D-138) a media subiu para ~2,6 s; teto medio 2,5 -> 3,0 s e de
## partida unica 2,0 -> 2,4 s.
## Uma partida de Kiting de 5 min (o pior caso de custo) fica abaixo disto:
const MATCH_WALL_SECONDS_MAX: float = 2.4
## Media por partida de Kiting na suite inteira.
const KITING_MEAN_WALL_SECONDS_MAX: float = 3.0
const SUITE_WALL_SECONDS_MAX: float = 700.0

const KITING_KEYS: PackedStringArray = ["won", "phase", "restarts", "hits", "seconds", "steps"]
## O bot so age pela API publica do Player (move/ataque/parar): nada de trapaca.
const BOT_FORBIDDEN: PackedStringArray = [
	"grant_invulnerability", "take_hit", "take_damage", "reset_to", "configure(",
	"set_active", "cast_q", "cast_e", "cast_r", "cast_flash", "cast_heal", "time_scale",
	"Difficulty", "elos.tres", "dificuldades.tres", "EloParams", "DifficultyLevel", "passive", "on_player_hit", "on_phase_cleared",
]
## Atribuir posicao/vida/estado de outro objeto, ou mexer em membro privado alheio.
const BOT_FORBIDDEN_RE: PackedStringArray = [
	"\\.(global_)?position\\s*[+\\-*/]?=[^=]",
	"\\.(global_)?transform\\s*=[^=]",
	"\\.hp\\s*[+\\-*/]?=[^=]",
	"\\.active\\s*=[^=]",
	"\\._(?!init\\b)[a-z]",
]

## Resultados compartilhados entre os testes deste arquivo (cada partida roda uma vez).
static var _cache: Dictionary = {}
static var _wall_usec: int = 0
static var _runs: int = 0
## Custo por tipo de partida: {"kiting": {"runs", "usec", "max_usec"}}.
static var _cost: Dictionary = {}


# --- infraestrutura ----------------------------------------------------------

func _runner() -> Object:
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return null
	var r: Object = s.new()
	for m: String in ["run_kiting", "table_text"]:
		if not need_method(r, m):
			return null
	return r


func _check_keys(res: Variant, keys: PackedStringArray, what: String) -> bool:
	if not (res is Dictionary):
		fail_test("contrato: %s precisa devolver Dictionary (veio %s)" % [what, type_string(typeof(res))])
		return false
	var d: Dictionary = res
	for k: String in keys:
		if not d.has(k):
			fail_test("contrato: resultado de %s sem a chave '%s' (%s)" % [what, k, d])
			return false
	return true


func _run(kind: String, level: String, reaction_ms: float, accuracy: float, seed: int,
		use_cache: bool = true) -> Dictionary:
	var key: String = "%s|%s|%.1f|%.3f|%d" % [kind, level, reaction_ms, accuracy, seed]
	if use_cache and _cache.has(key):
		return _cache[key]
	var r: Object = _runner()
	if r == null:
		return {}
	var method: StringName = &"run_kiting"
	var t0: int = Time.get_ticks_usec()
	var res: Variant = r.call(method, self, level, reaction_ms, accuracy, seed)
	var dt: int = Time.get_ticks_usec() - t0
	_wall_usec += dt
	_runs += 1
	var c: Dictionary = _cost.get(kind, {"runs": 0, "usec": 0, "max_usec": 0})
	c["runs"] = int(c["runs"]) + 1
	c["usec"] = int(c["usec"]) + dt
	c["max_usec"] = maxi(int(c["max_usec"]), dt)
	_cost[kind] = c
	if not _check_keys(res, KITING_KEYS, String(method)):
		return {}
	var d: Dictionary = res
	d["_wall_s"] = float(dt) / 1_000_000.0
	if use_cache:
		_cache[key] = d
	return d


## Fracao de vitorias em `seeds` partidas de Kiting (sementes FIRST_SEED..); -1 se o contrato falhou.
func _rate(level: String, reaction_ms: float, accuracy: float, seeds: int) -> float:
	var won: int = 0
	for i: int in seeds:
		var d: Dictionary = _run("kiting", level, reaction_ms, accuracy, FIRST_SEED + i)
		if d.is_empty():
			return -1.0
		if bool(d["won"]):
			won += 1
	return float(won) / float(seeds)


func _typical_rate(bot_level: String, played_level: String) -> float:
	return _rate(played_level, TYPICAL_REACTION_MS[bot_level], TYPICAL_ACCURACY, KITING_SEEDS)


func _source(path: String) -> String:
	var s: GDScript = need_script(path)
	return s.source_code if s != null else ""


func _init_args(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var s: GDScript = need_script(path)
	if s == null:
		return out
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name", "")) == "_init":
			for a: Dictionary in m.get("args", []):
				out.append(str(a.get("name", "")))
	return out


# --- contrato: arquivos, API e honestidade do bot -------------------------------

func test_contrato_runner_e_tabela_de_reacao() -> void:
	var r: Object = _runner()
	if r == null:
		return
	var s: GDScript = r.get_script() as GDScript
	var cm: Dictionary = s.get_script_constant_map()
	assert_true(cm.has("LEVEL_REACTION_MS"), "contrato D-136: BalanceRunner.LEVEL_REACTION_MS (por nivel)")
	assert_true(cm.has("TYPICAL_ACCURACY"), "contrato: BalanceRunner.TYPICAL_ACCURACY")
	if not cm.has("LEVEL_REACTION_MS") or not cm.has("TYPICAL_ACCURACY"):
		return
	var table: Dictionary = cm["LEVEL_REACTION_MS"]
	assert_eq(table.size(), LEVELS.size(), "so os 4 niveis")
	for level: String in LEVELS:
		assert_true(table.has(level), "LEVEL_REACTION_MS sem %s" % level)
		if table.has(level):
			assert_almost_eq(float(table[level]), float(TYPICAL_REACTION_MS[level]), 0.001, "reacao tipica de %s" % level)
	assert_almost_eq(float(cm["TYPICAL_ACCURACY"]), TYPICAL_ACCURACY, 0.0001)
	var args: PackedStringArray = []
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name", "")) == "run_kiting":
			for a: Dictionary in m.get("args", []):
				args.append(str(a.get("name", "")))
	assert_eq(args, PackedStringArray(["parent", "level", "reaction_ms", "accuracy", "seed", "submode"]),
		"D-136: run_kiting(parent, level, reaction_ms, accuracy, seed, submode = misto)")


func test_contrato_bots_so_recebem_reacao_precisao_e_semente() -> void:
	# O bot nao sabe o nivel: so a reacao, a precisao e a semente (mesma estrategia em todo nivel).
	for path: String in [KITING_BOT]:
		var s: GDScript = need_script(path)
		if s == null:
			continue
		assert_eq(_init_args(path), PackedStringArray(["reaction_ms", "accuracy", "seed"]),
				"%s: _init(reaction_ms, accuracy, seed)" % path)
		var cm: Dictionary = s.get_script_constant_map()
		assert_true(cm.has("REACTION_JITTER"), "contrato: %s.REACTION_JITTER" % path)
		if cm.has("REACTION_JITTER"):
			assert_almost_eq(float(cm["REACTION_JITTER"]), REACTION_JITTER, 0.0001, path)
		var bot: Object = s.new(250.0, 0.75, 7)
		for prop: String in ["reaction_ms", "accuracy", "seed"]:
			need_prop(bot, prop)
		if need_prop(bot, "reaction_ms"):
			assert_almost_eq(float(bot.get("reaction_ms")), 250.0, 0.001)
		if need_prop(bot, "accuracy"):
			assert_almost_eq(float(bot.get("accuracy")), 0.75, 0.0001)
		need_method(bot, "step")


func test_bots_nao_trapaceiam_nem_conhecem_o_nivel() -> void:
	for path: String in [KITING_BOT]:
		var src: String = _source(path)
		if src.is_empty():
			continue
		var code: String = _strip_comments(src)
		for level: String in LEVELS:
			assert_false(code.contains("\"%s\"" % level), "%s cita o nivel %s: o bot nao pode conhecer o nivel" % [path, level])
		for elo: String in Rules.ELOS:
			assert_false(code.contains("\"%s\"" % elo), "%s cita o elo %s" % [path, elo])
		for bad: String in BOT_FORBIDDEN:
			assert_false(code.contains(bad), "%s usa '%s': o bot so age pela API publica do Player" % [path, bad])
		for pattern: String in BOT_FORBIDDEN_RE:
			var re: RegEx = RegEx.create_from_string(pattern)
			var m: RegExMatch = re.search(code)
			assert_null(m, "%s: '%s' (atribui estado alheio ou usa membro privado)" % [
				path, m.get_string() if m != null else ""])


static func _strip_comments(src: String) -> String:
	var out: PackedStringArray = []
	for line: String in src.split("\n"):
		var i: int = line.find("#")
		out.append(line.substr(0, i) if i >= 0 else line)
	return "\n".join(out)


func test_ferramenta_de_tabela_existe() -> void:
	var s: GDScript = need_script(TOOL)
	if s != null:
		assert_eq(s.get_instance_base_type(), &"SceneTree",
				"contrato: %s estende SceneTree (godot --headless -s %s -- [sementes])" % [TOOL, TOOL])
	var r: Object = _runner()
	if r == null:
		return
	var t0: int = Time.get_ticks_usec()
	var txt: Variant = r.call(&"table_text", self, 1, PackedStringArray(["facil"]))
	_wall_usec += Time.get_ticks_usec() - t0
	assert_true(txt is String, "table_text devolve String")
	if not (txt is String):
		return
	var t: String = txt
	assert_true(t.contains("facil"), "a tabela lista o nivel pedido")
	assert_false(t.contains("expert"), "a tabela so lista os niveis pedidos")
	assert_false(t.contains("bronze"), "D-136: a tabela nao fala em elo")
	for col: String in ["nivel", "reacao_ms", "vitoria_propria", "vitoria_+1", "vitoria_perfeito"]:
		assert_true(t.contains(col), "a tabela tem a coluna %s" % col)
	assert_false(t.contains("cs_min"), "D-077: a tabela nao tem mais as colunas do Farm")


# --- runner: sincrono, limpo, deterministico, rapido -----------------------------

func test_runner_e_sincrono_e_nao_deixa_nos() -> void:
	var before: int = get_child_count()
	var d: Dictionary = _run("kiting", "facil", TYPICAL_REACTION_MS["facil"], TYPICAL_ACCURACY, FIRST_SEED)
	if d.is_empty():
		return
	assert_eq(get_child_count(), before, "o runner remove o modo do pai antes de voltar")
	assert_eq(Engine.time_scale, 1.0, "o runner nao deixa Engine.time_scale alterado")


func test_passo_fixo_igual_ao_jogo() -> void:
	var tps: float = float(Engine.physics_ticks_per_second)
	var d: Dictionary = _run("kiting", "facil", TYPICAL_REACTION_MS["facil"], TYPICAL_ACCURACY, FIRST_SEED)
	if d.is_empty():
		return
	assert_almost_eq(float(d["seconds"]), float(d["steps"]) / tps, 2.0 / tps,
			"seconds = steps / physics_ticks_per_second (passo de fisica do jogo)")
	assert_lte(float(d["seconds"]), Rules.MAX_MATCH_SECONDS + 2.0 / tps, "D-008: no maximo 5 min")
	assert_between(int(d["phase"]), 1, Rules.KITING_MAX_ENEMIES)
	if bool(d["won"]):
		assert_eq(int(d["phase"]), Rules.KITING_MAX_ENEMIES, "vitoria = fase 5 vencida (D-024)")


func test_mesma_semente_mesmo_resultado() -> void:
	# A primeira chamada usa o cache (a mesma partida serve as propriedades abaixo);
	# a segunda roda de novo do zero. Assim o determinismo custa 1 partida.
	var a: Dictionary = _run("kiting", "medio", TYPICAL_REACTION_MS["medio"], TYPICAL_ACCURACY, FIRST_SEED)
	var b: Dictionary = _run("kiting", "medio", TYPICAL_REACTION_MS["medio"], TYPICAL_ACCURACY, FIRST_SEED, false)
	if a.is_empty() or b.is_empty():
		return
	for k: String in KITING_KEYS:
		assert_eq(a[k], b[k], "kiting: mesma semente, mesmo '%s'" % k)


func test_partida_inteira_cabe_no_orcamento_de_tempo() -> void:
	# Bot lento no nivel mais dificil: tende a ir ate o fim dos 5 min (pior caso de custo).
	var d: Dictionary = _run("kiting", "expert", SLOW_REACTION_MS, TYPICAL_ACCURACY, FIRST_SEED)
	if d.is_empty():
		return
	assert_lt(float(d["_wall_s"]), MATCH_WALL_SECONDS_MAX,
			"uma partida (%.0f s de jogo) levou %.2f s reais" % [float(d["seconds"]), float(d["_wall_s"])])


# --- propriedades de balanceamento (D-029) ---------------------------------------

func test_1_bot_perfeito_vence_todos_os_niveis() -> void:
	for level: String in LEVELS:
		for i: int in PERFECT_SEEDS:
			var d: Dictionary = _run("kiting", level, PERFECT_REACTION_MS, PERFECT_ACCURACY, FIRST_SEED + i)
			if d.is_empty():
				return
			assert_true(bool(d["won"]), "bot perfeito perdeu no %s (semente %d): fase %d, %d reinicios, %.0f s" % [
				level, FIRST_SEED + i, int(d["phase"]), int(d["restarts"]), float(d["seconds"])])


func test_2a_bot_tipico_vence_o_proprio_nivel_na_faixa() -> void:
	for level: String in LEVELS:
		var rate: float = _typical_rate(level, level)
		if rate < 0.0:
			return
		assert_between(rate, BAND_MIN, BAND_MAX,
				"bot tipico de %s (%d ms) venceu %s em %d%% (faixa %d-%d%%)" % [
				level, int(TYPICAL_REACTION_MS[level]), level, roundi(rate * 100.0),
				roundi(BAND_MIN * 100.0), roundi(BAND_MAX * 100.0)])


func test_2b_bot_tipico_vence_menos_o_nivel_acima() -> void:
	for i: int in LEVELS.size() - HARDER_STEPS:
		var level: String = LEVELS[i]
		var harder: String = LEVELS[i + HARDER_STEPS]
		var own: float = _typical_rate(level, level)
		var up: float = _typical_rate(level, harder)
		if own < 0.0 or up < 0.0:
			return
		assert_lt(up, own, "bot tipico de %s: %s %d%% nao e menor que %s %d%%" % [
				level, harder, roundi(up * 100.0), level, roundi(own * 100.0)])


func test_3_dificuldade_monotona_na_escada() -> void:
	var prev: float = -1.0
	var prev_level: String = ""
	for level: String in LEVELS:
		var rate: float = _typical_rate(MONOTONIC_BOT_LEVEL, level)
		if rate < 0.0:
			return
		if prev >= 0.0:
			assert_lte(rate, prev, "bot tipico de %s venceu mais em %s (%d%%) que em %s (%d%%)" % [
					MONOTONIC_BOT_LEVEL, level, roundi(rate * 100.0), prev_level, roundi(prev * 100.0)])
		prev = rate
		prev_level = level


func test_reacao_importa() -> void:
	var elo: String = LEVELS[LEVELS.size() - 1]
	var typical: float = _typical_rate(elo, elo)
	var slow: float = _rate(elo, SLOW_REACTION_MS, TYPICAL_ACCURACY, KITING_SEEDS)
	var perfect: float = _rate(elo, PERFECT_REACTION_MS, PERFECT_ACCURACY, PERFECT_SEEDS)
	if typical < 0.0 or slow < 0.0 or perfect < 0.0:
		return
	assert_lt(slow, typical, "bot de %d ms venceu %s tanto quanto o tipico" % [int(SLOW_REACTION_MS), elo])
	assert_gte(perfect, typical, "bot perfeito venceu menos que o tipico em %s" % elo)


# --- orcamento total (roda por ultimo: GUT segue a ordem do arquivo) ---------------

func test_zz_suite_inteira_dentro_do_orcamento() -> void:
	var total: float = float(_wall_usec) / 1_000_000.0
	gut.p("balanceamento: %d partidas simuladas em %.1f s reais" % [_runs, total])
	if _runs == 0:
		fail_test("contrato: nenhuma partida simulada (runner ausente)")
		return
	var k: Dictionary = _cost.get("kiting", {"runs": 0, "usec": 0, "max_usec": 0})
	gut.p("  kiting: %d partidas, %.1f s (media %.2f s, pior %.2f s)" % [int(k["runs"]),
			float(k["usec"]) / 1e6, float(k["usec"]) / 1e6 / maxf(float(k["runs"]), 1.0), float(k["max_usec"]) / 1e6])
	if int(k["runs"]) > 0:
		assert_lt(float(k["usec"]) / 1e6 / float(k["runs"]), KITING_MEAN_WALL_SECONDS_MAX,
				"media por partida de Kiting acima do orcamento")
	assert_eq(_cost.keys(), ["kiting"], "D-077: a suite so simula partidas de Kiting")
	assert_lt(total, SUITE_WALL_SECONDS_MAX, "a suite de balanceamento levou %.1f s (limite %.0f s)" % [
			total, SUITE_WALL_SECONDS_MAX])
