extends "res://tests/_support/terreno_reflexo.gd"
## D-088 (refina a D-085): apoio dos testes das melhorias da estrada do Reflexo
## (tests/CONTRATO_terreno_reflexo.md, secao "D-088"). Nao e teste (nao comeca com test_):
## dados novos (curva de velocidade, faixas, padroes), regras das faixas/padroes e o
## rastreio por quadro da chegada dos elementos a linha da heroina.

## Biblioteca de padroes montados (D-088 item 3).
const PATTERNS_DATA: String = "res://data/padroes_reflexo.tres"
## Campos novos por elo (TerrenoReflexoParams). `road_speed` continua sendo a velocidade INICIAL.
const D088_ELO_FIELDS: PackedStringArray = ["road_speed_step", "road_speed_max", "lane_count"]
## Campos globais novos (TerrenoReflexoTable).
const D088_GLOBAL_FIELDS: PackedStringArray = [
	"speed_ease_seconds", "hit_slow_factor", "hit_slow_seconds", "hit_recover_seconds",
	"ramp_follow_max", "hero_line", "no_stack_seconds", "lane_width",
]
const D088_MODE_METHODS: PackedStringArray = [
	"get_lane_count", "get_lane_width", "get_lane_center", "get_beat_clock", "get_music_time",
]
## Uniform do shader da estrada com o numero de faixas (linhas das faixas visiveis).
const LANE_UNIFORM: String = "lane_count"
## Partida de 5 minutos = 10 turnos de 30 s (D-068).
const MATCH_ROUNDS: int = 10
## Campos de cada pedaco de um padrao.
const CHUNK_FIELDS: PackedStringArray = ["lanes", "type", "row"]
const PATTERN_FIELDS: PackedStringArray = ["id", "lane_count", "intro", "chunks"]


# --- dados D-088 -------------------------------------------------------------------------

## Dados da D-085 + os campos novos da D-088 (falha o teste se faltar algum).
func d088_ok(elo: String) -> bool:
	if not data_ok(elo):
		return false
	var t: Resource = table()
	for f: String in D088_GLOBAL_FIELDS:
		if not need_prop(t, f):
			return false
	for e_name: String in Rules.ELOS:
		var e: Resource = entry(e_name)
		if e == null:
			return false
		for f: String in D088_ELO_FIELDS:
			if not need_prop(e, f):
				return false
	return true


func lanes_of(elo: String) -> int:
	return int(e_num(elo, "lane_count"))


## Largura de uma faixa (dado global `lane_width`; decisao do gerente: faixas estreitas, troca
## rapida). `_n` nao muda a largura (fica na assinatura das contas por numero de faixas).
func lane_w(_n: int = 0) -> float:
	return g("lane_width")


## Meia largura da estrada com n faixas: estrada = n x lane_width, centrada na arena.
func road_half_n(n: int) -> float:
	return float(n) * lane_w() * 0.5


func road_half_of(elo: String) -> float:
	return road_half_n(lanes_of(elo))


## Meia largura da estrada do modo (pela API das faixas).
func road_half_m(m: Node) -> float:
	return float(m.call(&"get_lane_count")) * float(m.call(&"get_lane_width")) * 0.5


## Borda de menor c da faixa i (faixa 0 em c = -meia largura da estrada).
func lane_lo(n: int, i: int) -> float:
	return -road_half_n(n) + float(i) * lane_w()


func lane_mid(n: int, i: int) -> float:
	return lane_lo(n, i) + lane_w() * 0.5


## Faixa (0..n-1) do ponto atravessado c (fora da estrada = faixa da borda).
func lane_at(n: int, c: float) -> int:
	return clampi(floori((c + road_half_n(n)) / lane_w()), 0, n - 1)


## Velocidade alvo do turno r (sem acerto): min(road_speed + step x (r-1), road_speed_max).
func speed_target(elo: String, r: int) -> float:
	return minf(e_num(elo, "road_speed") + e_num(elo, "road_speed_step") * float(r - 1), e_num(elo, "road_speed_max"))


## Tempo minimo entre chegadas de linhas no turno r (s).
func gap_of(elo: String, r: int) -> float:
	return maxf(e_num(elo, "spawn_interval") * pow(g("turn_interval_factor"), float(r - 1)), g("min_spawn_interval"))


func gap_min(elo: String) -> float:
	var m: float = INF
	for r: int in range(1, MATCH_ROUNDS + 1):
		m = minf(m, gap_of(elo, r))
	return m


## Deslocamento possivel em `seconds` com a reacao do elo e a folga de Perigos.
func budget(elo: String, seconds: float) -> float:
	return speed(elo) * (seconds - reaction(elo)) * Perigos.SAFETY


## Tempo de ver chegar (D-055) com a estrada na velocidade MAXIMA do elo (pior caso da curva).
func lead_max(elo: String) -> float:
	return (g("spawn_distance") - max_half_depth() - ARENA_HALF) / e_num(elo, "road_speed_max")


# --- biblioteca de padroes ---------------------------------------------------------------

func lib() -> Resource:
	if not ResourceLoader.exists(PATTERNS_DATA):
		fail_test("contrato: falta %s (biblioteca de padroes, D-088 item 3)" % PATTERNS_DATA)
		return null
	var r: Resource = load(PATTERNS_DATA)
	if r == null or not ("patterns" in r):
		fail_test("contrato: %s sem 'patterns'" % PATTERNS_DATA)
		return null
	return r


func pattern_list() -> Array:
	var r: Resource = lib()
	if r == null:
		return []
	return Array(r.get("patterns"))


## Campo de um padrao ou pedaco (Resource ou Dictionary).
static func pget(o: Variant, key: String, fallback: Variant = null) -> Variant:
	if o is Dictionary:
		return (o as Dictionary).get(key, fallback)
	if o is Object and key in (o as Object):
		return (o as Object).get(key)
	return fallback


static func has_key(o: Variant, key: String) -> bool:
	if o is Dictionary:
		return (o as Dictionary).has(key)
	return o is Object and key in (o as Object)


static func chunks_of(p: Variant) -> Array:
	var v: Variant = pget(p, "chunks", [])
	return Array(v) if v is Array else []


func pattern_by_id(id: String) -> Variant:
	for p: Variant in pattern_list():
		if str(pget(p, "id", "")) == id:
			return p
	return null


## Tipos usados pelo padrao.
static func pattern_types(p: Variant) -> PackedStringArray:
	var out: PackedStringArray = []
	for ch: Variant in chunks_of(p):
		var t: String = str(pget(ch, "type", ""))
		if not out.has(t):
			out.append(t)
	return out


## O elo pode usar o padrao: mesmo numero de faixas e todos os tipos no elo.
func usable(p: Variant, elo: String) -> bool:
	if int(pget(p, "lane_count", -1)) != lanes_of(elo):
		return false
	var types: PackedStringArray = e_types(elo)
	for t: String in pattern_types(p):
		if not types.has(t):
			return false
	return true


## Bits ligados (faixas) da mascara, em ordem.
static func mask_lanes(mask: int, n: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in n:
		if mask & (1 << i):
			out.append(i)
	return out


## Mascara nao vazia, dentro das n faixas e contigua (um pedaco = um retangulo).
static func mask_ok(mask: int, n: int) -> bool:
	if mask <= 0 or mask >= (1 << n):
		return false
	var lanes: Array[int] = mask_lanes(mask, n)
	return lanes[lanes.size() - 1] - lanes[0] + 1 == lanes.size()


## row -> Array de pedacos.
static func rows_of(p: Variant) -> Dictionary:
	var out: Dictionary = {}
	for ch: Variant in chunks_of(p):
		var r: int = int(pget(ch, "row", -1))
		if not out.has(r):
			out[r] = []
		(out[r] as Array).append(ch)
	return out


## Mascara dos bloqueios (buraco, barreira) e das rampas de uma linha.
static func row_masks(chunks: Array) -> Vector2i:
	var blocked: int = 0
	var ramps: int = 0
	for ch: Variant in chunks:
		var t: String = str(pget(ch, "type", ""))
		var m: int = int(pget(ch, "lanes", 0))
		if t in BLOCKERS:
			blocked |= m
		elif t == "rampa":
			ramps |= m
	return Vector2i(blocked, ramps)


## Saidas da linha: faixa sem bloqueio, ou faixa com rampa (a rampa leva por cima do bloqueio).
static func exits_of(blocked: int, ramps: int, n: int) -> Array[bool]:
	var out: Array[bool] = []
	for i: int in n:
		var bit: int = 1 << i
		out.append((blocked & bit) == 0 or (ramps & bit) != 0)
	return out


## Pior distancia (m) ate o interior de uma saida, de qualquer ponto de uma faixa sem saida,
## mais um corpo. 0 se toda faixa e saida; INF se nenhuma faixa e saida.
func escape_need(exits: Array[bool], n: int, body_r: float) -> float:
	var w: float = lane_w(n)
	var any_exit: bool = exits.has(true)
	if not any_exit:
		return INF
	var worst: float = 0.0
	var i: int = 0
	while i < n:
		if exits[i]:
			i += 1
			continue
		var a: int = i
		while i < n and not exits[i]:
			i += 1
		var b: int = i - 1
		var run: float = float(b - a + 1) * w
		var left: bool = a > 0
		var right: bool = b < n - 1
		worst = maxf(worst, run * 0.5 if (left and right) else run)
	return worst + body_r if worst > 0.0 else 0.0


## Pior troca de faixa entre duas linhas seguidas com bloqueio: de qualquer saida da linha A
## ate a saida mais proxima da linha B (|faixas| x largura + corpo; 0 se a mesma faixa serve).
func shift_need(exits_a: Array[bool], exits_b: Array[bool], n: int, body_r: float) -> float:
	var w: float = lane_w(n)
	var worst: float = 0.0
	for la: int in n:
		if not exits_a[la]:
			continue
		var best: float = INF
		for lb: int in n:
			if exits_b[lb]:
				best = minf(best, 0.0 if la == lb else float(absi(la - lb)) * w + body_r)
		worst = maxf(worst, best)
	return worst


# --- modo / log --------------------------------------------------------------------------

func d088_methods(m: Node) -> bool:
	for meth: String in D088_MODE_METHODS:
		if not need_method(m, meth):
			return false
	return true


func music_time(m: Node) -> float:
	return float(m.call(&"get_music_time"))


func beat(m: Node) -> RefCounted:
	return m.call(&"get_beat_clock") as RefCounted


## id -> dados do log terrain_spawn (+ "frame").
func spawn_info() -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in events("terrain_spawn"):
		var d: Dictionary = data_of(e).duplicate()
		d["frame"] = int(e.get("frame", -1))
		out[int(d.get("id", -1))] = d
	return out


## Quadros (log) de todos os acertos.
func hit_frames() -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in events("hit"):
		out.append(int(e.get("frame", -1)))
	return out


## Roda `frames` quadros, um por vez, e registra a chegada de cada elemento a linha da heroina
## (borda da frente, `s` maximo, passa `hero_line`): {id, type, frame, t (tempo da musica),
## cspan (Vector2 atravessado)}. `live_blockers`: soma por quadro dos bloqueios vivos (densidade).
## `line_override`: linha usada no lugar de hero_line (NAN = a dos dados).
func track(m: Node, frames: int, line_override: float = NAN) -> Dictionary:
	var line: float = g("hero_line") if is_nan(line_override) else line_override
	var d: Vector2 = dir2(m)
	var c: Vector2 = cross2(m)
	var prev: Dictionary = {}
	var arrivals: Array[Dictionary] = []
	var blocker_sum: int = 0
	var blocker_max: int = 0
	for i: int in frames:
		await tick_frames(1)
		var now: Dictionary = {}
		var nb: int = 0
		for v: Variant in patches(m):
			var pd: Dictionary = v as Dictionary
			var id: int = int(pd.get("id", -1))
			var r: Rect2 = rect_of(pd)
			var front: float = span(r, d).y
			now[id] = front
			if str(pd.get("type", "")) in BLOCKERS:
				nb += 1
			if prev.has(id) and float(prev[id]) < line and front >= line:
				arrivals.append({"id": id, "type": str(pd.get("type", "")), "frame": Engine.get_physics_frames(),
					"t": music_time(m), "cspan": span(r, c)})
		prev = now
		blocker_sum += nb
		blocker_max = maxi(blocker_max, nb)
	return {"arrivals": arrivals, "blocker_avg": float(blocker_sum) / float(maxi(frames, 1)), "blocker_max": blocker_max}


## Distancia (s) ate o ponto da grade de batidas mais proximo.
func grid_error(clock: RefCounted, t: float) -> float:
	var gs: float = float(clock.call(&"grid_seconds"))
	return absf(t - roundf(t / gs) * gs)
