extends SceneTree

# Mensagem de vitória da wave 21 (scripts/ui/victory_overlay.gd) + modo
# comemoração do autoload Confetti.

const _CSV_PATH: String = "res://assets/i18n/translations.csv"
const _KEYS: Array[String] = [
	"HUD_VICTORY_TITLE", "HUD_VICTORY_BODY", "HUD_VICTORY_QUESTION", "HUD_VICTORY_END", "COMMON_CONTINUE",
]

var failures: int = 0
var _choices: Array = []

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

func _initialize() -> void:
	var script: GDScript = load("res://scripts/ui/victory_overlay.gd")
	check(script != null, "victory_overlay.gd carrega")
	if script == null:
		print("FAILURES: ", failures)
		quit(1)
		return
	var ov: Control = script.new()
	root.add_child(ov)
	ov.chosen.connect(func(keep: bool) -> void: _choices.append(keep))
	var cont: Button = ov.continue_button
	var end: Button = ov.end_button
	check(cont != null and end != null, "tem botões Continuar e Terminar aqui")
	check(cont.custom_minimum_size.x > end.custom_minimum_size.x * 1.8 and cont.custom_minimum_size.y > end.custom_minimum_size.y * 1.8, "Continuar bem maior que Terminar aqui")
	check(cont.text == "COMMON_CONTINUE" and end.text == "HUD_VICTORY_END", "botões usam keys de tradução")
	cont.pressed.emit()
	end.pressed.emit()
	check(_choices == [true, false], "Continuar -> chosen(true); Terminar aqui -> chosen(false)")
	ov.queue_free()
	for k in _KEYS:
		check(_csv_has(k), "key com 4 traduções: %s" % k)
	# Confetti: modo comemoração liga os emissores mesmo fora do aniversário.
	var confetti: Node = root.get_node_or_null("Confetti")
	check(confetti != null and confetti.has_method("set_celebrating"), "Confetti.set_celebrating existe")
	if confetti != null and confetti.has_method("set_celebrating"):
		var birthday: bool = BirthdayEvent.is_party_active_for_current_user()
		confetti.set_celebrating(true)
		var all_on: bool = true
		for p in confetti.get_children():
			if p is CPUParticles2D and not p.emitting:
				all_on = false
		check(all_on, "comemoração liga todos os emissores")
		confetti.set_celebrating(false)
		var back: bool = true
		for p in confetti.get_children():
			if p is CPUParticles2D and p.emitting != birthday:
				back = false
		check(back, "fim da comemoração volta ao estado do aniversário")
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
