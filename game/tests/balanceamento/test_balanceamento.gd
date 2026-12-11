extends "res://tests/_support/contract_test.gd"
## D-029: os numeros de cada elo (game/data/elos.tres) sao ajustados por simulacao,
## nao por chute. Um bot deterministico e headless joga o Kiting (e o Farm) pela API
## publica do Player, com tempo de reacao e precisao configuraveis; o runner roda N
## partidas com semente por elo, em passo fixo de fisica (sem esperar frames).
## Propriedades (D-010, D-024, D-036, D-054):
##   1. bot perfeito (0 ms, precisao 1) vence as 5 fases em todos os elos;
##   2. bot com a reacao tipica do elo vence o proprio elo com taxa na faixa
##      [BAND_MIN, BAND_MAX] e vence o elo dois degraus acima com taxa menor;
##   3. a taxa de vitoria de um mesmo bot nunca sobe subindo a escada de elos;
##   4. Farm (lane do D-065): elos.tres tem alavancas do Farm por elo; o bot de last
##      hit com a reacao tipica do elo fica na faixa de CS/min do proprio elo (D-036),
##      e um bot com o dobro da reacao faz bem menos CS.
## Balancear = o implementador ajusta game/data/elos.tres ate estes testes passarem.
## Contrato completo: tests/CONTRATO_balanceamento.md.

const RUNNER: String = "res://src/sim/balance_runner.gd"
const KITING_BOT: String = "res://src/sim/kiting_bot.gd"
const FARM_BOT: String = "res://src/sim/farm_bot.gd"
const TOOL: String = "res://src/sim/balance_tool.gd"
const ELO_SCORE: String = "res://src/core/elo_score.gd"

## Proposta do gerente (CONTRATO_balanceamento.md): reacao media (ms) de um jogador
## tipico de cada elo. O runner expoe a mesma tabela (TYPICAL_REACTION_MS).
const TYPICAL_REACTION_MS: Dictionary = {
	"ferro": 450.0, "bronze": 400.0, "prata": 350.0, "ouro": 300.0, "platina": 260.0,
	"esmeralda": 230.0, "diamante": 200.0, "mestre": 180.0, "grao_mestre": 160.0,
	"desafiante": 140.0,
}
## Precisao (fracao de comandos que saem como pretendido) do jogador tipico, igual em todos os elos.
const TYPICAL_ACCURACY: float = 0.9
## Desvio padrao da reacao sorteada, como fracao da media (os dois bots).
const REACTION_JITTER: float = 0.2
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
## Bot lento para provar que a reacao importa.
const SLOW_REACTION_MS: float = 1000.0

## Faixa da taxa de vitoria do bot tipico no proprio elo.
const BAND_MIN: float = 0.4
const BAND_MAX: float = 0.8
## Degraus acima do proprio elo em que o bot tipico precisa vencer menos.
const HARDER_STEPS: int = 2
## Bot usado na checagem de monotonia (o tipico deste elo).
const MONOTONIC_BOT_ELO: String = "ouro"

const KITING_SEEDS: int = 10
const PERFECT_SEEDS: int = 2
## D-065: uma partida da lane do Farm custa ~8 s reais (fisica de verdade de 5 min com
## duas waves, torres e adversario). 2 sementes por elo: cada partida ja soma ~50-60
## last hits, entao a media de 2 e estavel; 3 sementes custavam +80 s sem mudar a faixa.
const FARM_SEEDS: int = 2
const FIRST_SEED: int = 1

## D-036: CS/min onde cada faixa comeca (indice 0 = bronze). Copia da decisao aceita.
const D036_THRESHOLDS: Array[float] = [5.0, 5.5, 6.3, 7.0, 7.4, 8.0, 9.0, 10.0, 11.0]
const CPM_EPSILON: float = 0.05
## Teto da faixa do topo = CS maximo possivel na lane em 5 min (calculado de farm_mode.tres:
## waves de wave_size minions a cada wave_interval desde first_wave_delay, +1 canhao a cada
## siege_every waves). Com os dados de hoje: 10 waves x 6 + 3 canhoes = 63 CS = 12,6/min.
const FARM_PARAMS: String = "res://data/farm_mode.tres"
const FARM_LANE_CAP_FALLBACK: float = 12.6

## D-065: o Farm precisa de alavancas por elo em elos.tres (EloParams). Dificuldade nunca
## diminui subindo de elo (D-010). Ver tests/CONTRATO_balanceamento.md.
const FARM_ELO_FIELDS: PackedStringArray = [
	"farm_ally_minion_damage", "farm_ally_tower_damage_minion", "opponent_harass_damage",
]
## Pelo menos uma destas precisa mudar entre Ferro e Desafiante (a lane escala com o elo).
const FARM_NEW_FIELDS: PackedStringArray = ["farm_ally_minion_damage", "farm_ally_tower_damage_minion"]

## "Reacao importa no Farm": nestes elos, um bot com FARM_SLOW_FACTOR x a reacao tipica
## (mesma precisao, mesma semente) faz pelo menos FARM_SLOW_MARGIN CS/min a menos.
const FARM_SLOW_ELOS: PackedStringArray = ["ouro", "diamante", "desafiante"]
const FARM_SLOW_FACTOR: float = 2.0
const FARM_SLOW_MARGIN: float = 1.0
const FARM_SLOW_SEEDS: int = 1

## Orcamento de tempo real, medido em 2026-12-10 na maquina do usuario, rodando esta
## suite pelo GUT com outros Godot headless em paralelo: 291 partidas de Kiting em 528 s
## (media 1,81 s, pior 2,90 s) e 24 de Farm em 178 s (media 7,4 s, pior 8,4 s); total
## 719 s com a tabela. O Kiting vem das sementes fixas do D-055 (nao muda aqui); o Farm
## caiu de 3 para 2 sementes e o determinismo reaproveita o cache. Folga de ~25-40%.
## Uma partida de Kiting de 5 min (o pior caso de custo) fica abaixo disto:
const MATCH_WALL_SECONDS_MAX: float = 2.0
const FARM_MATCH_WALL_SECONDS_MAX: float = 12.0
## Media por partida de Kiting na suite inteira.
const KITING_MEAN_WALL_SECONDS_MAX: float = 2.5
## Partidas de Farm que a suite pode rodar pelo _run (2 sementes x 10 elos + 3 lentos +
## 1 da checagem de determinismo = 24, folga de 2; a da tabela conta so no tempo total).
const FARM_RUNS_MAX: int = 26
const SUITE_WALL_SECONDS_MAX: float = 900.0

const KITING_KEYS: PackedStringArray = ["won", "phase", "restarts", "hits", "seconds", "steps"]
const FARM_KEYS: PackedStringArray = ["cs", "cs_per_min", "seconds", "steps"]
## O bot so age pela API publica do Player (move/ataque/parar): nada de trapaca.
const BOT_FORBIDDEN: PackedStringArray = [
	"grant_invulnerability", "take_hit", "take_damage", "reset_to", "configure(",
	"set_active", "cast_q", "cast_e", "cast_r", "cast_flash", "cast_heal", "time_scale",
	"Difficulty", "elos.tres", "EloParams", "passive", "on_player_hit", "on_phase_cleared",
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
## Custo por tipo de partida: {"kiting": {"runs", "usec", "max_usec"}, "farm": {...}}.
static var _cost: Dictionary = {}


# --- infraestrutura ----------------------------------------------------------

func _runner() -> Object:
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return null
	var r: Object = s.new()
	for m: String in ["run_kiting", "run_farm", "table_text"]:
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


func _run(kind: String, elo: String, reaction_ms: float, accuracy: float, seed: int,
		use_cache: bool = true) -> Dictionary:
	var key: String = "%s|%s|%.1f|%.3f|%d" % [kind, elo, reaction_ms, accuracy, seed]
	if use_cache and _cache.has(key):
		return _cache[key]
	var r: Object = _runner()
	if r == null:
		return {}
	var method: StringName = &"run_kiting" if kind == "kiting" else &"run_farm"
	var t0: int = Time.get_ticks_usec()
	var res: Variant = r.call(method, self, elo, reaction_ms, accuracy, seed)
	var dt: int = Time.get_ticks_usec() - t0
	_wall_usec += dt
	_runs += 1
	var c: Dictionary = _cost.get(kind, {"runs": 0, "usec": 0, "max_usec": 0})
	c["runs"] = int(c["runs"]) + 1
	c["usec"] = int(c["usec"]) + dt
	c["max_usec"] = maxi(int(c["max_usec"]), dt)
	_cost[kind] = c
	if not _check_keys(res, KITING_KEYS if kind == "kiting" else FARM_KEYS, String(method)):
		return {}
	var d: Dictionary = res
	d["_wall_s"] = float(dt) / 1_000_000.0
	if use_cache:
		_cache[key] = d
	return d


## Fracao de vitorias em `seeds` partidas de Kiting (sementes FIRST_SEED..); -1 se o contrato falhou.
func _rate(elo: String, reaction_ms: float, accuracy: float, seeds: int) -> float:
	var won: int = 0
	for i: int in seeds:
		var d: Dictionary = _run("kiting", elo, reaction_ms, accuracy, FIRST_SEED + i)
		if d.is_empty():
			return -1.0
		if bool(d["won"]):
			won += 1
	return float(won) / float(seeds)


func _typical_rate(bot_elo: String, played_elo: String) -> float:
	return _rate(played_elo, TYPICAL_REACTION_MS[bot_elo], TYPICAL_ACCURACY, KITING_SEEDS)


## CS/min medio do bot com `reaction_ms` no Farm do elo (sementes FIRST_SEED..); -1 se o contrato falhou.
func _mean_cpm_at(elo: String, reaction_ms: float, seeds: int) -> float:
	var total: float = 0.0
	for i: int in seeds:
		var d: Dictionary = _run("farm", elo, reaction_ms, TYPICAL_ACCURACY, FIRST_SEED + i)
		if d.is_empty():
			return -1.0
		total += float(d["cs_per_min"])
	return total / float(seeds)


func _mean_cpm(elo: String) -> float:
	return _mean_cpm_at(elo, TYPICAL_REACTION_MS[elo], FARM_SEEDS)


## CS/min maximo possivel na lane em 5 min, pelos dados de farm_mode.tres (D-027, D-065).
static func _lane_cap_cpm() -> float:
	var p: Resource = load(FARM_PARAMS)
	if p == null:
		return FARM_LANE_CAP_FALLBACK
	var size: int = int(p.get("wave_size"))
	var interval: float = float(p.get("wave_interval"))
	var first: float = float(p.get("first_wave_delay"))
	var siege_every: int = int(p.get("siege_every"))
	if size <= 0 or interval <= 0.0:
		return FARM_LANE_CAP_FALLBACK
	var waves: int = int(ceil((Rules.MAX_MATCH_SECONDS - first) / interval))
	var sieges: int = waves / siege_every if siege_every > 0 else 0
	return float(waves * size + sieges) / (Rules.MAX_MATCH_SECONDS / 60.0)


## [minimo, maximo) de CS/min aceito para o bot tipico do elo de indice i: comeca no piso
## D-036 do proprio elo e vai ate o piso do elo dois acima; no topo, ate o maximo da lane.
static func _cpm_band(i: int) -> Vector2:
	var lo: float = 0.0 if i == 0 else D036_THRESHOLDS[i - 1]
	var up_index: int = i + HARDER_STEPS - 1
	var hi: float = D036_THRESHOLDS[up_index] if up_index < D036_THRESHOLDS.size() else _lane_cap_cpm() + CPM_EPSILON
	return Vector2(lo, hi)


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
	assert_true(cm.has("TYPICAL_REACTION_MS"), "contrato: BalanceRunner.TYPICAL_REACTION_MS")
	assert_true(cm.has("TYPICAL_ACCURACY"), "contrato: BalanceRunner.TYPICAL_ACCURACY")
	if not cm.has("TYPICAL_REACTION_MS") or not cm.has("TYPICAL_ACCURACY"):
		return
	var table: Dictionary = cm["TYPICAL_REACTION_MS"]
	for elo: String in Rules.ELOS:
		assert_true(table.has(elo), "TYPICAL_REACTION_MS sem %s" % elo)
		if table.has(elo):
			assert_almost_eq(float(table[elo]), float(TYPICAL_REACTION_MS[elo]), 0.001, "reacao tipica de %s" % elo)
	assert_almost_eq(float(cm["TYPICAL_ACCURACY"]), TYPICAL_ACCURACY, 0.0001)


func test_contrato_bots_so_recebem_reacao_precisao_e_semente() -> void:
	# O bot nao sabe o elo: so a reacao, a precisao e a semente (mesma estrategia em todo elo).
	for path: String in [KITING_BOT, FARM_BOT]:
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


func test_bots_nao_trapaceiam_nem_conhecem_o_elo() -> void:
	for path: String in [KITING_BOT, FARM_BOT]:
		var src: String = _source(path)
		if src.is_empty():
			continue
		var code: String = _strip_comments(src)
		for elo: String in Rules.ELOS:
			assert_false(code.contains("\"%s\"" % elo), "%s cita o elo %s: o bot nao pode conhecer o elo" % [path, elo])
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
	var txt: Variant = r.call(&"table_text", self, 1, PackedStringArray(["bronze"]))
	_wall_usec += Time.get_ticks_usec() - t0
	assert_true(txt is String, "table_text devolve String")
	if not (txt is String):
		return
	var t: String = txt
	assert_true(t.contains("bronze"), "a tabela lista o elo pedido")
	assert_false(t.contains("desafiante"), "a tabela so lista os elos pedidos")
	for col: String in ["elo", "reacao_ms", "vitoria_propria", "vitoria_+2", "vitoria_perfeito", "cs_min", "meta_cs_min"]:
		assert_true(t.contains(col), "a tabela tem a coluna %s" % col)


# --- runner: sincrono, limpo, deterministico, rapido -----------------------------

func test_runner_e_sincrono_e_nao_deixa_nos() -> void:
	var before: int = get_child_count()
	var d: Dictionary = _run("kiting", "prata", TYPICAL_REACTION_MS["prata"], TYPICAL_ACCURACY, FIRST_SEED)
	if d.is_empty():
		return
	assert_eq(get_child_count(), before, "o runner remove o modo do pai antes de voltar")
	var f: Dictionary = _run("farm", "prata", TYPICAL_REACTION_MS["prata"], TYPICAL_ACCURACY, FIRST_SEED)
	if f.is_empty():
		return
	assert_eq(get_child_count(), before, "o runner remove o modo do pai antes de voltar (farm)")
	assert_eq(Engine.time_scale, 1.0, "o runner nao deixa Engine.time_scale alterado")


func test_passo_fixo_igual_ao_jogo() -> void:
	var tps: float = float(Engine.physics_ticks_per_second)
	var d: Dictionary = _run("kiting", "prata", TYPICAL_REACTION_MS["prata"], TYPICAL_ACCURACY, FIRST_SEED)
	if d.is_empty():
		return
	assert_almost_eq(float(d["seconds"]), float(d["steps"]) / tps, 2.0 / tps,
			"seconds = steps / physics_ticks_per_second (passo de fisica do jogo)")
	assert_lte(float(d["seconds"]), Rules.MAX_MATCH_SECONDS + 2.0 / tps, "D-008: no maximo 5 min")
	assert_between(int(d["phase"]), 1, Rules.KITING_MAX_ENEMIES)
	if bool(d["won"]):
		assert_eq(int(d["phase"]), Rules.KITING_MAX_ENEMIES, "vitoria = fase 5 vencida (D-024)")
	var f: Dictionary = _run("farm", "prata", TYPICAL_REACTION_MS["prata"], TYPICAL_ACCURACY, FIRST_SEED)
	if f.is_empty():
		return
	assert_almost_eq(float(f["seconds"]), Rules.MAX_MATCH_SECONDS, 2.0 / tps, "Farm roda os 5 min inteiros (D-008)")
	assert_almost_eq(float(f["seconds"]), float(f["steps"]) / tps, 2.0 / tps)
	var expected_cpm: float = float(f["cs"]) / (float(f["seconds"]) / 60.0)
	assert_almost_eq(float(f["cs_per_min"]), expected_cpm, 0.01, "cs_per_min = cs / minutos")


func test_mesma_semente_mesmo_resultado() -> void:
	# A primeira chamada usa o cache (a mesma partida serve as propriedades abaixo);
	# a segunda roda de novo do zero. Assim o determinismo custa 1 partida de cada tipo.
	for kind: String in ["kiting", "farm"]:
		var a: Dictionary = _run(kind, "ouro", TYPICAL_REACTION_MS["ouro"], TYPICAL_ACCURACY, FIRST_SEED)
		var b: Dictionary = _run(kind, "ouro", TYPICAL_REACTION_MS["ouro"], TYPICAL_ACCURACY, FIRST_SEED, false)
		if a.is_empty() or b.is_empty():
			return
		for k: String in (KITING_KEYS if kind == "kiting" else FARM_KEYS):
			assert_eq(a[k], b[k], "%s: mesma semente, mesmo '%s'" % [kind, k])


func test_partida_inteira_cabe_no_orcamento_de_tempo() -> void:
	# Bot lento no elo mais dificil: tende a ir ate o fim dos 5 min (pior caso de custo).
	var d: Dictionary = _run("kiting", "desafiante", SLOW_REACTION_MS, TYPICAL_ACCURACY, FIRST_SEED)
	if d.is_empty():
		return
	assert_lt(float(d["_wall_s"]), MATCH_WALL_SECONDS_MAX,
			"uma partida (%.0f s de jogo) levou %.2f s reais" % [float(d["seconds"]), float(d["_wall_s"])])
	# Farm (lane D-065): sempre os 5 min inteiros.
	var f: Dictionary = _run("farm", "desafiante", TYPICAL_REACTION_MS["desafiante"], TYPICAL_ACCURACY, FIRST_SEED)
	if f.is_empty():
		return
	assert_lt(float(f["_wall_s"]), FARM_MATCH_WALL_SECONDS_MAX,
			"uma partida de Farm (%.0f s de jogo) levou %.2f s reais" % [float(f["seconds"]), float(f["_wall_s"])])


# --- propriedades de balanceamento (D-029) ---------------------------------------

func test_1_bot_perfeito_vence_todos_os_elos() -> void:
	for elo: String in Rules.ELOS:
		for i: int in PERFECT_SEEDS:
			var d: Dictionary = _run("kiting", elo, PERFECT_REACTION_MS, PERFECT_ACCURACY, FIRST_SEED + i)
			if d.is_empty():
				return
			assert_true(bool(d["won"]), "bot perfeito perdeu em %s (semente %d): fase %d, %d reinicios, %.0f s" % [
				elo, FIRST_SEED + i, int(d["phase"]), int(d["restarts"]), float(d["seconds"])])


func test_2a_bot_tipico_vence_o_proprio_elo_na_faixa() -> void:
	for elo: String in Rules.ELOS:
		var rate: float = _typical_rate(elo, elo)
		if rate < 0.0:
			return
		assert_between(rate, BAND_MIN, BAND_MAX,
				"bot tipico de %s (%d ms) venceu %s em %d%% (faixa %d-%d%%)" % [
				elo, int(TYPICAL_REACTION_MS[elo]), elo, roundi(rate * 100.0),
				roundi(BAND_MIN * 100.0), roundi(BAND_MAX * 100.0)])


func test_2b_bot_tipico_vence_menos_dois_elos_acima() -> void:
	for i: int in Rules.ELOS.size() - HARDER_STEPS:
		var elo: String = Rules.ELOS[i]
		var harder: String = Rules.ELOS[i + HARDER_STEPS]
		var own: float = _typical_rate(elo, elo)
		var up: float = _typical_rate(elo, harder)
		if own < 0.0 or up < 0.0:
			return
		assert_lt(up, own, "bot tipico de %s: %s %d%% nao e menor que %s %d%%" % [
				elo, harder, roundi(up * 100.0), elo, roundi(own * 100.0)])


func test_3_dificuldade_monotona_na_escada() -> void:
	var prev: float = -1.0
	var prev_elo: String = ""
	for elo: String in Rules.ELOS:
		var rate: float = _typical_rate(MONOTONIC_BOT_ELO, elo)
		if rate < 0.0:
			return
		if prev >= 0.0:
			assert_lte(rate, prev, "bot tipico de %s venceu mais em %s (%d%%) que em %s (%d%%)" % [
					MONOTONIC_BOT_ELO, elo, roundi(rate * 100.0), prev_elo, roundi(prev * 100.0)])
		prev = rate
		prev_elo = elo


func test_reacao_importa() -> void:
	var elo: String = Rules.ELOS[Rules.ELOS.size() - 1]
	var typical: float = _typical_rate(elo, elo)
	var slow: float = _rate(elo, SLOW_REACTION_MS, TYPICAL_ACCURACY, KITING_SEEDS)
	var perfect: float = _rate(elo, PERFECT_REACTION_MS, PERFECT_ACCURACY, PERFECT_SEEDS)
	if typical < 0.0 or slow < 0.0 or perfect < 0.0:
		return
	assert_lt(slow, typical, "bot de %d ms venceu %s tanto quanto o tipico" % [int(SLOW_REACTION_MS), elo])
	assert_gte(perfect, typical, "bot perfeito venceu menos que o tipico em %s" % elo)


# --- Farm como lane (D-065): alavancas por elo e faixas de CS/min (D-036, D-055) ------

## Valores das alavancas do Farm em elos.tres, por elo (Rules.ELOS); {} se o contrato falhou.
func _farm_knobs() -> Dictionary:
	var out: Dictionary = {}
	for elo: String in Rules.ELOS:
		var p: EloParams = Difficulty.params(elo)
		if p == null:
			fail_test("elos.tres sem o elo %s" % elo)
			return {}
		var row: Dictionary = {}
		for field: String in FARM_ELO_FIELDS:
			if not (field in p):
				fail_test("contrato D-065: EloParams.%s (campo por elo em game/data/elos.tres via elo_params.gd)" % field)
				return {}
			row[field] = float(p.get(field))
		out[elo] = row
	return out


func test_4a_farm_tem_alavancas_por_elo_em_elos_tres() -> void:
	# Na lane do D-065 o bot farma ~10-12 CS/min em qualquer elo e com qualquer reacao:
	# sem alavanca por elo nao ha como cada elo pedir o reflexo do elo. Alavancas exigidas:
	#   farm_ally_minion_damage        dano de cada golpe dos minions aliados nos inimigos
	#                                  (maior = janela de last hit mais curta);
	#   farm_ally_tower_damage_minion  dano do tiro da torre aliada nos minions inimigos
	#                                  (maior = last hit sob a torre mais dificil);
	#   opponent_harass_damage         ja existe (provocacao do adversario).
	var knobs: Dictionary = _farm_knobs()
	if knobs.is_empty():
		return
	for field: String in FARM_ELO_FIELDS:
		var prev: float = -1.0
		for elo: String in Rules.ELOS:
			var v: float = float(knobs[elo][field])
			assert_gt(v, 0.0, "%s de %s precisa ser > 0" % [field, elo])
			assert_gte(v, prev, "D-010: %s nunca diminui subindo de elo (%s: %.1f < %.1f)" % [field, elo, v, prev])
			prev = v
	var lo: Dictionary = knobs[Rules.ELOS[0]]
	var hi: Dictionary = knobs[Rules.ELOS[Rules.ELOS.size() - 1]]
	var scales: bool = false
	for field: String in FARM_NEW_FIELDS:
		if float(hi[field]) > float(lo[field]):
			scales = true
	assert_true(scales, "D-065: a lane precisa ficar mais dificil subindo de elo (%s iguais de %s a %s)" % [
			", ".join(FARM_NEW_FIELDS), Rules.ELOS[0], Rules.ELOS[Rules.ELOS.size() - 1]])


## Modo Farm estatico (sem waves, minions parados, adversario parado) para conferir a ligacao.
func _farm_lane(elo: String, towers: bool) -> Node:
	var packed: PackedScene = need_scene("res://src/modes/farm/farm_mode.tscn")
	if packed == null:
		return null
	var m: Node = packed.instantiate()
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", {
		"elo": elo, "first_wave_delay": 0.1, "waves_enabled": false, "minions_ai": false,
		"towers_active": towers, "opponent_ai": false,
	})
	add_child_autofree(m)
	for meth: String in ["spawn_minion", "get_towers", "get_player"]:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(2)
	return m


func test_4b_lane_do_farm_usa_as_alavancas_do_elo() -> void:
	var knobs: Dictionary = _farm_knobs()
	if knobs.is_empty():
		return
	for elo: String in [Rules.ELOS[0], Rules.ELOS[Rules.ELOS.size() - 1]]:
		var m: Node = await _farm_lane(elo, true)
		if m == null:
			return
		var ally_tower: Node3D = null
		var enemy_tower: Node3D = null
		for t: Variant in m.call(&"get_towers") as Array:
			var n: Node3D = t as Node3D
			if n != null and str(n.get("team")) == "ally":
				ally_tower = n
			elif n != null:
				enemy_tower = n
		if ally_tower == null or enemy_tower == null:
			fail_test("D-065: o Farm precisa das torres aliada e inimiga")
			return
		var a: Vector3 = Vector3(ally_tower.global_position.x, 0.0, ally_tower.global_position.z)
		var e: Vector3 = Vector3(enemy_tower.global_position.x, 0.0, enemy_tower.global_position.z)
		var dir: Vector3 = (e - a).normalized()
		# Minion aliado no meio da lane, longe das torres: o dano dele vem do elo.
		var ally: Node3D = m.call(&"spawn_minion", "ally", (a + e) * 0.5, "normal") as Node3D
		if ally == null or not need_prop(ally, "damage"):
			return
		assert_almost_eq(num(ally, "damage"), float(knobs[elo]["farm_ally_minion_damage"]), 0.001,
				"%s: dano do minion aliado = elos.tres farm_ally_minion_damage" % elo)
		# Minion inimigo dentro do alcance da torre aliada: o 1o tiro tira o dano do elo.
		var range_a: float = float(ally_tower.get("attack_range"))
		var foe: Node3D = m.call(&"spawn_minion", "enemy", a + dir * (range_a * 0.5), "normal") as Node3D
		if foe == null:
			return
		var p: Node3D = m.call(&"get_player") as Node3D
		p.global_position = a - dir * 2.0
		var full: float = num(foe, "max_hp")
		await wait_until(func() -> bool: return float(foe.get("hp")) < full, float(ally_tower.get("attack_interval")) * 2.0 + 2.0)
		var dealt: float = full - num(foe, "hp")
		assert_almost_eq(dealt, minf(float(knobs[elo]["farm_ally_tower_damage_minion"]), full), 0.001,
				"%s: tiro da torre aliada no minion inimigo = elos.tres farm_ally_tower_damage_minion" % elo)
		m.queue_free()
		await wait_physics_frames(1)


func test_4c_farm_bot_tipico_na_faixa_de_cs_do_proprio_elo() -> void:
	for i: int in Rules.ELOS.size():
		var elo: String = Rules.ELOS[i]
		var cpm: float = _mean_cpm(elo)
		if cpm < 0.0:
			return
		var band: Vector2 = _cpm_band(i)
		assert_true(cpm >= band.x and cpm < band.y,
				"Farm: bot tipico de %s (%d ms) fez %.2f CS/min; faixa [%.1f, %.1f)" % [
				elo, int(TYPICAL_REACTION_MS[elo]), cpm, band.x, band.y])


func test_4d_farm_bot_lento_faz_bem_menos_cs() -> void:
	for elo: String in FARM_SLOW_ELOS:
		var typical: float = _mean_cpm_at(elo, TYPICAL_REACTION_MS[elo], FARM_SLOW_SEEDS)
		var slow_ms: float = float(TYPICAL_REACTION_MS[elo]) * FARM_SLOW_FACTOR
		var slow: float = _mean_cpm_at(elo, slow_ms, FARM_SLOW_SEEDS)
		if typical < 0.0 or slow < 0.0:
			return
		assert_lte(slow, typical - FARM_SLOW_MARGIN,
				"Farm %s: bot de %d ms fez %.2f CS/min, o tipico (%d ms) %.2f; precisa de %.1f a menos" % [
				elo, int(slow_ms), slow, int(TYPICAL_REACTION_MS[elo]), typical, FARM_SLOW_MARGIN])


func test_d036_limiares_conferem_com_elo_score() -> void:
	var s: GDScript = need_script(ELO_SCORE)
	if s == null:
		return
	var cm: Dictionary = s.get_script_constant_map()
	if not cm.has("CS_THRESHOLDS"):
		fail_test("EloScore.CS_THRESHOLDS sumiu")
		return
	var t: PackedFloat64Array = cm["CS_THRESHOLDS"]
	assert_eq(t.size(), D036_THRESHOLDS.size())
	for i: int in mini(t.size(), D036_THRESHOLDS.size()):
		assert_almost_eq(t[i], D036_THRESHOLDS[i], 0.0001)


# --- orcamento total (roda por ultimo: GUT segue a ordem do arquivo) ---------------

func test_zz_suite_inteira_dentro_do_orcamento() -> void:
	var total: float = float(_wall_usec) / 1_000_000.0
	gut.p("balanceamento: %d partidas simuladas em %.1f s reais" % [_runs, total])
	if _runs == 0:
		fail_test("contrato: nenhuma partida simulada (runner ausente)")
		return
	var k: Dictionary = _cost.get("kiting", {"runs": 0, "usec": 0, "max_usec": 0})
	var f: Dictionary = _cost.get("farm", {"runs": 0, "usec": 0, "max_usec": 0})
	gut.p("  kiting: %d partidas, %.1f s (media %.2f s, pior %.2f s)" % [int(k["runs"]),
			float(k["usec"]) / 1e6, float(k["usec"]) / 1e6 / maxf(float(k["runs"]), 1.0), float(k["max_usec"]) / 1e6])
	gut.p("  farm:   %d partidas, %.1f s (media %.2f s, pior %.2f s)" % [int(f["runs"]),
			float(f["usec"]) / 1e6, float(f["usec"]) / 1e6 / maxf(float(f["runs"]), 1.0), float(f["max_usec"]) / 1e6])
	if int(k["runs"]) > 0:
		assert_lt(float(k["usec"]) / 1e6 / float(k["runs"]), KITING_MEAN_WALL_SECONDS_MAX,
				"media por partida de Kiting acima do orcamento")
	assert_lte(int(f["runs"]), FARM_RUNS_MAX,
			"a suite rodou %d partidas de Farm (limite %d): cada uma custa ~8 s" % [int(f["runs"]), FARM_RUNS_MAX])
	assert_lt(float(f["max_usec"]) / 1e6, FARM_MATCH_WALL_SECONDS_MAX,
			"a partida de Farm mais lenta levou %.2f s (limite %.0f s)" % [float(f["max_usec"]) / 1e6, FARM_MATCH_WALL_SECONDS_MAX])
	assert_lt(total, SUITE_WALL_SECONDS_MAX, "a suite de balanceamento levou %.1f s (limite %.0f s)" % [
			total, SUITE_WALL_SECONDS_MAX])
