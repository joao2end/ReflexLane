extends "res://tests/_support/contract_test.gd"
## D-116 etapa D: apoio do balanceamento por bots de cada combinacao armadura + arma
## (tests/CONTRATO_arsenal_d116.md, secao "Balanceamento"). Nao e teste (nao comeca com test_).
## Regras por combinacao (Misto, mesma tabela de reacao/precisao do CONTRATO_balanceamento.md):
##   possivel: em cada elo de ELOS, o bot tipico daquele elo vence pelo menos 1 de 3 sementes;
##   nao trivial: somando os 3 elos, o bot tipico nao vence as 9; e o bot tipico de Ferro/Ouro
##     nao vence as 3 dois elos acima;
##   o bot perfeito vence o Desafiante (semente 1).
## O bot e o mesmo de sempre (nao sabe elo, submodo nem montagem).

const RUNNER: String = "res://src/sim/balance_runner.gd"
const ARSENAL: String = "res://data/arsenal.tres"
const TYPICAL_REACTION_MS: Dictionary = {
	"ferro": 450.0, "bronze": 400.0, "prata": 350.0, "ouro": 300.0, "platina": 260.0,
	"esmeralda": 230.0, "diamante": 200.0, "mestre": 180.0, "grao_mestre": 160.0,
	"desafiante": 140.0,
}
const TYPICAL_ACCURACY: float = 0.9
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
const ELOS: PackedStringArray = ["ferro", "ouro", "desafiante"]
const HARDER_FROM: PackedStringArray = ["ferro", "ouro"]
const HARDER_STEPS: int = 2
const SEEDS: int = 3
const FIRST_SEED: int = 1
const WEAPON_IDS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const KEYS: PackedStringArray = ["won", "phase", "restarts", "hits", "seconds", "steps", "submode", "armor", "weapon"]
## ~115 partidas por arquivo a ~1,8 s, com folga.
const FILE_WALL_SECONDS_MAX: float = 400.0

var _wall_usec: int = 0


func _runner() -> Object:
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return null
	var r: Object = s.new()
	if not need_method(r, "run_kiting_loadout"):
		return null
	return r


## Uma partida do Misto com a armadura e a arma dadas.
func run_combo(armor_id: String, weapon_id: String, elo: String, reaction_ms: float, accuracy: float,
		seed: int) -> Dictionary:
	var r: Object = _runner()
	if r == null:
		return {}
	var t0: int = Time.get_ticks_usec()
	var res: Variant = r.call(&"run_kiting_loadout", self, elo, reaction_ms, accuracy, seed, "misto", armor_id, weapon_id)
	_wall_usec += Time.get_ticks_usec() - t0
	if not (res is Dictionary):
		fail_test("contrato: run_kiting_loadout devolve Dictionary")
		return {}
	var d: Dictionary = res
	for k: String in KEYS:
		if not d.has(k):
			fail_test("contrato: resultado de run_kiting_loadout sem '%s' (%s)" % [k, d])
			return {}
	assert_eq(str(d["armor"]), armor_id, "o runner jogou com a armadura pedida")
	assert_eq(str(d["weapon"]), weapon_id, "o runner jogou com a arma pedida")
	return d


func wins(armor_id: String, weapon_id: String, played: String, bot_elo: String) -> int:
	var n: int = 0
	for i: int in SEEDS:
		var d: Dictionary = run_combo(armor_id, weapon_id, played, TYPICAL_REACTION_MS[bot_elo], TYPICAL_ACCURACY,
			FIRST_SEED + i)
		if d.is_empty():
			return -1
		if bool(d["won"]):
			n += 1
	return n


func check_armor(armor_id: String) -> void:
	if not ResourceLoader.exists(ARSENAL):
		fail_test("contrato D-116: falta %s" % ARSENAL)
		return
	var t0: int = Time.get_ticks_usec()
	var report: PackedStringArray = []
	for w: String in WEAPON_IDS:
		var total: int = 0
		var line: String = "%s + %s:" % [armor_id, w]
		for elo: String in ELOS:
			var n: int = wins(armor_id, w, elo, elo)
			if n < 0:
				return
			total += n
			line += " %s %d/3" % [elo, n]
			assert_gte(n, 1, "D-116 possivel: %s + %s, bot tipico de %s vence o proprio elo em >= 1 de 3" % [armor_id, w, elo])
		assert_lte(total, SEEDS * ELOS.size() - 1,
			"D-116 nao trivial: %s + %s, bot tipico nao vence as %d partidas" % [armor_id, w, SEEDS * ELOS.size()])
		for elo: String in HARDER_FROM:
			var harder: String = Rules.ELOS[Rules.ELOS.find(elo) + HARDER_STEPS]
			var h: int = wins(armor_id, w, harder, elo)
			if h < 0:
				return
			line += " | %s em %s %d/3" % [elo, harder, h]
			assert_lte(h, SEEDS - 1, "D-116 nao trivial: %s + %s, bot de %s nao vence as 3 em %s" % [armor_id, w, elo, harder])
		var perfect: Dictionary = run_combo(armor_id, w, "desafiante", PERFECT_REACTION_MS, PERFECT_ACCURACY, FIRST_SEED)
		if perfect.is_empty():
			return
		assert_true(bool(perfect["won"]), "D-116 possivel: %s + %s, bot perfeito vence o Desafiante" % [armor_id, w])
		report.append(line)
	gut.p("\n".join(report))
	var secs: float = float(Time.get_ticks_usec() - t0) / 1.0e6
	assert_lt(secs, FILE_WALL_SECONDS_MAX, "%s: balanceamento do arsenal em %.0f s (teto %.0f s)" % [armor_id, secs, FILE_WALL_SECONDS_MAX])
