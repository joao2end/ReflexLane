extends RefCounted
## D-161: apoio dos testes dos eventos da partida (nao e teste). Contrato: tests/CONTRATO_eventos_d161.md.

const PARAMS: String = "res://data/eventos.tres"
const PARAMS_SCRIPT: String = "res://src/core/map_events_params.gd"
const DEF_SCRIPT: String = "res://src/core/map_event_def.gd"
const EVENTS_SCRIPT: String = "res://src/modes/kiting/kiting_events.gd"
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const LOG_CAT: String = "event"
const NODE_NAME: String = "MapEvents"
const ENEMY_META: StringName = &"evento"

## Os 7 eventos de mapa, nesta ordem (ids sem acento), e o evento de noite.
const MAP_KINDS: PackedStringArray = ["circulo_mare", "altar_cobica", "poco_calmo", "estatua_antiga",
	"selo_chefe", "desafio_formacao", "mercador_nevoa"]
const FULL_MOON: String = "lua_cheia"
const NAMES: Dictionary = {
	"circulo_mare": "Círculo da Maré", "altar_cobica": "Altar da Cobiça", "poco_calmo": "Poço Calmo",
	"estatua_antiga": "Estátua Antiga", "selo_chefe": "Selo do Chefe", "desafio_formacao": "Desafio da Formação",
	"mercador_nevoa": "Mercador da Névoa", "lua_cheia": "Noite de Lua Cheia"}
## Quem precisa da tecla interagir (G, fase 3); o circulo ativa so por ficar dentro.
const NEEDS_INTERACT: Dictionary = {
	"circulo_mare": false, "altar_cobica": true, "poco_calmo": true, "estatua_antiga": true,
	"selo_chefe": true, "desafio_formacao": true, "mercador_nevoa": true}
## Maximo de cada tipo por partida (estrutural).
const MAX_PER_MATCH: Dictionary = {
	"circulo_mare": 2, "altar_cobica": 1, "poco_calmo": 1, "estatua_antiga": 1,
	"selo_chefe": 1, "desafio_formacao": 1, "mercador_nevoa": 1}

## Chaves de `params` de cada evento e a faixa aceita de cada numero [min, max] (contrato §2).
## Os valores propostos estao no contrato; os testes travam as faixas.
const PARAM_RANGES: Dictionary = {
	"circulo_mare": {"radius": [3.0, 6.0], "seconds": [4.0, 10.0], "golden_chance": [0.05, 0.30],
		"summon_units": [0.0, 6.0]},
	"altar_cobica": {"gold": [25.0, 25.0], "enemy_bonus": [0.05, 0.05]},
	"poco_calmo": {"pull_seconds": [0.3, 2.0]},
	"estatua_antiga": {"cards": [1.0, 1.0], "items": [1.0, 1.0]},
	"selo_chefe": {"boss_hp_mult": [1.2, 2.0], "boss_damage_mult": [1.0, 1.5], "extra_escort": [1.0, 3.0],
		"chests": [2.0, 2.0]},
	"desafio_formacao": {"units": [3.0, 8.0], "seconds": [40.0, 40.0]},
	"mercador_nevoa": {"offers": [3.0, 3.0]},
}
const RARITIES: PackedStringArray = ["comum", "incomum", "raro", "lendario"]

## Estados de um evento em get_events().
const STATES: PackedStringArray = ["oculto", "disponivel", "ativo", "concluido", "falhou"]


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func rarity_rank(r: String) -> int:
	return RARITIES.find(r)


static func params() -> Resource:
	if not ResourceLoader.exists(PARAMS):
		return null
	return load(PARAMS)
