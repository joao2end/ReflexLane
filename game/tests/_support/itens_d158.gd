extends RefCounted
## D-158 fase 3: apoio dos testes dos itens passivos com raridade, do ouro da partida e dos baus
## (nao e teste). Contrato: tests/CONTRATO_progressao_d158_f3.md.

const PARAMS: String = "res://data/itens_partida.tres"
const PARAMS_SCRIPT: String = "res://src/core/loot_params.gd"
const ITEM_SCRIPT: String = "res://src/core/passive_item_def.gd"
const LOOT_SCRIPT: String = "res://src/modes/kiting/kiting_loot.gd"
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const LOG_CAT: String = "loot"

const RARITIES: PackedStringArray = ["comum", "incomum", "raro", "lendario"]
const RARITY_NAMES: Dictionary = {"comum": "Comum", "incomum": "Incomum", "raro": "Raro", "lendario": "Lendário"}

## Atributos validos dos efeitos (contrato §2). Os "inteiros" contam unidades (cargas, saltos, tiros).
const STATS: PackedStringArray = ["dano", "velocidade", "ataque", "recarga", "vida", "cura_abate", "coleta", "ouro",
	"critico", "dano_critico", "sorte", "experiencia", "escudo_nivel", "escudo_fase", "ricochete", "esquiva",
	"segunda_chance", "tiro_extra"]
const INT_STATS: PackedStringArray = ["escudo_nivel", "escudo_fase", "ricochete", "segunda_chance", "tiro_extra"]

## Os 20 itens, nesta ordem: [id, raridade, {stat: por pilha}, max_stacks, unico, comeca liberado, missao].
## Numeros por pilha e max_stacks sao proposta (os testes travam faixas e regras, nao estes valores),
## exceto ids, raridade, unico, liberado e missao, que sao estruturais.
const ITEMS: Array = [
	["concha_vital", "comum", {"vida": 0.08}, 5, false, true, ""],
	["botas_de_junco", "comum", {"velocidade": 0.04}, 4, false, true, ""],
	["pedra_de_amolar", "comum", {"dano": 0.05}, 5, false, true, ""],
	["seiva_de_salgueiro", "comum", {"cura_abate": 0.02}, 4, false, true, ""],
	["rede_de_pesca", "comum", {"coleta": 0.20}, 5, false, true, ""],
	["bolsa_de_couro", "comum", {"ouro": 0.15}, 5, false, true, ""],
	["olho_de_coral", "incomum", {"critico": 0.05}, 4, false, true, ""],
	["trevo_do_brejo", "incomum", {"sorte": 0.10}, 4, false, true, ""],
	["corda_tensa", "incomum", {"ataque": 0.05}, 3, false, true, ""],
	["bussola_de_cobre", "incomum", {"experiencia": 0.10}, 3, false, true, ""],
	["escama_reativa", "incomum", {"escudo_nivel": 1}, 2, false, false, "sem_dano_10"],
	["ampulheta_de_areia", "incomum", {"recarga": 0.05}, 3, false, false, "misto_fase_5"],
	["seixo_saltitante", "raro", {"ricochete": 1}, 2, false, false, "chefes_10"],
	["lasca_de_vidro_marinho", "raro", {"dano_critico": 0.25}, 3, false, false, "abates_1000"],
	["veu_de_nevoa", "raro", {"esquiva": 0.04}, 3, false, false, "survivor_10min"],
	["casco_de_tartaruga", "raro", {"escudo_fase": 1}, 1, true, false, "vencer_medio"],
	["lagrima_da_lua", "lendario", {"segunda_chance": 1}, 1, true, false, "vencer_dificil"],
	["tridente_partido", "lendario", {"tiro_extra": 1}, 1, true, false, "vencer_expert"],
	["coracao_do_rio", "lendario", {"dano": 0.06, "velocidade": 0.06, "ataque": 0.06}, 1, true, false, "chefes_40"],
	["concha_dourada", "lendario", {"sorte": 0.20, "ouro": 0.30}, 1, true, false, "vencer_traje_mare"],
]

## Tetos combinados com as fases 2 e D-157 (contrato §3).
const MOVE_FACTOR_MAX: float = 1.5      # D-157: velocidade de movimento < 1,5x a base
const ATTACK_FACTOR_MAX: float = 1.5    # D-157: velocidade de ataque <= 1,5x (trava no Player)
const COOLDOWN_FACTOR_MIN: float = 0.6  # D-157: recarga >= 0,6x a base
const DAMAGE_FACTOR_MAX: float = 2.7    # tomo de dano x dano de arma x itens


static func ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Array in ITEMS:
		out.append(str(e[0]))
	return out


static func row(id: String) -> Array:
	for e: Array in ITEMS:
		if str(e[0]) == id:
			return e
	return []


static func starting_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Array in ITEMS:
		if bool(e[5]):
			out.append(str(e[0]))
	return out


static func locked_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Array in ITEMS:
		if not bool(e[5]):
			out.append(str(e[0]))
	return out


static func unique_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Array in ITEMS:
		if bool(e[4]):
			out.append(str(e[0]))
	return out


## Ids dos itens com efeito em `stat` (ordem dos dados).
static func with_stat(stat: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Array in ITEMS:
		if (e[2] as Dictionary).has(stat):
			out.append(str(e[0]))
	return out


## Pesos efetivos da raridade com `luck` (contrato §4): w[i] x (1 + luck)^i, luck < 0 conta 0.
static func weights_for(base: Dictionary, luck: float) -> Array[float]:
	var out: Array[float] = []
	var l: float = maxf(luck, 0.0)
	for i: int in RARITIES.size():
		out.append(float(base.get(RARITIES[i], 0.0)) * pow(1.0 + l, float(i)))
	return out


## O sorteio do contrato §4, refeito aqui: um randf() por sorteio, acumulado de comum para lendario,
## so as raridades >= min_rarity.
static func roll(rng: RandomNumberGenerator, base: Dictionary, luck: float, min_rarity: String = "comum") -> String:
	var w: Array[float] = weights_for(base, luck)
	var start: int = maxi(RARITIES.find(min_rarity), 0)
	var total: float = 0.0
	for i: int in range(start, RARITIES.size()):
		total += w[i]
	var r: float = rng.randf() * total
	for i: int in range(start, RARITIES.size()):
		r -= w[i]
		if r < 0.0:
			return RARITIES[i]
	return RARITIES[RARITIES.size() - 1]


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Cores que um CanvasItem desenha (ColorRect, Label, Panel/PanelContainer com StyleBoxFlat, modulate).
static func drawn_colors(root: Node) -> Array[Color]:
	var out: Array[Color] = []
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "CanvasItem", true, false))
	for n: Node in nodes:
		var ci: CanvasItem = n as CanvasItem
		if ci == null:
			continue
		if ci is ColorRect:
			out.append((ci as ColorRect).color)
		if ci is TextureRect:
			out.append((ci as TextureRect).self_modulate)
			out.append((ci as TextureRect).modulate)
		if ci is Label:
			out.append((ci as Label).get_theme_color(&"font_color"))
		if ci is Control:
			for sb_name: StringName in [&"panel", &"normal"]:
				var c: Control = ci as Control
				if c.has_theme_stylebox(sb_name):
					var sb: StyleBoxFlat = c.get_theme_stylebox(sb_name) as StyleBoxFlat
					if sb != null:
						out.append(sb.bg_color)
						if sb.border_width_left + sb.border_width_top + sb.border_width_right + sb.border_width_bottom > 0:
							out.append(sb.border_color)
	return out
