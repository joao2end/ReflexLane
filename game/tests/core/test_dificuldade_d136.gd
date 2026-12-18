extends "res://tests/_support/contract_test.gd"
## D-136: dificuldade por nivel (Facil, Medio, Dificil, Expert) no lugar dos elos.
## Dados (game/data/dificuldades.tres), API de Difficulty/KitingSubmodes, mapeamento dos 10
## elos antigos e "numeros identicos" aos elos de origem (fixture dourada em
## tests/_support/niveis_d136.gd). Contrato: tests/CONTRATO_dificuldade_d136.md.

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
## Campos do Melee (Dificil e Expert) liberados para reajuste de balanceamento.
const MELEE_RETUNABLE: PackedStringArray = ["enemy_move_speed", "enemy_attack_windup", "enemy_attack_cooldown"]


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


# --- numeros identicos aos elos de origem --------------------------------------

func test_numeros_dos_niveis_iguais_aos_da_fixture_dourada() -> void:
	var s: GDScript = _diff()
	if s == null:
		return
	for level: String in LEVELS:
		var p: Object = s.call(&"level_params", level) as Object
		assert_not_null(p, "level_params(%s)" % level)
		if p == null:
			return
		var gold: Dictionary = GOLD.BASE[level]
		for field: String in gold:
			if not need_prop(p, field):
				return
			var want: Variant = gold[field]
			if want is bool:
				assert_eq(bool(p.get(field)), want, "%s.%s" % [level, field])
			else:
				assert_almost_eq(float(p.get(field)), float(want), EPS, "%s.%s (numeros identicos ao elo %s)" % [
					level, field, GOLD.SOURCE_ROW[level]])


func test_nivel_igual_a_linha_de_calibracao_em_todos_os_campos() -> void:
	var s: GDScript = _diff()
	if s == null:
		return
	for level: String in LEVELS:
		var lp: Object = s.call(&"level_params", level) as Object
		var ep: Object = s.call(&"params", GOLD.SOURCE_ROW[level]) as Object
		assert_not_null(ep, "Difficulty.params(%s) continua existindo (linhas de calibracao)" % GOLD.SOURCE_ROW[level])
		if lp == null or ep == null:
			return
		for prop: Dictionary in ep.get_property_list():
			if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
				continue
			var name: String = str(prop["name"])
			if name == "elo" or name == "level":
				continue
			assert_eq(lp.get(name), ep.get(name), "%s.%s = %s.%s" % [level, name, GOLD.SOURCE_ROW[level], name])


func test_marcadores_de_alcance_so_somem_no_expert() -> void:
	var s: GDScript = _diff()
	if s == null:
		return
	for level: String in ["facil", "medio", "dificil"]:
		assert_true(bool((s.call(&"level_params", level) as Object).get("show_range_markers")), "D-011: %s mostra os marcadores" % level)
	assert_false(bool((s.call(&"level_params", "expert") as Object).get("show_range_markers")), "D-011: Expert esconde os marcadores")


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


func test_numeros_do_chefe_por_nivel_vem_dos_dados() -> void:
	# D-134: os multiplicadores do chefe seguem os do elo de origem (ja balanceados).
	var s: GDScript = _diff()
	if s == null:
		return
	for level: String in LEVELS:
		var p: Object = s.call(&"level_params", level) as Object
		if p == null:
			return
		for f: String in ["boss_hp_mult", "boss_speed_mult", "boss_windup_mult"]:
			assert_almost_eq(float(p.get(f)), float(GOLD.BASE[level][f]), EPS, "%s.%s" % [level, f])


# --- submodos (multiplicadores por nivel) ---------------------------------------

func test_submodos_aplicam_os_multiplicadores_do_elo_de_origem() -> void:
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
		for field: String in GOLD.BASE[level]:
			if GOLD.BASE[level][field] is bool:
				continue
			assert_almost_eq(float(misto.get(field)), float(GOLD.BASE[level][field]), EPS, "misto %s.%s = nivel puro" % [level, field])
		for submode: String in ["range", "melee"]:
			var p: Object = sm.call(&"level_params", level, submode) as Object
			assert_not_null(p, "level_params(%s, %s)" % [level, submode])
			if p == null:
				return
			var mult: Dictionary = GOLD.SUBMODE_MULT[submode]
			for field: String in mult:
				# Manager (D-136): no Melee, Dificil e Expert podem ser reajustados (so a ordem e testada abaixo).
				if submode == "melee" and MELEE_RETUNABLE.has(field) and (level == "dificil" or level == "expert"):
					continue
				var base: float = float(misto.get(field))
				assert_almost_eq(float(p.get(field)), base * float(mult[field][level]), maxf(base, 1.0) * 0.0005,
					"%s %s.%s = nivel x multiplicador do elo de origem" % [submode, level, field])
	# Melee: Expert nunca mais facil que Dificil (velocidade do inimigo >=, windup <=).
	var md: Object = sm.call(&"level_params", "dificil", "melee") as Object
	var me: Object = sm.call(&"level_params", "expert", "melee") as Object
	if md != null and me != null:
		assert_gte(float(me.get("enemy_move_speed")), float(md.get("enemy_move_speed")), "Melee: velocidade do inimigo Expert >= Dificil")
		assert_lte(float(me.get("enemy_attack_windup")), float(md.get("enemy_attack_windup")), "Melee: windup Expert <= Dificil")
	assert_null(sm.call(&"level_params", "bronze", "range"), "nome de elo nao e nivel")
	assert_null(sm.call(&"level_params", "lendario", "misto"))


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
