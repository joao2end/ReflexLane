extends "res://tests/_support/arsenal.gd"
## D-158 fase 1: apoio dos testes da meta-progressao (Perolas, 30 missoes, loja, espacos de arma).
## Contrato: tests/CONTRATO_progressao_d158_f1.md. Nao e teste (nao comeca com test_).
## Herda de arsenal.gd (save temporario por teste, arsenal, modo com inimigos do scenario_setup).

const PROGRESSION: String = "res://data/progressao.tres"
const PROGRESSION_SCRIPT: String = "res://src/core/progression.gd"
const SHOP_ITEM_SCRIPT: String = "res://src/core/shop_item_def.gd"
const SHOP_SCENE: String = "res://src/ui/loja.tscn"

const CURRENCY: String = "Pérolas"
const LOCKED: String = "travada"
const AVAILABLE: String = "liberada"
const OWNED: String = "comprada"
## D-164: a armadura nao se compra; a missao a conquista (estado "conquistada", nunca "liberada"/"comprada").
const CONQUERED: String = "conquistada"

## Pecas da loja, nesta ordem: as 6 armas que nao sao padrao e os 2 espacos. D-164: as armaduras
## sairam da venda (a missao conquista); ver ARMOR_MISSIONS.
const SHOP_IDS: PackedStringArray = ["arco_longo", "besta_rapida", "canhao_mare", "disco_bumerangue",
	"orbe_ricochete", "lanca_geada", "slot_2", "slot_3"]
## D-164: armaduras que nao sao padrao -> [missao que a conquista, contadores que a completam].
const ARMOR_MISSIONS: Dictionary = {
	"armadura_vento": ["quase_40", {"near_misses": 40}],
	"armadura_pedra": ["survivor_3min", {"survivor_seconds": 180.0}],
	"armadura_relampago": ["abates_300", {"kills": 300}],
}
const SLOT_IDS: PackedStringArray = ["slot_2", "slot_3"]
## Missoes concluidas que liberam o 2o e o 3o espaco.
const SLOT_MISSIONS: Array[int] = [5, 15]

## Categorias das missoes (D-158: abates, chefes, sobreviver sem dano, vencer com cada armadura/arma,
## dificuldade, submodos).
const CATEGORIES: PackedStringArray = ["abates", "chefes", "sem_dano", "armadura", "arma", "dificuldade", "submodos"]
const LEVEL_MULT: Dictionary = {"facil": 0.8, "medio": 1.0, "dificil": 1.3, "expert": 1.6}

## As 20 missoes novas, na ordem, depois das 10 da D-116: [id, stat, alvo, categoria].
## Todas dao Perolas (reward_kind "perolas", reward vazio).
const NEW_MISSIONS: Array = [
	["misto_fase_5", "phase_won_misto", 5.0, "submodos"],
	["chefes_10", "bosses", 10.0, "chefes"],
	["chefes_40", "bosses", 40.0, "chefes"],
	["abates_1000", "kills", 1000.0, "abates"],
	["sem_dano_10", "flawless_phases", 10.0, "sem_dano"],
	["survivor_10min", "survivor_seconds", 600.0, "submodos"],
	["vencer_medio", "won_medio", 1.0, "dificuldade"],
	["vencer_dificil", "won_dificil", 1.0, "dificuldade"],
	["vencer_expert", "won_expert", 1.0, "dificuldade"],
	["vencer_traje_mare", "won_armor_traje_mare", 1.0, "armadura"],
	["vencer_armadura_vento", "won_armor_armadura_vento", 1.0, "armadura"],
	["vencer_armadura_pedra", "won_armor_armadura_pedra", 1.0, "armadura"],
	["vencer_armadura_relampago", "won_armor_armadura_relampago", 1.0, "armadura"],
	["vencer_jato_agua", "won_weapon_jato_agua", 1.0, "arma"],
	["vencer_arco_longo", "won_weapon_arco_longo", 1.0, "arma"],
	["vencer_besta_rapida", "won_weapon_besta_rapida", 1.0, "arma"],
	["vencer_canhao_mare", "won_weapon_canhao_mare", 1.0, "arma"],
	["vencer_disco_bumerangue", "won_weapon_disco_bumerangue", 1.0, "arma"],
	["vencer_orbe_ricochete", "won_weapon_orbe_ricochete", 1.0, "arma"],
	["vencer_lanca_geada", "won_weapon_lanca_geada", 1.0, "arma"],
]
## Categoria das 10 missoes da D-116 (mesma ordem de MISSIONS).
const OLD_CATEGORIES: PackedStringArray = ["abates", "submodos", "sem_dano", "sem_dano", "submodos", "sem_dano",
	"abates", "submodos", "submodos", "submodos"]
## Contadores novos da D-158 (todos de soma).
const NEW_SUM_STATS: PackedStringArray = ["bosses", "won_facil", "won_medio", "won_dificil", "won_expert",
	"won_armor_traje_mare", "won_armor_armadura_vento", "won_armor_armadura_pedra", "won_armor_armadura_relampago",
	"won_weapon_jato_agua", "won_weapon_arco_longo", "won_weapon_besta_rapida", "won_weapon_canhao_mare",
	"won_weapon_disco_bumerangue", "won_weapon_orbe_ricochete", "won_weapon_lanca_geada"]

## Partida media de referencia (D-158): Medio, Misto, 5 min, perdeu no tempo com 3 fases e 3 chefes
## derrubados e 30 abates.
const AVERAGE_MATCH: Dictionary = {"submode": "misto", "level": "medio", "phases_won": 3, "kills": 30,
	"bosses": 3, "seconds": 300.0, "won": false}

const STORE_SHOP_METHODS: PackedStringArray = ["pearls", "add_pearls", "shop_state", "buy", "owned_items",
	"weapon_slots"]
const SHOP_METHODS: PackedStringArray = ["get_pearls", "item_state", "buy", "back"]


# --- dados ------------------------------------------------------------------------

func progression() -> Resource:
	need_script(PROGRESSION_SCRIPT)
	need_script(SHOP_ITEM_SCRIPT)
	if not ResourceLoader.exists(PROGRESSION):
		fail_test("contrato D-158: falta o recurso %s" % PROGRESSION)
		return null
	var p: Resource = load(PROGRESSION)
	if p == null:
		fail_test("contrato D-158: %s nao carregou" % PROGRESSION)
		return null
	for prop: String in ["currency_name", "pearls_per_match", "pearls_per_phase", "pearls_per_kill", "pearls_per_boss",
			"pearls_per_survivor_minute", "pearls_win_bonus", "level_mult", "survivor_mult", "slot_missions", "shop"]:
		if not need_prop(p, prop):
			return null
	for meth: String in ["pearls_for", "get_item"]:
		if not need_method(p, meth):
			return null
	return p


func shop_item(id: String) -> Resource:
	var p: Resource = progression()
	if p == null:
		return null
	var it: Resource = p.call(&"get_item", id) as Resource
	if it == null:
		fail_test("contrato D-158: a loja nao tem a peca '%s'" % id)
		return null
	for prop: String in ["id", "kind", "name", "price", "missions_required"]:
		if not need_prop(it, prop):
			return null
	return it


func price(id: String) -> int:
	var it: Resource = shop_item(id)
	return int(it.get("price")) if it != null else -1


## Perolas da partida media de referencia, pela formula dos dados.
func average_pearls() -> float:
	var p: Resource = progression()
	if p == null:
		return NAN
	return float(p.call(&"pearls_for", AVERAGE_MATCH))


func pearls_for(summary: Dictionary) -> int:
	var p: Resource = progression()
	if p == null:
		return -1
	return int(p.call(&"pearls_for", summary))


# --- store ------------------------------------------------------------------------

func shop_store(path: String) -> Object:
	var st: Object = arsenal_store(path)
	if st == null:
		return null
	for m: String in STORE_SHOP_METHODS:
		if not need_method(st, m):
			return null
	return st


## Save da D-116 (formato 2) com estes contadores: a migracao da D-158 deixa desbloqueado o que as
## missoes ja feitas liberavam e da o 2o espaco de arma. Sobrescreve o arquivo.
func legacy_unlock(path: String, stats: Dictionary) -> void:
	write_raw(path, JSON.stringify({"version": 2, "history": [], "kiting_minutes": 5,
		"missions": {"stats": stats, "done": []}}))


## Estado da peca na loja (shop_state), falhando limpo se o store ainda nao tem o metodo.
func state_of(st: Object, id: String) -> String:
	if st == null or not need_method(st, "shop_state"):
		return "<sem shop_state>"
	return str(st.call(&"shop_state", id))


## Completa a missao pelo contador, poe Perolas e compra a peca liberada por ela. true se comprou.
func earn_and_buy(st: Object, stats: Dictionary, item_id: String) -> bool:
	if st == null or not need_method(st, "add_pearls") or not need_method(st, "buy"):
		return false
	st.call(&"add_mission_stats", stats)
	st.call(&"add_pearls", 100000)
	return bool(st.call(&"buy", item_id))


## Leva o total de missoes concluidas ate `n` (das 10 da D-116, na ordem; depois as novas), uma por
## vez, sem gastar nada. Pode ser chamada de novo com um `n` maior.
func complete_missions(st: Object, n: int) -> void:
	if st == null:
		return
	var list: Array = []
	for mm: Array in MISSIONS:
		list.append([str(mm[0]), str(mm[1]), float(mm[2])])
	for mm: Array in NEW_MISSIONS:
		list.append([str(mm[0]), str(mm[1]), float(mm[2])])
	for e: Array in list:
		if (st.call(&"completed_missions") as Array).size() >= n:
			break
		if bool(st.call(&"is_mission_done", str(e[0]))):
			continue
		var stat: String = str(e[1])
		var need: float = float(e[2])
		if not MAX_STATS.has(stat):
			need -= float(st.call(&"mission_stat", stat))
		st.call(&"add_mission_stats", {stat: need})
	assert_eq((st.call(&"completed_missions") as Array).size(), n, "apoio: %d missoes concluidas" % n)
