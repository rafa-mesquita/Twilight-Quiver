extends SceneTree

# Chuva de Flechas — correções da revisão final: flecha cravada fica no ponto de
# pouso (sem recuo) e a mira acompanha o inimigo que anda (resolve no spawn,
# com antecipação de velocity * RAIN_FALL_TIME, limitada ao círculo).

var failures: int = 0
var world: Node2D
var p: Node2D
var spawned: Array = []
var spawn_pos: Dictionary = {}


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _on_world_child(n: Node) -> void:
	if "is_rain" in n and n.is_rain:
		spawned.append(n)
		spawn_pos[n] = (n as Node2D).global_position


func mk_mover(pos: Vector2, vel: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\n" \
		+ "var hp: float = 100000.0\nvar hits: int = 0\nvar velocity: Vector2 = Vector2.ZERO\n" \
		+ "func take_damage(a: float, _b = null, _c = null, _d = null) -> void:\n\thp -= a\n\thits += 1\n" \
		+ "func _physics_process(d: float) -> void:\n\tglobal_position += velocity * d\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	e.velocity = vel
	return e


func clear_world() -> void:
	for c in world.get_children():
		if c == p or c is AudioStreamPlayer or c is AudioStreamPlayer2D:
			continue
		c.free()
	spawned.clear()
	spawn_pos.clear()


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(1))
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	await process_frame
	p._diamond_upgrade_id = ""
	p.global_position = Vector2.ZERO
	world.child_entered_tree.connect(_on_world_child)

	# 1) cravada no chão: origem não recua
	var landing := Vector2(200, 200)
	p._spawn_rain_arrow(landing, 0.5, ArrowRainCtx.new())
	await create_timer(0.45).timeout
	var a: Node2D = spawned[0]
	check(is_instance_valid(a) and a.global_position.distance_to(landing) < 0.01, "flecha cravada em chão vazio fica no ponto de pouso (%s)" % a.global_position)
	await create_timer(0.8).timeout
	clear_world()

	# 2) mira acompanha inimigo andando (L4: 9 flechas, 4 na mira)
	p.arrow_rain_level = 4
	var c := Vector2(100, 100)
	var total_hits: int = 0
	var aimed: int = 0
	for k in 10:
		var e := mk_mover(c + Vector2(-35, 0), Vector2(40, 0))
		await process_frame
		p._cast_arrow_rain(c)
		aimed += 4
		await create_timer(0.75).timeout
		total_hits += e.hits
		check(spawned.all(func(x): return spawn_pos[x].distance_to(c) <= 60.001), "chuva %d: pouso dentro do círculo" % k) if k < 2 else null
		await create_timer(0.7).timeout
		clear_world()
	check(total_hits * 3 >= aimed * 2, "inimigo a 40px/s: acertos %d de %d mirados (>= 2/3)" % [total_hits, aimed])

	# 3) inimigo some entre o cast e o spawn: mantém count e raio
	var gone := mk_mover(c + Vector2(10, 0), Vector2.ZERO)
	await process_frame
	p._cast_arrow_rain(c)
	gone.free()
	await create_timer(0.5).timeout
	check(spawned.size() == 9, "inimigo liberado: ainda 9 flechas (%d)" % spawned.size())
	check(spawned.all(func(x): return spawn_pos[x].distance_to(c) <= 60.001), "inimigo liberado: dentro do círculo")
	await create_timer(1.0).timeout
	clear_world()

	# 4) inimigo que foge pra fora do círculo: alvo limitado ao raio
	var runner := mk_mover(c + Vector2(40, 0), Vector2(400, 0))
	await process_frame
	p._cast_arrow_rain(c)
	await create_timer(0.5).timeout
	check(spawned.all(func(x): return spawn_pos[x].distance_to(c) <= 60.001), "inimigo fugindo: pontos limitados ao círculo")
	runner.free()
	await create_timer(1.0).timeout
	clear_world()

	print("RESULT failures=", failures)
	quit(1 if failures > 0 else 0)
