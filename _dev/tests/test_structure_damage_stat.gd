extends SceneTree

# O atributo Dano do player (arrow_damage_multiplier) multiplica o dano de todas
# as estruturas que causam dano: Torre de Flechas, Obelisco, Barricada e Glacial.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_enemy(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 1000.0\nvar taken: float = 0.0\nvar speed: float = 50.0\nfunc take_damage(a: float) -> void:\n\thp -= a\n\ttaken += a\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	return e

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var ps := GDScript.new()
	ps.source_code = "extends Node2D\nvar is_dead: bool = false\nvar arrow_damage_multiplier: float = 2.0\n"
	ps.reload()
	var player := Node2D.new()
	player.set_script(ps)
	player.add_to_group("player")
	world.add_child(player)
	player.global_position = Vector2(-5000, -5000)
	await process_frame

	# Obelisco L2: raio de 22 → 44 com Dano x2.
	var ob: Node2D = load("res://scenes/world/structures/lightning_obelisk.tscn").instantiate()
	world.add_child(ob)
	ob.global_position = Vector2.ZERO
	ob.set_level(2)
	var e1 := make_enemy(world, Vector2(100, 0))
	await process_frame
	ob._cast_bolt()
	check(is_equal_approx(e1.taken, 44.0), "obelisco: raio 22 vira 44 com Dano x2 (veio %s)" % e1.taken)
	ob.queue_free()
	e1.queue_free()
	await process_frame

	# Barricada L2: espinhos 8/s → 16/s (1 tick de 0,5s = 8).
	var bar: Node2D = load("res://scenes/world/structures/thorn_barricade.tscn").instantiate()
	world.add_child(bar)
	bar.global_position = Vector2(2000, 0)
	bar.set_level(2)
	var e2 := make_enemy(world, Vector2(2000, -5))
	await process_frame
	bar._structure_process(0.5)
	check(is_equal_approx(e2.taken, 8.0), "barricada: espinho 8/s vira 16/s com Dano x2 (tick 0,5s = %s)" % e2.taken)
	bar.queue_free()
	e2.queue_free()
	await process_frame

	# Glacial L2: cristal de 3 → 6.
	var ft: Node2D = load("res://scenes/world/structures/frost_tower.tscn").instantiate()
	world.add_child(ft)
	ft.global_position = Vector2(4000, 0)
	ft.set_level(2)
	make_enemy(world, Vector2(4100, 0))
	await process_frame
	ft._cd = 0.0
	ft._structure_process(0.016)
	var crystal_dmg: float = -1.0
	for ch in world.get_children():
		if ch.has_method("_hit") and not ch.is_queued_for_deletion():
			crystal_dmg = float(ch.damage)
	check(is_equal_approx(crystal_dmg, 6.0), "glacial: cristal 3 vira 6 com Dano x2 (veio %s)" % crystal_dmg)

	# Torre de Flechas L2: 80% da flecha (25) = 20 → 40 com Dano x2.
	var tw: Node2D = load("res://scenes/world/structures/arrow_tower.tscn").instantiate()
	world.add_child(tw)
	tw.global_position = Vector2(6000, 0)
	tw.set_level(2)
	var e4 := make_enemy(world, Vector2(6100, 0))
	await process_frame
	var before: Array = world.get_children()
	tw._fire_arrow(tw.muzzle_left, e4)
	var arrow_dmg: float = -1.0
	for ch in world.get_children():
		if not before.has(ch) and "telemetry_source_id" in ch and String(ch.telemetry_source_id) == "arrow_tower":
			arrow_dmg = float(ch.damage)
	check(is_equal_approx(arrow_dmg, 40.0), "torre de flechas: 20 vira 40 com Dano x2 (veio %s)" % arrow_dmg)
	quit(1 if failures > 0 else 0)
