extends RefCounted
## D-137: apoio dos testes do HUD novo (estilo A, prévia aprovada em 2026-12-18 com ícones verdes).
## Funções puras de cor e de ícone, usadas por tests/hud/test_hud_d137.gd e tests/hud/test_icones_barra.gd.
## Contrato: tests/CONTRATO_hud_d137.md.

## Paleta aprovada na prévia (branch d137/hud-previa, commit fbe5776).
const MUSGO: Color = Color("#1b2419")
const MUSGO_ALPHA: float = 0.70
const MUSGO_SLOT: Color = Color("#243020")
const CREME: Color = Color("#f2ead3")
const CREME_SUAVE: Color = Color("#c9bf9f")
const TERRA: Color = Color("#a8875c")
const FOLHA: Color = Color("#9fd36b")
const SOMBRA: Color = Color("#11141c")
## Rampa dos ícones (sombra, base, luz, brilho), da roupa Ranger da heroína.
const RAMPA: Array[Color] = [Color("#4f7f2e"), Color("#7aad42"), Color("#b4dc74"), Color("#eef8d8")]
## Tolerância de cor por canal (mesma da paleta do projeto, art/palette.json).
const TOL: float = 0.06
## Distância RGB máxima de um pixel do ícone até a rampa verde.
const RAMP_DIST: float = 0.10
## Pixel com alfa acima disto conta como "do desenho".
const ALPHA_ON: float = 0.5


## Cores iguais no RGB (canal a canal, com tolerância); alfa ignorado.
static func same_rgb(a: Color, b: Color, tol: float = TOL) -> bool:
	return absf(a.r - b.r) <= tol and absf(a.g - b.g) <= tol and absf(a.b - b.b) <= tol


static func hex(c: Color) -> String:
	return "#" + c.to_html(c.a < 0.999)


## Neon / saturado proibido no HUD (D-137 "sem bordas neon", pedido "sem ciano/roxo saturado"):
## ciano/azul elétrico (matiz 165-220°) ou roxo/magenta (250-330°) com saturação e brilho altos.
static func is_neon(c: Color) -> bool:
	if c.a < 0.05:
		return false
	var h: float = c.h * 360.0
	if c.s < 0.45 or c.v < 0.55:
		return false
	return (h >= 165.0 and h <= 220.0) or (h >= 250.0 and h <= 330.0)


## Distância RGB de `c` ao segmento a-b.
static func _seg_dist(c: Color, a: Color, b: Color) -> float:
	var p: Vector3 = Vector3(c.r, c.g, c.b)
	var va: Vector3 = Vector3(a.r, a.g, a.b)
	var vb: Vector3 = Vector3(b.r, b.g, b.b)
	var ab: Vector3 = vb - va
	var t: float = clampf((p - va).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return p.distance_to(va + ab * t)


## Distância RGB de `c` à rampa verde (linha poligonal sombra -> brilho).
static func ramp_dist(c: Color) -> float:
	var best: float = INF
	for i: int in RAMPA.size() - 1:
		best = minf(best, _seg_dist(c, RAMPA[i], RAMPA[i + 1]))
	return best


## Imagem RGBA8 descomprimida da textura (null se não der para ler).
static func image_of(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var src: Image = tex.get_image()
	if src == null:
		return null
	var img: Image = src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Relatório de cor do ícone: {"ok": bool, "opaque": int, "green_frac": float, "lum_span": float}.
## `tint` = modulate efetivo do nó (o ícone pode ser recolorido na textura ou por modulate).
static func green_report(tex: Texture2D, tint: Color = Color.WHITE) -> Dictionary:
	var img: Image = image_of(tex)
	if img == null:
		return {"ok": false, "opaque": 0, "green_frac": 0.0, "lum_span": 0.0}
	var opaque: int = 0
	var green: int = 0
	var lo: float = 1.0
	var hi: float = 0.0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var p: Color = img.get_pixel(x, y)
			if p.a <= ALPHA_ON:
				continue
			var c: Color = Color(p.r * tint.r, p.g * tint.g, p.b * tint.b, 1.0)
			opaque += 1
			if ramp_dist(c) <= RAMP_DIST:
				green += 1
			lo = minf(lo, c.get_luminance())
			hi = maxf(hi, c.get_luminance())
	var frac: float = float(green) / maxf(float(opaque), 1.0)
	return {"ok": opaque > 0, "opaque": opaque, "green_frac": frac, "lum_span": hi - lo if opaque > 0 else 0.0}


## Semelhança da silhueta (IoU das máscaras de alfa) entre duas texturas; tamanhos diferentes
## são comparados na resolução de `a`. 1 = mesma silhueta.
static func silhouette_iou(a: Texture2D, b: Texture2D) -> float:
	var ia: Image = image_of(a)
	var ib: Image = image_of(b)
	if ia == null or ib == null:
		return 0.0
	if ib.get_size() != ia.get_size():
		ib.resize(ia.get_width(), ia.get_height(), Image.INTERPOLATE_BILINEAR)
	var inter: int = 0
	var uni: int = 0
	for y: int in ia.get_height():
		for x: int in ia.get_width():
			var on_a: bool = ia.get_pixel(x, y).a > ALPHA_ON
			var on_b: bool = ib.get_pixel(x, y).a > ALPHA_ON
			if on_a and on_b:
				inter += 1
			if on_a or on_b:
				uni += 1
	return float(inter) / maxf(float(uni), 1.0)


## Contraste WCAG entre duas cores (opacas).
static func contrast(a: Color, b: Color) -> float:
	var la: float = _rel_lum(a)
	var lb: float = _rel_lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _rel_lum(c: Color) -> float:
	var ch: Array[float] = []
	for v: float in [c.r, c.g, c.b]:
		ch.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2]


## Cor sobre fundo: `top` (com alfa) composta sobre `bottom` opaco.
static func over(top: Color, bottom: Color) -> Color:
	return Color(lerpf(bottom.r, top.r, top.a), lerpf(bottom.g, top.g, top.a), lerpf(bottom.b, top.b, top.a), 1.0)
