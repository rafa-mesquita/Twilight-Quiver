extends SceneTree

# Flecha Espectral + Fogo: a espectral solta o rastro de fogo da FLECHA quando ele está
# ativo pro player (L2/L3 com escolha "flecha primeiro", e sempre no L4). Com a escolha
# "player primeiro" no L2/L3 (ou Fogo L1) ela não solta rastro.

const FIRE_TRAIL_SCRIPT: String = "res://scripts/skills/fire_trail.gd"

var failures: int = 0
var world: Node2D
var player: Node2D


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _mk_enemy(pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 9999.0\nvar current_target = null\nfunc apply_knockback(d, s):\n\tpass\nfunc take_damage(d, a = null, b = null, c = null):\n\thp -= d\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.position = pos
	e.add_to_group("enemy")
	return e


func _count_arrow_trail_segments() -> int:
	var n: int = 0
	for c in world.get_children():
		var sc: Script = c.get_script()
		if sc != null and sc.resource_path == FIRE_TRAIL_SCRIPT and not c.is_queued_for_deletion():
			n += 1
	return n


func _clear_segments() -> void:
	for c in world.get_children():
		var sc: Script = c.get_script()
		if sc != null and sc.resource_path == FIRE_TRAIL_SCRIPT:
			c.free()


# Solta 1 espectral da origem até um inimigo a 150px e conta os segmentos de rastro.
func _run_case(level: int, variant: String) -> Dictionary:
	_clear_segments()
	player.fire_arrow_level = level
	player.fire_trail_variant = variant
	var enemy := _mk_enemy(Vector2(150, 0))
	world.add_child(enemy)
	var spawner: Node2D = player.arrow_scene.instantiate()
	spawner.source = player
	spawner.global_position = Vector2.ZERO
	world.add_child(spawner)
	spawner._spawn_spectral_burst(Vector2.ZERO, 10.0, 1, 1, null)
	var sp: Node = null
	for c in world.get_children():
		if "is_spectral" in c and c.is_spectral:
			sp = c
	var spawned: bool = sp != null
	var stamped: bool = spawned and bool(sp.fire_trail_enabled)
	# ~150px a 170px/s ≈ 0.9s: 40 frames de física cobrem o voo todo.
	for _i in 40:
		await physics_frame
	var segs: int = _count_arrow_trail_segments()
	if is_instance_valid(spawner):
		spawner.queue_free()
	if is_instance_valid(enemy):
		enemy.queue_free()
	await process_frame
	return {"spawned": spawned, "stamped": stamped, "segs": segs}


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	player = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(0, 400)  # longe do caminho da espectral
	world.add_child(player)
	await process_frame
	await process_frame
	player.spectral_arrow_level = 1

	var cases: Array = [
		[2, "arrow_first", true],
		[3, "arrow_first", true],
		[4, "player_first", true],
		[4, "arrow_first", true],
		[2, "player_first", false],
		[3, "player_first", false],
		[1, "arrow_first", false],
	]
	for c in cases:
		var r: Dictionary = await _run_case(c[0], c[1])
		var tag: String = "Fogo L%d %s" % [c[0], c[1]]
		check(r["spawned"], "%s: espectral nasceu" % tag)
		if c[2]:
			check(r["stamped"], "%s: espectral carimbada com rastro" % tag)
			check(r["segs"] > 0, "%s: espectral soltou rastro (%d segmentos)" % [tag, r["segs"]])
		else:
			check(not r["stamped"], "%s: espectral sem rastro carimbado" % tag)
			check(r["segs"] == 0, "%s: espectral não soltou rastro (%d segmentos)" % [tag, r["segs"]])

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
