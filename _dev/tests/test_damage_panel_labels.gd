extends SceneTree

# Painel de dano (TAB): toda fonte de dano do player precisa de nome traduzido.
# Fonte sem entrada em SOURCE_LABELS aparece crua no painel (ex.: "stone_arrow").
# Varre os scripts atrás de notify_damage_dealt_by_source(..., "id") literais.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _collect_ids(dir_path: String, re: RegEx, out: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_collect_ids(dir_path.path_join(sub), re, out)
	for f in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		var path: String = dir_path.path_join(f)
		var text: String = FileAccess.get_file_as_string(path)
		for m in re.search_all(text):
			out[m.get_string(1)] = path


func _initialize() -> void:
	TranslationServer.set_locale("pt_BR")
	var labels: Dictionary = (load("res://scripts/ui/damage_panel.gd") as GDScript).get_script_constant_map()["SOURCE_LABELS"]
	var re := RegEx.new()
	re.compile("notify_damage_dealt_by_source\\([^,\\n]+,\\s*\"([a-z_]+)\"")
	var ids: Dictionary = {}
	_collect_ids("res://scripts", re, ids)
	check(ids.size() > 3, "achou fontes de dano nos scripts (%d)" % ids.size())
	for id in ids:
		check(labels.has(id), "fonte '%s' (%s) tem nome no painel" % [id, ids[id]])
		if labels.has(id):
			var key: String = labels[id]
			check(TranslationServer.translate(key) != key, "chave %s traduzida" % key)
	check(labels.has("stone_arrow") and TranslationServer.translate(labels["stone_arrow"]) != labels["stone_arrow"], "stone_arrow com nome traduzido")

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
