extends RefCounted
## D-125 (estilo A, clareira low-poly): apoio estatico dos testes de cor do chao.
## Nao e teste. Uso: const ChaoA = preload("res://tests/_support/chao_estilo_a.gd").
## Contrato: tests/CONTRATO_mapa_semantico.md (secao "Chao do estilo A").
##
## No estilo B o chao era escuro e a legibilidade era "o chao e 0,2 mais escuro que os marcadores".
## No estilo A o chao e claro (grama, terra, pedra cinza clara), entao a regra vira contraste de cor
## em OKLab (espaco perceptual): cada cor do chao fica longe de cada cor de time, alcance e dano, e
## alem disso se separa de cada uma por croma (o marcador e bem mais saturado), por matiz ou por
## claridade. Assim a terra pouco saturada passa contra o vermelho inimigo, e um chao vermelho vivo,
## azul de time ou ciano de alcance falha.

## Marcadores que tem de se destacar do chao (cores que a D-125 nao muda).
const MARKERS: PackedStringArray = ["time_aliado", "time_inimigo", "alcance", "dano"]
## Distancia OKLab minima entre o chao e cada marcador (a paleta atual fica >= 0,13).
const MIN_OKLAB_DIST: float = 0.10
## Separacao extra (basta uma): croma do marcador - croma do chao, ou matiz OKLab (graus), ou claridade L.
const MIN_CHROMA_GAP: float = 0.05
const MIN_HUE_GAP_DEG: float = 60.0
const MIN_L_GAP: float = 0.2


## sRGB (Color do Godot) -> OKLab (L, a, b).
static func oklab(c: Color) -> Vector3:
	var lc: Color = c.srgb_to_linear()
	var l: float = 0.4122214708 * lc.r + 0.5363325363 * lc.g + 0.0514459929 * lc.b
	var m: float = 0.2119034982 * lc.r + 0.6806995451 * lc.g + 0.1073969566 * lc.b
	var s: float = 0.0883024619 * lc.r + 0.2817188376 * lc.g + 0.6299787005 * lc.b
	l = pow(maxf(l, 0.0), 1.0 / 3.0)
	m = pow(maxf(m, 0.0), 1.0 / 3.0)
	s = pow(maxf(s, 0.0), 1.0 / 3.0)
	return Vector3(
		0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


static func chroma(lab: Vector3) -> float:
	return Vector2(lab.y, lab.z).length()


static func hue_gap_deg(a: Vector3, b: Vector3) -> float:
	var g: float = absf(rad_to_deg(atan2(a.z, a.y)) - rad_to_deg(atan2(b.z, b.y)))
	g = fmod(g, 360.0)
	return minf(g, 360.0 - g)


## "" se a cor de chao `c` se destaca de `marker`; senao, o problema.
static func marker_problem(c: Color, marker: Color, what: String, marker_name: String) -> String:
	var g: Vector3 = oklab(c)
	var m: Vector3 = oklab(marker)
	var d: float = g.distance_to(m)
	if d < MIN_OKLAB_DIST:
		return "%s %s: cor perto demais de %s (OKLab %.3f < %.2f)" % [what, c.to_html(false), marker_name, d, MIN_OKLAB_DIST]
	var dc: float = chroma(m) - chroma(g)
	var dh: float = hue_gap_deg(g, m)
	var dl: float = absf(m.x - g.x)
	if dc < MIN_CHROMA_GAP and dh < MIN_HUE_GAP_DEG and dl < MIN_L_GAP:
		return "%s %s: nao se separa de %s nem por saturacao (croma %+.3f < %.2f), nem por matiz (%.0f < %.0f graus), nem por claridade (%.3f < %.2f)" % [
			what, c.to_html(false), marker_name, dc, MIN_CHROMA_GAP, dh, MIN_HUE_GAP_DEG, dl, MIN_L_GAP]
	return ""


## Todos os problemas da cor de chao `c` contra os marcadores (Palette.ALL[nome]).
static func contrast_problems(c: Color, what: String, palette_all: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for name: String in MARKERS:
		var p: String = marker_problem(c, palette_all[name], what, name)
		if p != "":
			out.append(p)
	return out
