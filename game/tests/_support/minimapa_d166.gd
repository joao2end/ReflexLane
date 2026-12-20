extends RefCounted
## D-166: apoio dos testes do minimapa (nao e teste). Contrato: tests/CONTRATO_minimapa_d166.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PARAMS: String = "res://data/minimapa.tres"
const PARAMS_SCRIPT: String = "res://src/core/minimap_params.gd"
## Nome do Control do minimapa (dentro de um CanvasLayer do HUD do modo).
const NODE_NAME: String = "Minimapa"
## Chaves de cenario.
const KEY: String = "minimap"
const KEY_REVEALED: String = "minimap_revealed"
## Tipos de marcador.
const K_HERO: String = "heroina"
const K_ENEMY: String = "inimigo"
const K_BOSS: String = "chefe"
const K_EVENT: String = "evento"
const K_CHEST: String = "bau"
const KINDS: PackedStringArray = ["heroina", "inimigo", "chefe", "evento", "bau"]
## Classes do chao.
const GROUND_CLASSES: PackedStringArray = ["andavel", "agua", "bloqueio"]

## Faixas travadas dos dados (unidades logicas da UI, base 1920x1080).
const SIZE_RANGE: Vector2 = Vector2(228.0, 320.0)
const MARGIN_RANGE: Vector2 = Vector2(12.0, 40.0)
const HZ_RANGE: Vector2 = Vector2(4.0, 10.0)
const IMAGE_RANGE: Vector2i = Vector2i(128, 512)
const MARKER_RANGE: Vector2 = Vector2(4.0, 24.0)
const COLOR_FIELDS: PackedStringArray = ["color_walkable", "color_water", "color_blocked", "color_unexplored",
	"color_hero", "color_enemy", "color_boss", "color_event", "color_chest", "color_camera"]
const MARKER_FIELDS: PackedStringArray = ["hero_px", "enemy_px", "boss_px", "event_px", "chest_px"]
## Escuro: luminancia maxima da area nunca vista (e do fundo fora do mundo).
const DARK_LUM: float = 0.12
## Diferenca minima (RGB) entre cores que precisam ser distintas.
const MIN_COLOR_DIST: float = 0.10


static func params() -> Resource:
	if not ResourceLoader.exists(PARAMS):
		return null
	return load(PARAMS) as Resource


static func rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## Marcadores de um tipo (lista de get_markers()).
static func of_kind(markers: Array, kind: String) -> Array:
	var out: Array = []
	for v: Variant in markers:
		if v is Dictionary and str((v as Dictionary).get("kind", "")) == kind:
			out.append(v)
	return out


## Marcador do tipo cujo "world" esta a ate `tol` m (no chao) de `at`; null se nenhum.
static func near_world(markers: Array, kind: String, at: Vector3, tol: float) -> Variant:
	for v: Variant in of_kind(markers, kind):
		var w: Variant = (v as Dictionary).get("world", null)
		if w is Vector3 and Vector2((w as Vector3).x - at.x, (w as Vector3).z - at.z).length() <= tol:
			return v
	return null


## Retangulo na tela (unidades do viewport) de um Control.
static func screen_rect(c: Control) -> Rect2:
	var xf: Transform2D = c.get_global_transform_with_canvas()
	return Rect2(xf * Vector2.ZERO, c.size * xf.get_scale())


## Camera 3D atual do modo.
static func camera_of(mode: Node) -> Camera3D:
	var first: Camera3D = null
	for c: Node in mode.find_children("*", "Camera3D", true, false):
		var cam: Camera3D = c as Camera3D
		if first == null:
			first = cam
		if cam.current:
			return cam
	return first


## Ponto do chao (plano y = `y`) sob o pixel `px` do viewport da camera.
static func ground_under(cam: Camera3D, px: Vector2, y: float) -> Vector3:
	var o: Vector3 = cam.project_ray_origin(px)
	var d: Vector3 = cam.project_ray_normal(px)
	if absf(d.y) < 1e-5:
		return o
	var t: float = (y - o.y) / d.y
	return o + d * t
