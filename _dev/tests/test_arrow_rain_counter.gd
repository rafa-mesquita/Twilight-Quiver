extends SceneTree

var failures: int = 0
var casts: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)

func _on_cast(_c: Vector2) -> void:
	casts += 1

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	await process_frame
	p._diamond_upgrade_id = ""
	p.arrow_rain_cast.connect(_on_cast)

	check(p.get_upgrade_count("arrow_rain") == 0, "começa sem")
	p.apply_upgrade("arrow_rain")
	check(p.get_upgrade_count("arrow_rain") == 1, "L1")
	# Gatilho 4/4/3/2 (L1-L4).
	for i in 3:
		p._release_arrow()
	check(casts == 0 and p._arrow_rain_counter == 3, "L1: 3 ataques sem chuva")
	p._release_arrow()
	check(casts == 1 and p._arrow_rain_counter == 0, "L1: a cada 4")
	p.apply_upgrade("arrow_rain")
	for i in 3:
		p._release_arrow()
	check(casts == 1 and p._arrow_rain_counter == 3, "L2: 3 ataques sem chuva")
	# Subir de nível com contador alto: L2 (limiar 4) com contador 3 -> L3 (limiar 3)
	p.apply_upgrade("arrow_rain")
	check(p.arrow_rain_level == 3, "L3")
	p._release_arrow()
	check(casts == 2 and p._arrow_rain_counter == 0, "subiu de nível com contador alto: próximo ataque solta e zera")
	for i in 3:
		p._release_arrow()
	check(casts == 3, "L3: a cada 3")
	p.apply_upgrade("arrow_rain")
	p._release_arrow()
	check(casts == 3 and p._arrow_rain_counter == 1, "L4: 1 ataque sem chuva")
	p._release_arrow()
	check(casts == 4, "L4: a cada 2")
	for i in 2:
		p._release_arrow()
	check(casts == 5, "L4: a cada 2 de novo")
	for i in 9:
		p.apply_upgrade("arrow_rain")
	check(p.arrow_rain_level == 4, "capa em 4")

	# Tilisko não conta
	p.reset_arrow_rain_counter()
	p._release_arrow()
	var before: int = p._arrow_rain_counter
	p.tilisko_level = 1
	p._fire_tilisko_shots(Vector2.RIGHT, false, false, false, false, [])
	check(p._arrow_rain_counter == before, "Tilisko não conta")

	p.reset_arrow_rain_counter()
	check(p._arrow_rain_counter == 0, "reset")
	check("arrow_rain" in p.DIAMOND_ELIGIBLE, "diamante pode sortear")
	check(p._DIAMOND_EXCLUSIVE_GROUPS.any(func(g): return "arrow_rain" in g and "multi_arrow" in g), "grupo exclusivo do diamante")

	print("RESULT failures=", failures)
	quit(1 if failures > 0 else 0)
