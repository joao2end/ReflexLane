extends "res://tests/_support/contract_test.gd"
## D-136: dificuldade por nivel (Facil, Medio, Dificil, Expert) no lugar dos elos.
## Dados (game/data/dificuldades.tres), API de Difficulty/KitingSubmodes, mapeamento dos 10
## elos antigos e "numeros identicos" aos elos de origem (fixture dourada em
## tests/_support/niveis_d136.gd). Contrato: tests/CONTRATO_dificuldade_d136.md.
## D-147: o Facil sai da fixture dourada (reajustavel por submodo); ficam as invariantes de ordem
## (Facil mais facil que o Medio) e limites sensatos. Medio, Dificil e Expert seguem travados.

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
## D-147: os numeros do Facil (nivel e multiplicadores de Range/Melee) podem ser reajustados por
## submodo para fechar a faixa 40-80% com formacoes (D-138). Deixam de ser travados na fixture;
## valem as invariantes abaixo. O Medio, o Dificil e o Expert seguem travados como antes.
const RETUNABLE_LEVEL: String = "facil"
const SUBMODES_ALL: PackedStringArray = ["misto", "range", "melee"]
## Campos em que o Facil nunca fica mais dificil que o Medio, em todo submodo (sentido: +1 = maior e
## mais facil, -1 = menor e mais facil). Os dois de STRICT_EASIER precisam ser estritamente mais faceis.
const EASIER_DIRECTION: Dictionary = {
	"player_max_hp": 1, "player_attack_damage": 1, "player_attack_range": 1,
	"enemy_max_hp": -1, "enemy_attack_damage": -1, "enemy_attack_cooldown": 1,
	"boss_hp_mult": -1, "boss_speed_mult": -1, "boss_windup_mult": 1,
}
const STRICT_EASIER: PackedStringArray = ["player_max_hp", "enemy_attack_damage"]
## Limites sensatos: cada numero do Facil fica entre estes multiplos do mesmo numero no Medio
## (mesmo submodo).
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
		if level == RETUNABLE_LEVEL:
			continue  # D-147: invariantes em test_facil_mais_facil_que_medio_em_todo_submodo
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
		if level == RETUNABLE_LEVEL:
			continue  # D-147: o Facil pode se afastar da linha bronze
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
		if level == RETUNABLE_LEVEL:
			continue  # D-147: chefe do Facil nunca mais forte que o do Medio (invariantes)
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
		var pure: Object = load(DIFFICULTY).call(&"level_params", level) as Object
		for field: String in GOLD.BASE[level]:
			if GOLD.BASE[level][field] is bool:
				continue
			if pure != null:
				assert_almost_eq(float(misto.get(field)), float(pure.get(field)), EPS, "misto %s.%s = nivel puro" % [level, field])
		for submode: String in ["range", "melee"]:
			var p: Object = sm.call(&"level_params", level, submode) as Object
			assert_not_null(p, "level_params(%s, %s)" % [level, submode])
			if p == null:
				return
			if level == RETUNABLE_LEVEL:
				continue  # D-147: multiplicadores do Facil reajustaveis (invariantes abaixo)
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


# --- D-147: Facil reajustavel por submodo, sempre mais facil que o Medio ---------------

func test_facil_mais_facil_que_medio_em_todo_submodo() -> void:
	var sm: GDScript = need_script(SUBMODES)
	if sm == null:
		return
	var fields: PackedStringArray = PackedStringArray()
	for f: String in GOLD.BASE["medio"]:
		if not (GOLD.BASE["medio"][f] is bool):
			fields.append(f)
	for submode: String in GOLD.SUBMODE_MULT:
		for f: String in GOLD.SUBMODE_MULT[submode]:
			if not fields.has(f):
				fields.append(f)
	for submode: String in SUBMODES_ALL:
		var fa: Object = sm.call(&"level_params", RETUNABLE_LEVEL, submode) as Object
		var me: Object = sm.call(&"level_params", "medio", submode) as Object
		assert_not_null(fa, "level_params(facil, %s)" % submode)
		assert_not_null(me, "level_params(medio, %s)" % submode)
		if fa == null or me == null:
			return
		# Ordem dos niveis: o Facil nunca e mais dificil que o Medio nos numeros que definem o nivel.
		for f: String in EASIER_DIRECTION:
			if not need_prop(fa, f):
				return
			var a: float = float(fa.get(f))
			var b: float = float(me.get(f))
			var dir: int = int(EASIER_DIRECTION[f])
			if STRICT_EASIER.has(f):
				if dir > 0:
					assert_gt(a, b, "D-147 %s: Facil.%s estritamente mais facil que Medio" % [submode, f])
				else:
					assert_lt(a, b, "D-147 %s: Facil.%s estritamente mais facil que Medio" % [submode, f])
			elif dir > 0:
				assert_gte(a, b - EPS, "D-147 %s: Facil.%s nao mais dificil que Medio" % [submode, f])
			else:
				assert_lte(a, b + EPS, "D-147 %s: Facil.%s nao mais dificil que Medio" % [submode, f])
		# D-055: sempre escapavel, a heroina anda mais rapido que o inimigo.
		assert_lt(float(fa.get("enemy_move_speed")), float(fa.get("player_move_speed")),
			"D-147 %s: no Facil o inimigo e mais lento que a heroina" % submode)
		assert_true(bool(fa.get("show_range_markers")), "D-011: Facil (%s) mostra os marcadores" % submode)
		# Limites sensatos: cada numero > 0 e entre 0,5x e 2x o mesmo numero do Medio.
		for f: String in fields:
			if not need_prop(fa, f):
				return
			var v: float = float(fa.get(f))
			var ref: float = float(me.get(f))
			assert_gt(v, 0.0, "D-147 %s: Facil.%s > 0" % [submode, f])
			if ref > 0.0:
				assert_between(v / ref, SANE_RATIO_MIN, SANE_RATIO_MAX,
					"D-147 %s: Facil.%s = %.3f fora de [%.1f; %.1f] x Medio (%.3f)" % [
						submode, f, v, SANE_RATIO_MIN, SANE_RATIO_MAX, ref])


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
