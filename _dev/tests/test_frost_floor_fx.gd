extends SceneTree

# Geada animada: a área nevada (IceSlowArea e campo da Brisa Gelada) nasce do
# centro pra fora, tem cintilantes e derrete das pontas pro centro. Só visual:
# o slow continua pegando desde o primeiro frame.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _fx_of(area: Node) -> Node:
	for c in area.get_children():
		if c is FrostFloorFx:
			return c
	return null


func _tile_at(fx: Node, off: Vector2) -> Sprite2D:
	for s in fx.tiles():
		if (s as Sprite2D).position == off:
			return s
	return null


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	root.get_node("GameState").dev_godmode = false
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	# Carrega as cenas ANTES e deixa passar uns frames: o primeiro frame depois de
	# um load() vem com o tempo de carregamento no delta e adiantaria as animações.
	var area_scene: PackedScene = load("res://scenes/skills/ice_slow_area.tscn")
	var field_scene: PackedScene = load("res://scenes/skills/frostwisp_field.tscn")
	for i in 3:
		await process_frame

	# --- IceSlowArea (flecha L2 / mago / torre) ---
	var area: Area2D = area_scene.instantiate()
	area.lifetime = 1.6
	area.fade_duration = 0.6
	world.add_child(area)
	var fx: Node = _fx_of(area)
	check(fx != null, "IceSlowArea tem FrostFloorFx")
	if fx == null:
		print("FAILURES: ", failures)
		quit(1)
		return
	check(fx.tiles().size() == 13, "13 tiles de geada")
	var center: Sprite2D = _tile_at(fx, Vector2(0, 0))
	var tip: Sprite2D = _tile_at(fx, Vector2(0, -32))
	check(center != null and tip != null, "tem tile do centro e da ponta")
	check(tip.scale.x < 0.05, "ponta começa invisível (escala 0)")
	var shapes: int = 0
	for c in area.get_children():
		if c is CollisionShape2D:
			shapes += 1
	check(shapes == 13, "colisão inteira desde o spawn (gameplay igual)")
	check(fx.burst_particles() != null and fx.burst_particles().one_shot, "lufada de cristais no impacto")

	await _wait(0.1)
	check(center.scale.x > tip.scale.x + 0.2, "centro cresce antes da ponta (espalha do centro)")

	await _wait(0.45)
	var all_grown: bool = true
	for s in fx.tiles():
		if absf((s as Sprite2D).scale.x - 1.0) > 0.02:
			all_grown = false
	check(all_grown, "todos os tiles assentam em escala 1")
	# Franja: geada fraca nos "degraus" da borda do losango (só visual, sem colisão).
	var fringe: Array = fx.fringe()
	check(fringe.size() == 8, "8 franjas nos degraus do losango (tem %d)" % fringe.size())
	var fringe_ok: bool = not fringe.is_empty()
	for f in fringe:
		var fs: Sprite2D = f
		if fs.scale.x >= 1.0 or fs.scale.x < 0.3 or fs.modulate.a >= center.modulate.a:
			fringe_ok = false
	check(fringe_ok, "franja menor e mais transparente que a geada")
	var notch: bool = false
	for f in fringe:
		if (f as Sprite2D).position.distance_to(Vector2(16, -32)) < 8.0:
			notch = true
	check(notch, "franja no degrau entre a ponta de cima e o anel")
	check(fx.sparkle_particles() != null and fx.sparkle_particles().emitting, "cintilantes ligados enquanto dura")

	# Derretimento começa em 1.0s (1.6 − 0.6). Em ~1.25s as pontas já sumiram mais que o centro.
	await _wait(0.7)
	check(tip.modulate.a < center.modulate.a - 0.1, "derrete das pontas pro centro")
	check(not fx.sparkle_particles().emitting, "cintilantes param no derretimento")
	check(is_equal_approx(area.modulate.a, 1.0), "área não usa mais o fade do nó inteiro")

	# --- Campo da Brisa Gelada ---
	var field: Area2D = field_scene.instantiate()
	world.add_child(field)
	var ffx: Node = _fx_of(field)
	check(ffx != null, "campo da Brisa Gelada tem FrostFloorFx")
	if ffx != null:
		check(ffx.tiles().size() == 23, "23 tiles na Brisa Gelada")

	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
