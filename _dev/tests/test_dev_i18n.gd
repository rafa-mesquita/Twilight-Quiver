extends SceneTree

# Toda key DEV_* usada pelo painel de dev existe no CSV (4 idiomas, placeholders iguais).

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _scan(path: String, re: RegEx, out: Dictionary) -> void:
	if not FileAccess.file_exists(path):
		return
	var txt := FileAccess.get_file_as_string(path)
	for m in re.search_all(txt):
		out[m.get_string(1)] = true


func _count(s: String, token: String) -> int:
	return s.split(token).size() - 1


func _initialize() -> void:
	var re := RegEx.new()
	re.compile("\"(DEV_[A-Z0-9_]+)\"")
	var found := {}
	_scan("res://scripts/ui/dev_panel.gd", re, found)
	var d := DirAccess.open("res://scripts/ui/dev")
	if d != null:
		for fn in d.get_files():
			if fn.ends_with(".gd"):
				_scan("res://scripts/ui/dev/" + fn, re, found)
	check(found.size() > 0, "achou keys DEV_* nos scripts (%d)" % found.size())

	var f := FileAccess.open("res://assets/i18n/translations.csv", FileAccess.READ)
	var rows := {}
	while not f.eof_reached():
		var r := f.get_csv_line()
		if r.size() > 0:
			rows[r[0]] = r

	for k in found.keys():
		var ok: bool = rows.has(k) and rows[k].size() >= 5
		if ok:
			for i in range(1, 5):
				if String(rows[k][i]).strip_edges() == "":
					ok = false
		check(ok, "CSV key %s com 4 colunas" % k)
		if ok:
			var same := true
			for tok in ["%s", "%d"]:
				var n := _count(String(rows[k][1]), tok)
				for i in range(2, 5):
					if _count(String(rows[k][i]), tok) != n:
						same = false
			check(same, "placeholders iguais em %s" % k)

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
