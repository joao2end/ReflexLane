extends RefCounted
## D-064: regra de escape dos perigos do modo Reflexo (tests/CONTRATO_perigos_reflexo.md).
## Todo perigo precisa ser escapavel SO ANDANDO por um jogador que reage com o tempo de
## reacao tipico do elo (D-055), com 15% de folga:
##     velocidade_do_jogador * (tempo_disponivel - reacao) * SAFETY >= distancia_de_escape
## Pior caso = posicao do jogador no aviso mais dificil que a mira automatica permite
## (centro da linha / centro do circulo / centro do caminho da bolha).
## Cada tipo novo registrado em ReflexoSkill.TYPES precisa de uma entrada em RULES.

const SKILL_SCRIPT: String = "res://src/modes/reflexo/reflexo_skill.gd"
const MODE_SCRIPT: String = "res://src/modes/reflexo/reflexo_mode.gd"
const DATA: String = "res://data/reflexo.tres"
const ELOS_DATA: String = "res://data/elos.tres"
## D-055: tempo de reacao tipico por elo (segundos).
const REACTION_S: Dictionary = {
	"ferro": 0.45, "bronze": 0.40, "prata": 0.35, "ouro": 0.30, "platina": 0.26,
	"esmeralda": 0.23, "diamante": 0.20, "mestre": 0.18, "grao_mestre": 0.16, "desafiante": 0.14,
}
## Folga: so 85% do deslocamento teorico conta.
const SAFETY: float = 0.85
## Regra de cada tipo:
## - warn: campo do aviso; size: campo do tamanho; size_factor: tamanho -> raio de contato
##   (largura/2 para linhas, raio para circulo/bolha);
## - speed: campo da velocidade de quem viaja ("" = detona no lugar, so o aviso conta).
## Quem viaja sai a SPAWN_DISTANCE (constante de reflexo_mode.gd) do jogador e o contato
## acontece quando a frente chega a `need` dele, entao o tempo disponivel e
## warn + max(SPAWN_DISTANCE - need, 0) / speed.
const RULES: Dictionary = {
	"skillshot": {"warn": "skillshot_warn", "size": "skillshot_width", "size_factor": 0.5, "speed": "skillshot_speed"},
	"dash": {"warn": "dash_warn", "size": "dash_width", "size_factor": 0.5, "speed": "dash_speed"},
	"circle": {"warn": "circle_warn", "size": "circle_radius", "size_factor": 1.0, "speed": ""},
	"bolha": {"warn": "bolha_warn", "size": "bolha_radius", "size_factor": 1.0, "speed": "bolha_speed"},
	## Leque: pior caso = jogador em cima de um disparo (o central, mira automatica) a
	## SPAWN_DISTANCE da origem. Basta sair do corredor DESSE disparo (largura/2 + corpo) de
	## lado, para a brecha vizinha (ou para fora do leque, se for o da ponta): a regra da
	## brecha (LEQUE_GAP_FACTOR, abaixo) garante que o corpo cabe ali sem encostar no outro.
	"leque": {"warn": "leque_warn", "size": "leque_width", "size_factor": 0.5, "speed": "leque_speed"},
	## Orbe Pesado: largo e lento; pior caso = caminho centrado no jogador. Anda de lado
	## orbe_radius + corpo antes de a frente chegar (mesma formula de quem viaja).
	"orbe": {"warn": "orbe_warn", "size": "orbe_radius", "size_factor": 1.0, "speed": "orbe_speed"},
	## Anel em Expansao: detona no lugar (centro = `to`) e a borda cresce de 0 a
	## anel_max_radius em anel_expand_seconds depois do aviso. Pior caso = jogador no centro:
	## andando para fora, precisa passar de anel_max_radius + corpo antes de a borda chegar
	## ao raio final (aviso + expansao). "extra": campos somados ao tempo disponivel.
	## Regra complementar (anel_start_budget, abaixo): sair do centro (corpo) ainda no aviso.
	"anel": {"warn": "anel_warn", "size": "anel_max_radius", "size_factor": 1.0, "speed": "",
		"extra": "anel_expand_seconds"},
	## Varredura em Cone: detona no lugar (instantaneo no fim de cone_warn). Origem (vertice)
	## a CONE_ORIGIN_DISTANCE (constante de reflexo_mode.gd) do jogador, eixo mirando nele.
	## Pior caso = jogador no eixo a essa distancia d; a distancia de escape e a menor entre
	## sair de lado (perpendicular ao eixo) e sair para tras do alcance (cone_need, abaixo).
	## "need": formula propria em vez de size * size_factor + corpo.
	"cone": {"warn": "cone_warn", "size": "cone_range", "size_factor": 1.0, "speed": "", "need": "cone"},
	## Bumerangue: projetil de largura bumerangue_width que sai de `from`, vai ate
	## bumerangue_range na direcao `from -> to` e VOLTA pelo mesmo caminho ate `from`. A ida e
	## igual a de um skillshot: pior caso = linha centrada no jogador a SPAWN_DISTANCE; sai de
	## lado largura/2 + corpo antes de a frente chegar (mesma formula de quem viaja).
	## A volta tem regra complementar (bumerangue_return_budget, abaixo): a linha fica visivel ate
	## o projetil voltar, e quem entra na linha logo depois da ida ainda tem tempo de sair.
	"bumerangue": {"warn": "bumerangue_warn", "size": "bumerangue_width", "size_factor": 0.5,
		"speed": "bumerangue_speed"},
}
## Leque: na distancia do jogador (SPAWN_DISTANCE da origem), a brecha livre entre dois
## disparos vizinhos (2 * R * sin(passo/2) - largura, passo = spread / (N - 1)) tem que ser
## >= 2 * corpo * LEQUE_GAP_FACTOR.
const LEQUE_GAP_FACTOR: float = 1.2
## Anel: quem esta no centro toma o acerto no primeiro quadro da expansao se ainda estiver
## a menos de um corpo do centro. Regra complementar, para todo elo:
##     velocidade * (anel_warn - reacao) * SAFETY >= corpo
## (Perigos.anel_start_budget). Com as duas regras, andar reto para fora escapa de qualquer
## ponto de partida dentro do anel: a distancia borda-jogador e linear no tempo depois que os
## dois comecam a andar, entao basta valer no comeco da expansao e no raio final.


static func script_const(path: String, name: String) -> Variant:
	if not ResourceLoader.exists(path):
		return null
	var s: GDScript = load(path) as GDScript
	if s == null:
		return null
	return s.get_script_constant_map().get(name, null)


## Tipos registrados (ReflexoSkill.TYPES).
static func registered_types() -> PackedStringArray:
	var v: Variant = script_const(SKILL_SCRIPT, "TYPES")
	if v == null:
		return PackedStringArray()
	return PackedStringArray(v)


## Distancia minima da origem de quem viaja na mira automatica (reflexo_mode.SPAWN_DISTANCE).
static func spawn_distance() -> float:
	var v: Variant = script_const(MODE_SCRIPT, "SPAWN_DISTANCE")
	return float(v) if v != null else NAN


static func entry(path: String, elo: String) -> Resource:
	if not ResourceLoader.exists(path):
		return null
	var r: Resource = load(path)
	if r == null or not ("entries" in r):
		return null
	for v: Variant in r.get("entries") as Array:
		var e: Resource = v as Resource
		if e != null and str(e.get("elo")) == elo:
			return e
	return null


static func player_speed(elo: String) -> float:
	var e: Resource = entry(ELOS_DATA, elo)
	return float(e.get("player_move_speed")) if e != null else NAN


## Campo de reflexo.tres (NAN se nao existir).
static func field(elo: String, name: String) -> float:
	var e: Resource = entry(DATA, elo)
	if e == null or not (name in e):
		return NAN
	return float(e.get(name))


## Distancia de escape no pior caso: raio de contato + corpo do jogador.
static func need(type: String, elo: String, body: float) -> float:
	var r: Dictionary = RULES.get(type, {}) as Dictionary
	if r.is_empty():
		return NAN
	if str(r.get("need", "")) == "cone":
		return cone_need(elo, body)
	return field(elo, str(r["size"])) * float(r["size_factor"]) + body


## Segundos entre o aviso e o primeiro instante em que o perigo pode encostar no jogador.
static func available(type: String, elo: String, body: float) -> float:
	var r: Dictionary = RULES.get(type, {}) as Dictionary
	if r.is_empty():
		return NAN
	var t: float = field(elo, str(r["warn"]))
	var speed_field: String = str(r["speed"])
	if speed_field != "":
		t += maxf(spawn_distance() - need(type, elo, body), 0.0) / field(elo, speed_field)
	var extra: String = str(r.get("extra", ""))
	if extra != "":
		t += field(elo, extra)
	return t


## Distancia que o jogador anda depois de reagir, com a folga.
static func escape_budget(type: String, elo: String, body: float) -> float:
	return player_speed(elo) * (available(type, elo, body) - float(REACTION_S[elo])) * SAFETY


## Texto de diagnostico (para a mensagem do assert).
static func describe(type: String, elo: String, body: float) -> String:
	return "%s/%s: precisa andar %.2f m, da para andar %.2f m (vel %.2f, disponivel %.3f s, reacao %.3f s, folga %.2f)" % [
		type, elo, need(type, elo, body), escape_budget(type, elo, body), player_speed(elo),
		available(type, elo, body), float(REACTION_S[elo]), SAFETY]


## Leque: angulos (radianos) de cada disparo em relacao a direcao central from -> to,
## igualmente espacados de -spread/2 a +spread/2 (leque_count disparos).
static func leque_angles(elo: String) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var n: int = int(field(elo, "leque_count"))
	var spread: float = deg_to_rad(field(elo, "leque_spread_deg"))
	if n < 2 or is_nan(spread):
		return out
	for i: int in n:
		out.append(-spread * 0.5 + spread * float(i) / float(n - 1))
	return out


## Leque: brecha livre (m) entre disparos vizinhos a `radius` m da origem.
static func leque_gap(elo: String, radius: float) -> float:
	var n: int = int(field(elo, "leque_count"))
	if n < 2:
		return NAN
	var step: float = deg_to_rad(field(elo, "leque_spread_deg")) / float(n - 1)
	return 2.0 * radius * sin(step * 0.5) - field(elo, "leque_width")


## Anel: distancia que o jogador anda (com a folga) entre reagir e o fim do aviso, quando a
## borda comeca a crescer do centro. Precisa ser >= corpo (regra complementar do anel, junto de LEQUE_GAP_FACTOR).
static func anel_start_budget(elo: String) -> float:
	return player_speed(elo) * (field(elo, "anel_warn") - float(REACTION_S[elo])) * SAFETY


## Cone: distancia do vertice ao jogador na mira automatica (reflexo_mode.CONE_ORIGIN_DISTANCE).
static func cone_origin_distance() -> float:
	var v: Variant = script_const(MODE_SCRIPT, "CONE_ORIGIN_DISTANCE")
	return float(v) if v != null else NAN


## Cone: metade da abertura (radianos).
static func cone_half_angle(elo: String) -> float:
	return deg_to_rad(field(elo, "cone_angle_deg")) * 0.5


## Cone: jogador no eixo a `d` do vertice andando de lado (perpendicular ao eixo) ate o corpo
## sair da cunha: d * tan(meia) + corpo / cos(meia) (o centro precisa ficar a `corpo` da reta
## da borda; andando perpendicular ao eixo essa distancia cresce a cos(meia) por metro).
static func cone_side_need(elo: String, body: float, d: float) -> float:
	var h: float = cone_half_angle(elo)
	return d * tan(h) + body / cos(h)


## Cone: jogador no eixo a `d` do vertice andando para tras (para longe do vertice) ate o corpo
## passar do alcance: cone_range - d + corpo.
static func cone_back_need(elo: String, body: float, d: float) -> float:
	return field(elo, "cone_range") - d + body


## Cone: distancia de escape no pior caso (eixo, d = CONE_ORIGIN_DISTANCE): a menor das duas.
static func cone_need(elo: String, body: float) -> float:
	var d: float = cone_origin_distance()
	return minf(cone_side_need(elo, body, d), cone_back_need(elo, body, d))


## Cone: true se o caminho mais curto do pior caso e de lado (false = para tras).
static func cone_escape_sideways(elo: String, body: float) -> bool:
	var d: float = cone_origin_distance()
	return cone_side_need(elo, body, d) <= cone_back_need(elo, body, d)


## Cone: distancia (no chao, x/z) do ponto `p` a cunha com vertice `apex`, eixo `axis`
## (nao precisa ser unitario), meia abertura `half` (rad, <= 90 graus) e alcance `reach`.
## 0 = dentro. O corpo do jogador encosta na cunha se a distancia <= corpo.
static func cone_distance(p: Vector2, apex: Vector2, axis: Vector2, half: float, reach: float) -> float:
	var v: Vector2 = p - apex
	var dist: float = v.length()
	if dist <= 0.000001:
		return 0.0
	var u: Vector2 = axis.normalized()
	var ang: float = absf(u.angle_to(v))
	if ang <= half:
		return maxf(dist - reach, 0.0)
	var side: float = signf(u.cross(v))
	if side == 0.0:
		side = 1.0
	var edge_end: Vector2 = apex + u.rotated(half * side) * reach
	return Geometry2D.get_closest_point_to_segment(p, apex, edge_end).distance_to(p)


## Anel: raio da borda (frente) `t` segundos depois do aviso (0 durante o aviso).
static func anel_front(elo: String, t: float) -> float:
	var warn: float = field(elo, "anel_warn")
	var expand: float = field(elo, "anel_expand_seconds")
	var max_r: float = field(elo, "anel_max_radius")
	return max_r * clampf((t - warn) / expand, 0.0, 1.0)


## Bumerangue: ponta da linha (onde o projetil vira): from + direcao(from -> to) * alcance.
static func bumerangue_tip(from: Vector2, to: Vector2, reach: float) -> Vector2:
	var d: Vector2 = to - from
	if d.length_squared() < 1e-9:
		return from
	return from + d.normalized() * reach


## Bumerangue: segundos entre a ida deixar de encostar num ponto da linha a `d` m de `from` e a
## volta comecar a encostar nele (corpo + largura/2 = `need`):
##     2 * (bumerangue_range - d - need) / bumerangue_speed
## (a ida libera o ponto quando o centro passa de d + need; a volta encosta quando o centro,
## voltando da ponta, chega a d + need).
static func bumerangue_return_gap(elo: String, body: float, d: float) -> float:
	var need_m: float = need("bumerangue", elo, body)
	return 2.0 * (field(elo, "bumerangue_range") - d - need_m) / field(elo, "bumerangue_speed")


## Bumerangue, regra da volta: quem esta na linha a SPAWN_DISTANCE de `from` logo depois de a
## ida passar (entrou na linha, foi empurrado, voltou ao lugar) reage e sai de lado antes da volta:
##     velocidade * (bumerangue_return_gap(SPAWN_DISTANCE) - reacao) * SAFETY >= largura/2 + corpo
## Devolve a distancia que da para andar (comparar com need("bumerangue", ...)).
static func bumerangue_return_budget(elo: String, body: float) -> float:
	var gap: float = bumerangue_return_gap(elo, body, spawn_distance())
	return player_speed(elo) * (gap - float(REACTION_S[elo])) * SAFETY
