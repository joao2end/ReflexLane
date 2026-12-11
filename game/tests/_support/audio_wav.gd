extends RefCounted
## D-087: leitura de .wav PCM e medidas objetivas de um efeito sonoro (nivel, envelope,
## DC, "tom puro"). Le o arquivo-fonte direto do disco (RIFF), porque o import do Godot
## pode comprimir (QOA) e ai AudioStreamWAV.data nao da as amostras.
## Contrato: tests/CONTRATO_som.md, secao D-087.

const FFT_N: int = 1024
const FFT_HOP: int = 512
## Faixa de frequencia usada na medida de tom puro (Hz).
const BAND_LO_HZ: float = 150.0
const BAND_HI_HZ: float = 15000.0
## Quadros considerados "altos": ate este tanto (dB) abaixo do quadro mais alto.
const LOUD_FRAME_DB: float = 20.0
## Bins mais fortes ignorados na medida de residuo (um seno com janela Hann ocupa 3-4 bins).
const TOP_BINS: int = 12
const FLOOR_DB: float = -120.0


## Le um .wav PCM 16 bits (ou float 32) e devolve {ok, error, rate, channels, bits, format,
## samples: PackedFloat64Array mono (media dos canais), peak_any: maior |amostra| em qualquer canal}.
static func load_wav(path: String) -> Dictionary:
	var out: Dictionary = {"ok": false, "error": "", "rate": 0, "channels": 0, "bits": 0, "format": 0}
	if not FileAccess.file_exists(path):
		out["error"] = "arquivo inexistente: %s" % path
		return out
	var b: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if b.size() < 44 or b.slice(0, 4).get_string_from_ascii() != "RIFF" or b.slice(8, 12).get_string_from_ascii() != "WAVE":
		out["error"] = "%s nao e RIFF/WAVE" % path
		return out
	var pos: int = 12
	var data_off: int = -1
	var data_len: int = 0
	while pos + 8 <= b.size():
		var id: String = b.slice(pos, pos + 4).get_string_from_ascii()
		var sz: int = b.decode_u32(pos + 4)
		if id == "fmt ":
			out["format"] = b.decode_u16(pos + 8)
			out["channels"] = b.decode_u16(pos + 10)
			out["rate"] = b.decode_u32(pos + 12)
			out["bits"] = b.decode_u16(pos + 22)
			if int(out["format"]) == 0xFFFE and sz >= 26:  # WAVE_FORMAT_EXTENSIBLE: subformato
				out["format"] = b.decode_u16(pos + 32)
		elif id == "data":
			data_off = pos + 8
			data_len = mini(sz, b.size() - data_off)
			break
		pos += 8 + sz + (sz % 2)
	var fmt: int = int(out["format"])
	var bits: int = int(out["bits"])
	var ch: int = int(out["channels"])
	if data_off < 0 or ch < 1:
		out["error"] = "%s sem chunk fmt/data" % path
		return out
	if not ((fmt == 1 and bits == 16) or (fmt == 3 and bits == 32)):
		out["error"] = "%s: formato %d/%d bits (esperado PCM 16 bits)" % [path, fmt, bits]
		return out
	var bps: int = bits / 8
	var frames: int = data_len / (bps * ch)
	var mono: PackedFloat64Array = PackedFloat64Array()
	mono.resize(frames)
	var peak_any: float = 0.0
	for i: int in frames:
		var acc: float = 0.0
		for c: int in ch:
			var o: int = data_off + (i * ch + c) * bps
			var v: float = float(b.decode_s16(o)) / 32768.0 if fmt == 1 else b.decode_float(o)
			peak_any = maxf(peak_any, absf(v))
			acc += v
		mono[i] = acc / float(ch)
	out["samples"] = mono
	out["peak_any"] = peak_any
	out["ok"] = true
	return out


static func db(lin: float) -> float:
	return linear_to_db(lin) if lin > 0.0 else FLOOR_DB


static func rms(x: PackedFloat64Array, a: int, b: int) -> float:
	a = clampi(a, 0, x.size())
	b = clampi(b, a, x.size())
	if b <= a:
		return 0.0
	var s: float = 0.0
	for i: int in range(a, b):
		s += x[i] * x[i]
	return sqrt(s / float(b - a))


static func peak(x: PackedFloat64Array, a: int = 0, b: int = -1) -> float:
	if b < 0:
		b = x.size()
	var p: float = 0.0
	for i: int in range(clampi(a, 0, x.size()), clampi(b, 0, x.size())):
		p = maxf(p, absf(x[i]))
	return p


static func mean(x: PackedFloat64Array) -> float:
	if x.is_empty():
		return 0.0
	var s: float = 0.0
	for v: float in x:
		s += v
	return s / float(x.size())


## RMS (dB) de cada bloco de `ms` (sem sobreposicao).
static func block_db(x: PackedFloat64Array, rate: int, ms: float) -> PackedFloat64Array:
	var n: int = maxi(1, int(rate * ms / 1000.0))
	var out: PackedFloat64Array = PackedFloat64Array()
	var i: int = 0
	while i + n <= x.size():
		out.append(db(rms(x, i, i + n)))
		i += n
	return out


## Nivel ativo (dB): energia media dos blocos de 10 ms que ficam ate 20 dB abaixo do
## bloco mais alto (porta relativa, como a do loudness EBU; a cauda baixa nao conta).
static func active_level_db(x: PackedFloat64Array, rate: int) -> float:
	var n: int = maxi(1, int(rate * 0.01))
	var e: PackedFloat64Array = PackedFloat64Array()
	var i: int = 0
	var top: float = 0.0
	while i + n <= x.size():
		var r: float = rms(x, i, i + n)
		e.append(r * r)
		top = maxf(top, r * r)
		i += n
	if top <= 0.0:
		return FLOOR_DB
	var gate: float = top * pow(10.0, -20.0 / 10.0)
	var s: float = 0.0
	var k: int = 0
	for v: float in e:
		if v >= gate:
			s += v
			k += 1
	return 10.0 * log(s / float(k)) / log(10.0)


## Tempo (s) do inicio do bloco de 10 ms mais alto.
static func loudest_block_time(x: PackedFloat64Array, rate: int) -> float:
	var e: PackedFloat64Array = block_db(x, rate, 10.0)
	var best: int = 0
	for i: int in e.size():
		if e[i] > e[best]:
			best = i
	return float(best) * 0.01


## Silencio inicial (s): ate a primeira amostra acima de `thr_db` dBFS.
static func leading_silence(x: PackedFloat64Array, rate: int, thr_db: float = -50.0) -> float:
	var thr: float = db_to_linear(thr_db)
	for i: int in x.size():
		if absf(x[i]) > thr:
			return float(i) / float(rate)
	return float(x.size()) / float(rate)


## Maior queda (dB) entre blocos de 10 ms consecutivos, do bloco mais alto ate o fim
## (cada bloco com piso em `floor_db`): uma queda enorme = corte seco no meio do decaimento.
static func max_block_drop(x: PackedFloat64Array, rate: int, floor_db: float = -70.0) -> float:
	var e: PackedFloat64Array = block_db(x, rate, 10.0)
	var best: int = 0
	for i: int in e.size():
		if e[i] > e[best]:
			best = i
	var worst: float = 0.0
	for i: int in range(best, e.size() - 1):
		worst = maxf(worst, maxf(e[i], floor_db) - maxf(e[i + 1], floor_db))
	return worst


## Residuo espectral (dB): nos quadros altos (Hann 1024, passo 512), energia fora dos 12 bins
## mais fortes da faixa 150 Hz-15 kHz sobre a energia da faixa; mediana dos quadros.
## Seno puro ~ -60 dB; soma de 3 senos ~ -37 dB; ruido/gravacao com corpo real > -30 dB.
static func spectral_residual_db(x: PackedFloat64Array, rate: int) -> float:
	var starts: Array[int] = []
	var levels: PackedFloat64Array = PackedFloat64Array()
	var i: int = 0
	while i + FFT_N <= x.size():
		starts.append(i)
		levels.append(rms(x, i, i + FFT_N))
		i += FFT_HOP
	if starts.is_empty():
		return FLOOR_DB
	var top: float = 0.0
	for v: float in levels:
		top = maxf(top, v)
	var gate: float = top * db_to_linear(-LOUD_FRAME_DB)
	var b0: int = int(BAND_LO_HZ * FFT_N / rate)
	var b1: int = mini(int(BAND_HI_HZ * FFT_N / rate), FFT_N / 2)
	var win: PackedFloat64Array = PackedFloat64Array()
	win.resize(FFT_N)
	for k: int in FFT_N:
		win[k] = 0.5 - 0.5 * cos(TAU * float(k) / float(FFT_N - 1))
	var vals: Array[float] = []
	for f: int in starts.size():
		if levels[f] < gate:
			continue
		var re: PackedFloat64Array = PackedFloat64Array()
		var im: PackedFloat64Array = PackedFloat64Array()
		re.resize(FFT_N)
		im.resize(FFT_N)
		for k: int in FFT_N:
			re[k] = x[starts[f] + k] * win[k]
		_fft(re, im)
		var pw: Array[float] = []
		var total: float = 0.0
		for k: int in range(b0, b1):
			var p: float = re[k] * re[k] + im[k] * im[k]
			pw.append(p)
			total += p
		if total <= 0.0:
			continue
		pw.sort()
		var rest: float = 0.0
		for k: int in maxi(0, pw.size() - TOP_BINS):
			rest += pw[k]
		vals.append(10.0 * log(maxf(rest / total, 1e-12)) / log(10.0))
	if vals.is_empty():
		return FLOOR_DB
	vals.sort()
	return vals[vals.size() / 2]


## FFT radix-2 in place (N potencia de 2).
static func _fft(re: PackedFloat64Array, im: PackedFloat64Array) -> void:
	var n: int = re.size()
	var j: int = 0
	for i: int in range(1, n):
		var bit: int = n >> 1
		while j & bit:
			j ^= bit
			bit >>= 1
		j |= bit
		if i < j:
			var t: float = re[i]
			re[i] = re[j]
			re[j] = t
			t = im[i]
			im[i] = im[j]
			im[j] = t
	var size: int = 2
	while size <= n:
		var half: int = size >> 1
		var ang: float = -TAU / float(size)
		for start: int in range(0, n, size):
			for k: int in half:
				var c: float = cos(ang * k)
				var s: float = sin(ang * k)
				var a: int = start + k
				var b: int = a + half
				var tr: float = re[b] * c - im[b] * s
				var ti: float = re[b] * s + im[b] * c
				re[b] = re[a] - tr
				im[b] = im[a] - ti
				re[a] += tr
				im[a] += ti
		size <<= 1
