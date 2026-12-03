extends SceneTree

# Ícones da HUD (skill, contador Ricochete/Perfurante, dash, ouro...) ficam
# translúcidos quando o player passa por baixo deles — igual à barra de HP. A troca
# de cor do ícone (cinza/branco do contador) não pode desfazer a transparência.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var player: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await _frames(2)

	var icon: Control = hud.ricochete_counter_icon
	hud._on_ricochet_counter_changed(0, 1)
	check(icon.visible, "contador do Ricochete visível")
	await _frames(1)  # a fileira de ícones se reorganiza no fim do frame
	var r: Rect2 = icon.get_global_rect()

	# Player longe do ícone: opaco.
	player.global_position = Vector2(960, 700)
	await create_timer(1.0).timeout
	check(icon.modulate.a > 0.95, "player longe: ícone opaco (%.2f)" % icon.modulate.a)

	# Player embaixo do ícone (sem câmera: coordenada do mundo = da tela).
	player.global_position = r.get_center() + Vector2(0, 20)
	await create_timer(1.0).timeout
	check(icon.modulate.a < 0.6, "player embaixo: ícone translúcido (%.2f)" % icon.modulate.a)

	# Contador muda (troca a cor do ícone) com o player embaixo: continua translúcido.
	hud._on_ricochet_counter_changed(2, 1)
	await _frames(1)
	check(icon.modulate.a < 0.6, "troca de cor não desfaz a transparência (%.2f)" % icon.modulate.a)
	check(icon.modulate.r > 0.95, "troca de cor aplicada (branco = iminente)")

	# Ícone que aparece com o player já embaixo entra translúcido.
	var dash: Control = hud.dash_cd_bar
	dash.visible = false
	var pr: Control = hud.perfurante_counter_icon
	hud._on_ricochet_counter_changed(0, 0)  # some o Ricochete
	hud._on_perfuracao_counter_changed(0, 1)
	await create_timer(1.0).timeout
	check(pr.visible and pr.modulate.a < 0.6, "ícone que aparece com player embaixo já entra translúcido (%.2f)" % pr.modulate.a)

	# Player sai: volta a ficar opaco.
	player.global_position = Vector2(960, 700)
	await create_timer(1.0).timeout
	check(pr.modulate.a > 0.95, "player saiu: ícone volta opaco (%.2f)" % pr.modulate.a)

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
