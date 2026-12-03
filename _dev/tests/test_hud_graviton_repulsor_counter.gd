extends SceneTree

# Contador de ataques do Gráviton e do Repulsor no HUD, igual ao da Perfuração e
# do Ricochete: o player avisa a cada ataque, o ícone mostra o número do próximo
# ataque (1/2/3) e fica branco + número amarelo quando o próximo dispara.
# L1: a cada 3 ataques. L2+: a cada 2.

var failures: int = 0
var _got: Dictionary = {}


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var player: Node2D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(600, 500)
	world.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	for i in 3:
		await process_frame

	for kind in ["graviton", "repulsor"]:
		var sig: String = kind + "_counter_changed"
		check(player.has_signal(sig), "player tem o sinal %s" % sig)
		var icon_name: String = kind + "_counter_icon"
		check(icon_name in hud, "HUD tem %s" % icon_name)
		if not (player.has_signal(sig) and icon_name in hud):
			continue
		var icon: Control = hud.get(icon_name)
		var label: Label = icon.get_node("CountLabel")
		check(not icon.visible, "%s: escondido sem o upgrade" % kind)

		# Player emite a cada ataque e o HUD acompanha (L1 = a cada 3).
		player.set(kind + "_level", 1)
		player.set("_%s_shot_counter" % kind, 0)
		_got[kind] = []
		player.connect(sig, func(c: int, l: int) -> void: _got[kind].append([c, l]))
		for i in 3:
			player._release_arrow()
		check(_got[kind] == [[1, 1], [2, 1], [0, 1]],
			"%s L1: emite 1, 2 e zera no 3º ataque (veio %s)" % [kind, _got[kind]])
		check(icon.visible, "%s: ícone aparece com o upgrade" % kind)
		check(label.text == "1", "%s: depois de disparar mostra 1 (veio %s)" % [kind, label.text])

		hud.call("_on_%s_counter_changed" % kind, 2, 1)
		check(label.text == "3" and icon.modulate.r > 0.95, "%s L1: 3º ataque iminente fica em destaque" % kind)
		hud.call("_on_%s_counter_changed" % kind, 1, 1)
		check(icon.modulate.r < 0.9, "%s L1: 2º ataque ainda cinza" % kind)
		hud.call("_on_%s_counter_changed" % kind, 1, 2)
		check(label.text == "2" and icon.modulate.r > 0.95, "%s L2: 2º ataque já é o que dispara" % kind)
		hud.call("_on_%s_counter_changed" % kind, 0, 0)
		check(not icon.visible, "%s: nível 0 esconde" % kind)
		player.set(kind + "_level", 0)

		# Comprar já mostra o contador (antes do 1º ataque), igual à Perfuração.
		player.apply_upgrade(kind)
		check(icon.visible and label.text == "1", "%s: aparece na compra" % kind)
		# Começo da wave zera e o HUD acompanha.
		player._release_arrow()
		player.call("reset_%s_counter" % kind)
		check(label.text == "1", "%s: reset da wave volta pra 1 (veio %s)" % [kind, label.text])
		player.set(kind + "_level", 0)
		hud.call("_on_%s_counter_changed" % kind, 0, 0)

	# Entram no fade de "player embaixo do HUD", como os outros contadores.
	var fade: Array = hud._fadeable_icons()
	check(fade.has(hud.get("graviton_counter_icon")) and fade.has(hud.get("repulsor_counter_icon")),
		"contadores novos ficam translúcidos com o player embaixo")

	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
