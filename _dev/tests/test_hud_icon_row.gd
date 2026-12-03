extends SceneTree

# Fileira de ícones de skill/contador: os visíveis se alinham da esquerda pra
# direita, sem buraco, na ordem elemental → mobilidade → contadores.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	create_timer(20.0).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var fwm := Node.new()
	fwm.add_to_group("wave_manager")
	world.add_child(fwm)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await process_frame

	var x0: float = hud.ICON_ROW_X0
	var step: float = hud.ICON_ROW_STEP
	hud.graviton_counter_icon.visible = true
	await process_frame
	check(is_equal_approx(hud.graviton_counter_icon.offset_left, x0), "só o Gráviton: vai pro 1º lugar (%.0f)" % hud.graviton_counter_icon.offset_left)
	var w: float = hud.graviton_counter_icon.offset_right - hud.graviton_counter_icon.offset_left
	check(is_equal_approx(w, 76.0), "largura preservada (%.0f)" % w)

	hud.perfurante_counter_icon.visible = true
	await process_frame
	check(is_equal_approx(hud.perfurante_counter_icon.offset_left, x0) and is_equal_approx(hud.graviton_counter_icon.offset_left, x0 + step), "Perfurante entra antes, Gráviton passa pro 2º")

	hud.fire_skill_icon.visible = true
	hud.esquivando_skill_icon.visible = true
	await process_frame
	var order := [hud.fire_skill_icon, hud.esquivando_skill_icon, hud.perfurante_counter_icon, hud.graviton_counter_icon]
	var ok := true
	for i in order.size():
		ok = ok and is_equal_approx(order[i].offset_left, x0 + step * i)
	check(ok, "4 ícones lado a lado: elemental, esquivando, perfurante, gráviton")

	hud.fire_skill_icon.visible = false
	await process_frame
	check(is_equal_approx(hud.esquivando_skill_icon.offset_left, x0) and is_equal_approx(hud.graviton_counter_icon.offset_left, x0 + step * 2), "sumiu um: os outros andam pra esquerda")

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
