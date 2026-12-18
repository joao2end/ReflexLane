extends "res://tests/_support/contract_test.gd"
## D-136: dificuldade por nivel (Facil, Medio, Dificil, Expert) no lugar dos elos.
## Dados (game/data/dificuldades.tres), API de Difficulty/KitingSubmodes, mapeamento dos 10
## elos antigos, ordem entre niveis e limites sensatos (referencia em
## tests/_support/niveis_d136.gd). Contrato: tests/CONTRATO_dificuldade_d136.md.
## D-147 ampliada (2026-12-18): nenhum nivel e mais travado em valores exatos. Valem invariantes
## de ordem entre niveis consecutivos por submodo, limites sensatos (0,5x a 2x a referencia da
## fixture) e as travas estruturais (ids, nomes, source_elo, campos, Misto = nivel puro).

const GOLD := preload("res://tests/_support/niveis_d136.gd")
const DIFFICULTY: String = "res://src/core/difficulty.gd"
const LEVELS_RES: String = "res://data/dificuldades.tres"
const LEVEL_SCRIPT: String = "res://src/core/difficulty_level.gd"
const LEVELS_SCRIPT: String = "res://src/core/difficulty_levels.gd"
const SUBMODES: String = "res://src/core/kiting_submodes.gd"

const LEVELS: PackedStringArray = ["facil", "medio", "dificil", "expert"]
const NAMES: Dictionary = {"facil": "Fácil", "medio": "Médio", "dificil": "Difícil", "expert": "Expert"}
## Mapeamento dos 10 elos antigos (ids de Rules.ELOS) para o nivel equivalente (D-136).
const ELO_TO_LEVEL: Dictionary = {
	"ferro": "facil", "bronze": "facil", "prata": "facil",
	"ouro": "medio", "platina": "medio",
	"esmeralda": "dificil", "diamante": "dificil", "mestre": "dificil",
	"grao_mestre": "expert", "desafiante": "expert",
}
const EPS: float = 0.0001
const SUBMODES_ALL: PackedStringArray = ["misto", "range", "melee"]
## Ordem dos niveis (D-147 ampliada): sentido em que cada campo fica mais dificil subindo de nivel
## (+1 = maior e mais dificil, -1 = menor e mais dificil). O nivel acima nunca e mais facil em
## nenhum destes campos, em todo submodo.
const HARDER_DIRECTION: Dictionary = {
	"player_max_hp": -1, "player_attack_damage": -1, "player_attack_range": -1,
	"enemy_max_hp": 1, "enemy_attack_damage": 1, "enemy_move_speed": 1,
	"enemy_attack_cooldown": -1, "enemy_attack_windup": -1,
	"ranged_attack_cooldown": -1, "ranged_windup": -1,
	"goo_attack_cooldown": -1, "goo_windup": -1,
	"stun_attack_cooldown": -1, "stun_windup": -1,
	"boss_hp_mult": 1, "boss_speed_mult": 1, "boss_windup_mult": -1,
}
## Campos centrais: o nivel acima e estritamente mais dificil em pelo menos um deles.
const CENTRAL: PackedStringArray = ["player_max_hp", "player_attack_damage", "enemy_max_hp",
	"enemy_attack_damage", "enemy_move_speed", "enemy_attack_cooldown"]
## Excecoes conhecidas a ordem nos dados de hoje (c4e255a), "submodo|campo|nivel de cima".
## Relatadas ao gerente; o reajuste deve corrigi-las e tira-las daqui (so o testador mexe).
##   Range ranged_attack_cooldown: Facil 2,646 < Medio 2,665.
##   Range goo/stun_attack_cooldown: Expert 1,80/2,10 > Dificil 1,358/1,533 (multiplicador 0,6 vs 0,35).
##   Melee enemy_attack_windup: Dificil 0,359 > Medio 0,246 (multiplicador 1,4379 vs 0,9825).
const ORDER_EXCEPTIONS: PackedStringArray = [
	"range|ranged_attack_cooldown|medio",
	"range|goo_attack_cooldown|expert",
	"range|stun_attack_cooldown|expert",
	"melee|enemy_attack_windup|dificil",
]
## Limites sensatos: cada numero fica entre estes multiplos da referencia do mesmo nivel e submodo
## (tests/_support/niveis_d136.gd).
const SANE_RATIO_MIN: float = 0.5
const SANE_RATIO_MAX: float = 2.0


func _diff() -> GDScript:
	var s: GDScript = need_script(DIFFICULTY)
	if s == null:
		return null
	for m: String in ["levels", "has_level", "level_name", "level_params", "source_elo", "level_of_elo", "level_index"]:
		var found: bool = false
		for d: Dictionary in s.get_script_method_list():
			if str(d.get("name", "")) == m:
				found = true
		if not found:
			fail_test("contrato: Difficulty.%s() (static)" % m)
			return null
	return s


# --- dados -------------------------------------------------------------------

func test_dados_dos_niveis_vivem_em_dificuldades_tres() -> void:
	assert_true(ResourceLoader.exists(LEVEL_SCRIPT), "contrato: falta %s (class DifficultyLevel)" % LEVEL_SCRIPT)
	assert_true(ResourceLoader.exists(LEVELS_SCRIPT), "contrato: falta %s (class DifficultyLevels)" % LEVELS_SCRIPT)
	if not ResourceLoader.exists(LEVELS_RES):
		fail_test("contrato: falta %s (dados, nao numeros soltos)" % LEVELS_RES)
		return
	var table: Resource = load(LEVELS_RES) as Resource
	assert_not_null(table, "%s carrega como Resource" % LEVELS_RES)
	if table == null or not need_prop(table, "entries"):
		return
	var entries: Array = table.get("entries") as Array
	assert_eq(entries.size(), 4, "4 niveis")
	for i: int in mini(entries.size(), 4):
		var e: Resource = entries[i] as Resource
		for prop: String in ["id", "display_name", "source_elo"]:
			need_prop(e, prop)
		assert_eq(str(e.get("id")), LEVELS[i], "ordem: facil, medio, dificil, expert")
		assert_eq(str(e.get("display_name")), str(NAMES[LEVELS[i]]), "nome na tela de %s" % LEVELS[i])
		assert_eq(str(e.get("source_elo")), str(GOLD.SOURCE_ROW[LEVELS[i]]),
			"%s usa a linha de calibracao %s (D-136)" % [LEVELS[i], GOLD.SOURCE_ROW[LEVELS[i]]])


func test_api_lista_os_niveis_em_ordem() -> void:
	var s: GDScript = _diff()
	if s == null:
		return
	assert_eq(s.call(&"levels"), LEVELS, "Difficulty.levels() = [facil, medio, dificil, expert]")
	assert_eq(str(s.get_script_constant_map().get("DEFAULT_LEVEL", "")), "facil", "Difficulty.DEFAULT_LEVEL = facil")
	for i: int in LEVELS.size():
		assert_true(bool(s.call(&"has_level", LEVELS[i])), "has_level(%s)" % LEVELS[i])
		assert_eq(int(s.call(&"level_index", LEVELS[i])), i, "level_index(%s)" % LEVELS[i])
		assert_eq(str(s.call(&"level_name", LEVELS[i])), str(NAMES[LEVELS[i]]), "level_name(%s)" % LEVELS[i])
		assert_eq(str(s.call(&"source_elo", LEVELS[i])), str(GOLD.SOURCE_ROW[LEVELS[i]]))
	for bad: String in ["", "lendario", "bronze", "Fácil", "FACIL", "desafiante"]:
		assert_false(bool(s.call(&"has_level", bad)), "'%s' nao e um nivel (nomes de elo nao valem)" % bad)
		assert_eq(int(s.call(&"level_index", bad)), -1, "level_index('%s') = -1" % bad)
		assert_eq(str(s.call(&"level_name", bad)), "", "level_name('%s') = ''" % bad)
		assert_null(s.call(&"level_params", bad), "level_params('%s') = null" % bad)


# --- estrutura: campos e linhas de calibracao (os valores sao reajustaveis, D-147) --------

func test_niveis_tem_todos_os_campos_da_referencia() -> void:
	var s: GDScript = _diff()
	if s == null:
		return
	for level: String in LEVELS:
		var p: Object = s.call(&"level_params", level) as Object
		assert_not_null(p, "level_params(%s)" % level)
		if p == null:
			return
		for field: String in GOLD.BASE[level]:
			if not need_prop(p, field):
				return
		# As linhas de calibracao continuam existindo (Difficulty.params(elo de origem)).
		assert_not_null(s.call(&"params", GOLD.SOURCE_ROW[level]),
			"Difficulty.params(%s) continua existindo (linhas de calibracao)" % GOLD.SOURCE_ROW[level])


func test_marcadores_de_alcance_so_somem_no_expert() -> void:
	var sm: GDScript = need_script(SUBMODES)
	if sm == null:
		return
	for submode: String in SUBMODES_ALL:
		for level: String in ["facil", "medio", "dificil"]:
			var p: Object = sm.call(&"level_params", level, submode) as Object
			if p == null:
				fail_test("level_params(%s, %s)" % [level, submode])
				return
			assert_true(bool(p.get("show_range_markers")), "D-011: %s (%s) mostra os marcadores" % [level, submode])
		var e: Object = sm.call(&"level_params", "expert", submode) as Object
		if e != null:
			assert_false(bool(e.get("show_range_markers")), "D-011: Expert (%s) esconde os marcadores" % submode)


func test_inimigos_nunca_ficam_mais_fracos_subindo_de_nivel() -> void:
	var s: GDScript = _diff()
	if s == null:
		return
	for prop: String in ["enemy_attack_damage", "enemy_move_speed", "enemy_max_hp"]:
		var prev: float = -1.0
		for level: String in LEVELS:
			var v: float = float((s.call(&"level_params", level) as Object).get(prop))
			assert_gte(v, prev, "%s caiu em %s" % [prop, level])
			prev = v
	var prev_cd: float = INF
	for level: String in LEVELS:
		var cd: float = float((s.call(&"level_params", level) as Object).get("enemy_attack_cooldown"))
		assert_lte(cd, prev_cd, "inimigo ataca mais devagar em %s" % level)
		prev_cd = cd


# --- submodos --------------------------------------------------------------------------

func test_submodos_misto_e_o_nivel_puro() -> void:
	var sm: GDScript = need_script(SUBMODES)
	if sm == null:
		return
	var has: bool = false
	for d: Dictionary in sm.get_script_method_list():
		if str(d.get("name", "")) == "level_params":
			has = true
	assert_true(has, "contrato: KitingSubmodes.level_params(level, submode) (static)")
	if not has:
		return
	for level: String in LEVELS:
		var misto: Object = sm.call(&"level_params", level, "misto") as Object
		assert_not_null(misto, "level_params(%s, misto)" % level)
		if misto == null:
			return
		var pure: Object = load(DIFFICULTY).call(&"level_params", level) as Object
		for field: String in GOLD.BASE[level]:
			if GOLD.BASE[level][field] is bool:
				continue
			if pure != null:
				assert_almost_eq(float(misto.get(field)), float(pure.get(field)), EPS, "misto %s.%s = nivel puro" % [level, field])
		for submode: String in ["range", "melee"]:
			assert_not_null(sm.call(&"level_params", level, submode), "level_params(%s, %s)" % [level, submode])
	assert_null(sm.call(&"level_params", "bronze", "range"), "nome de elo nao e nivel")
	assert_null(sm.call(&"level_params", "lendario", "misto"))


# --- D-147 ampliada: todos os niveis reajustaveis, sempre na ordem -----------------------

## Valor de referencia (fixture) de `field` em `level` no `submode`: nivel x multiplicador.
func _ref(level: String, submode: String, field: String) -> float:
	var v: float = float(GOLD.BASE[level][field])
	if GOLD.SUBMODE_MULT.has(submode) and (GOLD.SUBMODE_MULT[submode] as Dictionary).has(field):
		v *= float(GOLD.SUBMODE_MULT[submode][field][level])
	return v


func test_nivel_acima_nunca_mais_facil_em_todo_submodo() -> void:
	var sm: GDScript = need_script(SUBMODES)
	if sm == null:
		return
	for submode: String in SUBMODES_ALL:
		for i: int in range(1, LEVELS.size()):
			var lo_id: String = LEVELS[i - 1]
			var hi_id: String = LEVELS[i]
			var lo: Object = sm.call(&"level_params", lo_id, submode) as Object
			var hi: Object = sm.call(&"level_params", hi_id, submode) as Object
			if lo == null or hi == null:
				fail_test("level_params(%s|%s, %s)" % [lo_id, hi_id, submode])
				return
			var strictly_harder: bool = false
			for f: String in HARDER_DIRECTION:
				if not need_prop(lo, f) or not need_prop(hi, f):
					return
				var a: float = float(lo.get(f))
				var b: float = float(hi.get(f))
				var dir: int = int(HARDER_DIRECTION[f])
				if CENTRAL.has(f) and ((dir > 0 and b > a + EPS) or (dir < 0 and b < a - EPS)):
					strictly_harder = true
				if ORDER_EXCEPTIONS.has("%s|%s|%s" % [submode, f, hi_id]):
					continue
				if dir > 0:
					assert_gte(b, a - EPS, "%s: %s.%s = %.4f menor que %s (%.4f): nivel acima mais facil" % [
						submode, hi_id, f, b, lo_id, a])
				else:
					assert_lte(b, a + EPS, "%s: %s.%s = %.4f maior que %s (%.4f): nivel acima mais facil" % [
						submode, hi_id, f, b, lo_id, a])
			assert_true(strictly_harder, "%s: %s estritamente mais dificil que %s em pelo menos um de %s" % [
				submode, hi_id, lo_id, ", ".join(CENTRAL)])


func test_niveis_escapaveis_e_com_numeros_sensatos() -> void:
	var sm: GDScript = need_script(SUBMODES)
	if sm == null:
		return
	for submode: String in SUBMODES_ALL:
		for level: String in LEVELS:
			var p: Object = sm.call(&"level_params", level, submode) as Object
			if p == null:
				fail_test("level_params(%s, %s)" % [level, submode])
				return
			# D-055: sempre escapavel, o inimigo corpo a corpo e mais lento que a heroina.
			assert_lt(float(p.get("enemy_move_speed")), float(p.get("player_move_speed")),
				"D-055 %s: no %s o inimigo e mais lento que a heroina" % [submode, level])
			# Limites sensatos: > 0 e entre 0,5x e 2x a referencia do mesmo nivel e submodo.
			for f: String in GOLD.BASE[level]:
				if GOLD.BASE[level][f] is bool:
					continue
				if not need_prop(p, f):
					return
				var v: float = float(p.get(f))
				var ref: float = _ref(level, submode, f)
				assert_gt(v, 0.0, "%s: %s.%s > 0" % [submode, level, f])
				if ref > 0.0:
					assert_between(v / ref, SANE_RATIO_MIN, SANE_RATIO_MAX,
						"%s: %s.%s = %.3f fora de [%.1f; %.1f] x referencia (%.3f)" % [
							submode, level, f, v, SANE_RATIO_MIN, SANE_RATIO_MAX, ref])


# --- mapeamento dos elos antigos -------------------------------------------------

func test_mapeamento_dos_10_elos_antigos_para_o_nivel() -> void:
	var s: GDScript = _diff()
	if s == null:
		return
	assert_eq(ELO_TO_LEVEL.size(), Rules.ELOS.size(), "pre-condicao: a tabela do teste cobre todos os elos")
	for elo: String in Rules.ELOS:
		assert_true(ELO_TO_LEVEL.has(elo), "pre-condicao: %s" % elo)
		assert_eq(str(s.call(&"level_of_elo", elo)), str(ELO_TO_LEVEL[elo]), "elo antigo %s -> nivel" % elo)
	assert_eq(str(s.call(&"level_of_elo", "lendario")), "", "elo desconhecido -> ''")
	assert_eq(str(s.call(&"level_of_elo", "")), "", "vazio -> ''")
	# O nivel de cada elo nunca fica abaixo do nivel do elo anterior (a escada antiga e preservada).
	var prev: int = 0
	for elo: String in Rules.ELOS:
		var i: int = int(s.call(&"level_index", str(s.call(&"level_of_elo", elo))))
		assert_gte(i, prev, "mapeamento monotono em %s" % elo)
		prev = i
	# Os quatro elos de origem caem no proprio nivel.
	for level: String in LEVELS:
		assert_eq(str(s.call(&"level_of_elo", str(GOLD.SOURCE_ROW[level]))), level, "a linha de origem de %s cai em %s" % [level, level])


# --- Survivor (D-096): independe do nivel, base = Medio (antes: ouro) -----------------

func test_survivor_usa_o_nivel_medio_como_base() -> void:
	var s: GDScript = need_script("res://src/core/survivor_params.gd")
	if s == null:
		return
	var res: Resource = load("res://data/survivor.tres") as Resource
	assert_not_null(res)
	if res == null:
		return
	if need_prop(res, "base_level"):
		assert_eq(str(res.get("base_level")), "medio", "D-136: Survivor usa os numeros do Medio (era ouro)")
	assert_false("base_elo" in res, "D-136: a propriedade base_elo sumiu (virou base_level)")
