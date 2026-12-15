extends "res://tests/_support/playlist.gd"
## D-124: dados da playlist (playlist.tres), conferencia com CREDITOS.md, importacao dos OGG
## (streaming, sem loop) e creditos de atribuicao (README e tela de Opcoes).
## Contrato: tests/CONTRATO_playlist_d124.md (secoes 1, 5 e 6).

const FIELDS: PackedStringArray = ["id", "file", "title", "author", "source_url", "license", "bpm",
	"first_beat_offset", "beats_per_bar", "gain_db", "attribution"]
const LICENSES: PackedStringArray = ["CC0", "CC-BY"]
const BANNED_IN_LICENSE: PackedStringArray = ["NC", "ND", "SA"]


func _tracks() -> Array:
	var p: Resource = playlist()
	if p == null:
		return []
	return p.get("tracks") as Array


func test_playlist_tem_as_oito_faixas() -> void:
	var tr: Array = _tracks()
	assert_eq(tr.size(), 8, "playlist.tres lista as 8 faixas")
	var ids: PackedStringArray = PackedStringArray()
	for t: Variant in tr:
		var o: Object = t as Object
		if o == null:
			fail_test("faixa nula na playlist")
			return
		for f: String in FIELDS:
			if not need_prop(o, f):
				return
		ids.append(str(o.get("id")))
	for id: String in EXPECTED_IDS:
		assert_has(ids, id, "faixa '%s' na playlist" % id)
	var seen: Dictionary = {}
	for id: String in ids:
		assert_false(seen.has(id), "id unico: %s" % id)
		seen[id] = true


func test_campos_de_cada_faixa() -> void:
	var p: Resource = playlist()
	if p == null:
		return
	for t: Variant in _tracks():
		var o: Object = t as Object
		var id: String = str(o.get("id"))
		var file: Variant = o.get("file")
		assert_eq(typeof(file), TYPE_STRING, "%s: file e um caminho (String), nao um stream pre-carregado" % id)
		var path: String = str(file)
		assert_true(path.begins_with(MUSIC_DIR) and path.ends_with(".ogg"), "%s: file em %s*.ogg" % [id, MUSIC_DIR])
		assert_eq(path.get_file().get_basename(), id, "%s: id = nome do arquivo sem extensao" % id)
		assert_true(FileAccess.file_exists(path), "%s: arquivo existe" % id)
		assert_ne(str(o.get("title")).strip_edges(), "", "%s: titulo" % id)
		assert_ne(str(o.get("author")).strip_edges(), "", "%s: autor" % id)
		assert_true(str(o.get("source_url")).begins_with("https://opengameart.org/"), "%s: source_url do OpenGameArt" % id)
		assert_has(LICENSES, str(o.get("license")), "%s: licenca CC0 ou CC-BY" % id)
		assert_between(float(o.get("bpm")), 60.0, 200.0, "%s: bpm" % id)
		var spb: float = 60.0 / float(o.get("bpm"))
		assert_between(float(o.get("first_beat_offset")), 0.0, spb * 4.0, "%s: first_beat_offset dentro de um compasso" % id)
		assert_between(float(o.get("gain_db")), -12.0, 12.0, "%s: gain_db" % id)
		assert_eq(int(o.get("beats_per_bar")), 3 if id == MOONLIGHT else 4, "%s: beats_per_bar (3 so na Moonlight Sonata)" % id)
		# grade de ataques (subdivisao de musica.tres) com pelo menos 2 frames de fisica
		var sub: int = int(music_params().get("attack_subdivision"))
		assert_gte(spb / float(sub), 2.0 * frame_s(), "%s: grade >= 2 frames de fisica" % id)
		if str(o.get("license")) == "CC-BY":
			var at: String = str(o.get("attribution"))
			assert_true(at.contains(str(o.get("title"))) and at.contains(str(o.get("author"))) and at.contains(str(o.get("source_url"))),
				"%s: attribution CC-BY cita titulo, autor e link" % id)
			assert_true(at.contains("CC-BY") or at.contains("CC BY"), "%s: attribution cita a licenca" % id)
	var cf: float = float(p.get("crossfade_seconds"))
	assert_between(cf, 1.5, 3.0, "crossfade de cerca de 2 s, em dados")
	var vol: float = float(p.get("volume_db"))
	assert_between(vol, -30.0, 0.0, "volume_db da playlist")
	assert_lte(vol, float(music_params().get("volume_db")) + 0.01, "a playlist nunca e mais alta que o sintetizador (mixagem dos efeitos, D-080)")
	var ids: PackedStringArray = PackedStringArray()
	for t: Variant in _tracks():
		ids.append(str((t as Object).get("id")))
	assert_has(ids, str(p.get("menu_track_id")), "menu_track_id e uma faixa da lista")


func test_toda_faixa_do_disco_esta_na_lista() -> void:
	var files: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(MUSIC_DIR):
		if f.ends_with(".ogg"):
			files.append(f.get_basename())
	var ids: PackedStringArray = PackedStringArray()
	for t: Variant in _tracks():
		ids.append(str((t as Object).get("id")))
	for f: String in files:
		assert_has(ids, f, "o arquivo %s esta na playlist" % f)
	assert_eq(files.size(), ids.size(), "mesmo numero de arquivos e de faixas")


func test_dados_batem_com_o_creditos_md() -> void:
	var rows: Dictionary = credits_rows()
	for t: Variant in _tracks():
		var o: Object = t as Object
		var id: String = str(o.get("id"))
		assert_true(rows.has(id), "%s creditado no CREDITOS.md" % id)
		if not rows.has(id):
			continue
		var c: Array = rows[id]
		assert_true(str(c[1]).contains(str(o.get("title"))), "%s: titulo do CREDITOS contem o dos dados" % id)
		assert_true(str(c[2]).contains(str(o.get("author"))) or str(o.get("author")).contains(str(c[2])), "%s: autor" % id)
		assert_true(str(c[3]).begins_with(str(o.get("source_url"))), "%s: fonte" % id)
		var lic: String = str(c[4])
		assert_true(lic.contains("CC0") or lic.contains("CC-BY"), "%s: licenca livre (CC0 ou CC-BY)" % id)
		for bad: String in BANNED_IN_LICENSE:
			assert_false(lic.contains("-" + bad) or lic.contains(" " + bad + " "), "%s: sem %s (%s)" % [id, bad, lic])
		assert_true(lic.begins_with(str(o.get("license"))), "%s: licenca dos dados (%s) = a do CREDITOS (%s)" % [id, o.get("license"), lic])
		assert_eq(int(str(c[5]).to_int()), roundi(float(o.get("bpm"))), "%s: bpm dos dados = o do CREDITOS" % id)
		var off: float = str(c[6]).replace("~", "").replace("s", "").strip_edges().to_float()
		assert_almost_eq(float(o.get("first_beat_offset")), off, 0.03, "%s: first_beat_offset = 1a batida do CREDITOS" % id)
	assert_eq(rows.size(), _tracks().size(), "o CREDITOS.md nao tem faixa a mais nem a menos")


func test_ogg_importado_como_stream_sem_loop() -> void:
	for t: Variant in _tracks():
		var o: Object = t as Object
		var path: String = str(o.get("file"))
		var imp: String = path + ".import"
		assert_true(FileAccess.file_exists(imp), "%s: o .import fica no git (como os sons do jogo)" % path.get_file())
		if FileAccess.file_exists(imp):
			var txt: String = FileAccess.get_file_as_string(imp)
			assert_true(txt.contains("importer=\"oggvorbisstr\""), "%s: importer oggvorbisstr (streaming)" % path.get_file())
			assert_true(txt.contains("loop=false"), "%s: loop=false no .import" % path.get_file())
		var s: AudioStreamOggVorbis = load(path) as AudioStreamOggVorbis
		assert_not_null(s, "%s carrega como AudioStreamOggVorbis" % path.get_file())
		if s != null:
			assert_false(s.loop, "%s: sem loop (a playlist troca de faixa)" % path.get_file())
			assert_gt(s.get_length(), 60.0, "%s: faixa com mais de 1 minuto" % path.get_file())


func test_diretor_nao_pre_carrega_as_faixas() -> void:
	var src: String = FileAccess.get_file_as_string(DIRECTOR_SCRIPT)
	assert_false(src.contains("preload(\"res://assets/musica"), "music_director.gd nao faz preload das faixas (streaming sob demanda)")
	assert_false(src.contains("assets/musica/playlist"), "os caminhos das faixas vem dos dados, nao do diretor")


# --- creditos (D-124: atribuicao CC-BY) ----------------------------------------------

func test_readme_credita_cada_faixa_cc_by() -> void:
	var path: String = ProjectSettings.globalize_path("res://").path_join("../README.md").simplify_path()
	assert_true(FileAccess.file_exists(path), "README.md existe")
	var txt: String = FileAccess.get_file_as_string(path)
	var n: int = 0
	for t: Variant in _tracks():
		var o: Object = t as Object
		if str(o.get("license")) != "CC-BY":
			continue
		n += 1
		var id: String = str(o.get("id"))
		assert_true(txt.contains(str(o.get("title"))), "README: titulo de %s" % id)
		assert_true(txt.contains(str(o.get("author"))), "README: autor de %s" % id)
		assert_true(txt.contains(str(o.get("source_url"))), "README: link de %s" % id)
	assert_eq(n, 3, "tres faixas CC-BY (Epic Journey, Classic Modern, Menu Theme 2)")
	assert_true(txt.contains("CC-BY"), "README cita a licenca CC-BY")


func test_playlist_gera_o_texto_de_creditos() -> void:
	var p: Resource = playlist()
	if p == null or not need_method(p, "credits_text"):
		return
	var txt: String = str(p.call(&"credits_text"))
	for t: Variant in _tracks():
		var o: Object = t as Object
		assert_true(txt.contains(str(o.get("title"))) and txt.contains(str(o.get("author"))),
			"credits_text cita %s e o autor" % o.get("id"))
		if str(o.get("license")) == "CC-BY":
			assert_true(txt.contains(str(o.get("source_url"))), "credits_text traz o link de %s" % o.get("id"))
			assert_true(txt.contains("CC-BY"), "credits_text traz a licenca")


func test_tela_de_opcoes_mostra_os_creditos() -> void:
	var packed: PackedScene = need_scene(OPCOES)
	if packed == null:
		return
	var o: Node = packed.instantiate()
	if o.get("auto_navigate") != null:
		o.set("auto_navigate", false)
	add_child_autofree(o)
	await wait_physics_frames(2)
	for meth: String in ["get_credits_button", "get_credits_panel", "get_credits_text"]:
		if not need_method(o, meth):
			return
	var btn: BaseButton = o.call(&"get_credits_button") as BaseButton
	var panel: Control = o.call(&"get_credits_panel") as Control
	assert_not_null(btn, "botao Creditos")
	assert_not_null(panel, "painel de creditos")
	if btn == null or panel == null:
		return
	assert_false(panel.visible, "o painel de creditos comeca fechado")
	btn.pressed.emit()
	await wait_physics_frames(2)
	assert_true(panel.is_visible_in_tree(), "apertar Creditos abre o painel")
	var txt: String = str(o.call(&"get_credits_text"))
	for t: Variant in _tracks():
		var tr: Object = t as Object
		if str(tr.get("license")) == "CC-BY":
			assert_true(txt.contains(str(tr.get("title"))) and txt.contains(str(tr.get("author"))) and txt.contains(str(tr.get("source_url"))),
				"creditos na tela: %s (titulo, autor, link)" % tr.get("id"))
