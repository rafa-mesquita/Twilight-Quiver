extends SceneTree

# 5 cliques rápidos no número da versão (só no menu principal) pedem o código
# de acesso ao dev mode. Keys de tradução do modal no CSV.

const _CSV_PATH: String = "res://assets/i18n/translations.csv"
const _KEYS: Array[String] = ["MENU_DEV_CODE_TITLE", "MENU_DEV_CODE_PLACEHOLDER", "MENU_DEV_CODE_INVALID"]

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _csv_has(key: String) -> bool:
	var f := FileAccess.open(_CSV_PATH, FileAccess.READ)
	if f == null:
		return false
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if row.size() >= 5 and row[0] == key:
			for i in range(1, 5):
				if row[i].strip_edges() == "":
					return false
			return true
	return false


func _make(show_help: bool) -> Node:
	var vl: Node = load("res://scenes/ui/version_label.tscn").instantiate()
	vl.show_help = show_help
	root.add_child(vl)
	return vl


func _initialize() -> void:
	var menu_vl: Node = _make(true)
	var hits: Array = [0]
	menu_vl.secret_unlocked_requested.connect(func() -> void: hits[0] += 1)
	for t in [0, 300, 600, 900, 1200]:
		menu_vl.register_tap(t)
	check(hits[0] == 1, "5 cliques em 1.2s pedem o código (%d)" % hits[0])
	for t in [10000, 10600, 11200, 11800, 12400]:
		menu_vl.register_tap(t)
	check(hits[0] == 1, "5 cliques espalhados em 2.4s não pedem (%d)" % hits[0])
	for t in [20000, 20100, 20200, 20300]:
		menu_vl.register_tap(t)
	check(hits[0] == 1, "4 cliques não bastam (%d)" % hits[0])
	menu_vl.register_tap(20400)
	check(hits[0] == 2, "o 5º clique dentro da janela pede de novo (%d)" % hits[0])

	await process_frame  # _ready dos nós adicionados no _initialize roda no 1º frame
	var label: Control = menu_vl.get_node("Row/Version")
	check(label.mouse_filter == Control.MOUSE_FILTER_STOP, "número da versão recebe clique")

	var other_vl: Node = _make(false)
	var other_hits: Array = [0]
	other_vl.secret_unlocked_requested.connect(func() -> void: other_hits[0] += 1)
	for t in [0, 100, 200, 300, 400]:
		other_vl.register_tap(t)
	check(other_hits[0] == 0, "fora do menu principal os cliques não fazem nada")
	var other_label: Control = other_vl.get_node("Row/Version")
	check(other_label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "fora do menu o número não engole clique")

	for k in _KEYS:
		check(_csv_has(k), "CSV tem %s nos 4 idiomas" % k)

	# Menu de verdade: cliques secretos abrem o modal; código errado avisa e
	# limpa, sem gravar nada (só confere o caminho falho — o código real não
	# entra em teste).
	menu_vl.queue_free()
	other_vl.queue_free()
	var menu: Control = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.nickname_prompt.visible = false
	var mvl: Node = menu.get_node("VersionLabel")
	for t in [0, 100, 200, 300, 400]:
		mvl.register_tap(t)
	check(menu.dev_code_prompt.visible, "5 cliques no menu abrem o modal do código")
	menu.dev_code_input.text = "CODIGO-ERRADO"
	var ok: bool = menu._submit_dev_code(menu.dev_code_input.text)
	check(not ok, "código errado é recusado")
	check(menu.dev_code_prompt.visible and menu.dev_code_input.text == "", "modal continua aberto e o campo é limpo")
	check(menu.dev_code_error.modulate.a > 0.9, "mostra Código inválido")
	# Review I2: Enter com código errado não pode deixar o campo "morto" — dá
	# pra digitar de novo na hora.
	menu.dev_code_input.grab_focus()
	menu.dev_code_input.edit()
	menu.dev_code_input.text = "ERRADO"
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	await process_frame
	await process_frame
	check(menu.dev_code_input.text == "" and menu.dev_code_input.is_editing(), "depois de Enter errado o campo continua digitável")
	menu._close_dev_code_prompt()
	check(not menu.dev_code_prompt.visible, "modal fecha")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
