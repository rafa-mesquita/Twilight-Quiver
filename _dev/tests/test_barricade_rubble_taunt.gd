extends SceneTree

# Barricada: escombro não bloqueia (macaco não trava, flecha passa sem som) e a
# atração só vale quando a barricada está mais perto do inimigo que o player.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_player(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar is_dead: bool = false\n"
	s.reload()
	var p := Node2D.new()
	p.set_script(s)
	p.add_to_group("player")
	world.add_child(p)
	p.global_position = pos
	return p

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var bar: Node2D = load("res://scenes/world/structures/thorn_barricade.tscn").instantiate()
	world.add_child(bar)
	bar.global_position = Vector2.ZERO
	bar.set_level(2)  # taunt 160
	await process_frame

	# --- Atração x distância do player ---
	check(StructureTaunt.pick(self, Vector2(150, 0)) == bar, "sem player: puxa a 150px")
	var player := make_player(world, Vector2(100, 0))
	check(StructureTaunt.pick(self, Vector2(150, 0)) == null, "player mais perto que a barricada: nao puxa")
	player.global_position = Vector2(400, 0)
	check(StructureTaunt.pick(self, Vector2(150, 0)) == bar, "barricada mais perto que o player: puxa")
	player.global_position = Vector2(100, 0)
	player.is_dead = true
	check(StructureTaunt.pick(self, Vector2(150, 0)) == bar, "player morto nao conta")
	player.is_dead = false
	player.add_to_group("bush_hidden")
	check(StructureTaunt.pick(self, Vector2(150, 0)) == bar, "player escondido no arbusto nao conta")
	player.remove_from_group("bush_hidden")

	# --- Escombro sem colisão ---
	var shape: CollisionShape2D = bar.get_node("Body/CollisionShape2D")
	check(not shape.disabled, "viva: corpo bloqueia")
	bar.take_damage(99999.0)
	await physics_frame
	await process_frame
	check(shape.disabled, "escombro: corpo nao bloqueia (macaco nao trava)")
	bar.revive()
	await physics_frame
	await process_frame
	check(not shape.disabled, "revive: corpo volta a bloquear")

	# --- Flecha do player passa pelo escombro sem acertar ---
	bar.take_damage(99999.0)
	var arrow: Node = load("res://scenes/skills/arrow.tscn").instantiate()
	world.add_child(arrow)
	arrow._on_hit(bar.get_node("Body"))
	check(not arrow.is_stuck and not (bar.get_node("Body") in arrow._hit_bodies), "flecha atravessa o escombro sem cravar")
	quit(1 if failures > 0 else 0)
