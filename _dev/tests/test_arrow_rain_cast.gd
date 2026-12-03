extends SceneTree

# Chuva de Flechas — lançar a chuva: pontos, centro limitado, escalonamento,
# pausa, morte, ctx por chuva e diamante (2ª chuva + raio x1.2).

var failures: int = 0
var world: Node2D
var p: Node2D
var casts: int = 0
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
		# Posição de nascimento: depois de cair a flecha recua `stick_pullback` px (visual), então a checagem de raio usa esta.
		spawn_pos[n] = (n as Node2D).global_position


func _on_cast(_c: Vector2) -> void:
	casts += 1


func mk_enemy(pos: Vector2) -> Node2D:
	var e := Node2D.new()
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	return e


func clear_world() -> void:
	for c in world.get_children():
		if c == p or c is AudioStreamPlayer or c is AudioStreamPlayer2D:
			continue
		c.free()
	spawned.clear()
	spawn_pos.clear()


func live() -> Array:
	return spawned.filter(func(a): return is_instance_valid(a))


func _initialize() -> void:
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
	p.arrow_rain_cast.connect(_on_cast)
	world.child_entered_tree.connect(_on_world_child)
	var probe: Node = p.arrow_scene.instantiate()
	var base_dmg: float = float(probe.damage)
	probe.free()

	# Pontos
	p.arrow_rain_level = 1
	var c := Vector2(100, 100)
	var pts: Array[Vector2] = p._arrow_rain_points(c, 45.0, 5)
	check(pts.size() == 5, "sem inimigos: count pontos")
	check(pts.all(func(v): return v.distance_to(c) <= 45.001), "sem inimigos: todos dentro do raio")
	var e1 := mk_enemy(Vector2(110, 100))
	var e2 := mk_enemy(Vector2(90, 105))
	mk_enemy(Vector2(500, 500))  # fora do círculo
	pts = p._arrow_rain_points(c, 45.0, 9)
	var on_enemy: int = pts.filter(func(v): return v.distance_to(e1.global_position) <= 1.0 or v.distance_to(e2.global_position) <= 1.0).size()
	check(pts.size() == 9, "com inimigos: count pontos")
	check(on_enemy >= 4, "com inimigos: >= floor(9/2) pontos em cima deles (%d)" % on_enemy)
	check(pts.all(func(v): return v.distance_to(c) <= 45.001), "com inimigos: todos dentro do raio")
	clear_world()

	# Estresse: 2000 sorteios, nenhum ponto fora do raio (L1 e L4, com e sem inimigos)
	var bad: int = 0
	for r in [45.0, 54.0, 60.0]:
		for k in 500:
			for v in p._arrow_rain_points(c, r, 9):
				if v.distance_to(c) > r + 0.001:
					bad += 1
	check(bad == 0, "estresse: 0 pontos fora do raio (%d)" % bad)

	# Centro limitado
	var cc: Vector2 = p._clamp_rain_center(Vector2(1000, 0))
	check(cc.distance_to(p.global_position) <= 330.001 and cc.x > 329.0, "aim a 1000px: centro a 330px (%s)" % cc)
	check(p._clamp_rain_center(Vector2(100, 0)).is_equal_approx(Vector2(100, 0)), "aim perto: inalterado")
	check(p._arrow_rain_center().distance_to(p.global_position) <= 330.001, "_arrow_rain_center dentro do alcance")

	# L1 completa + escalonamento
	p.arrow_rain_level = 1
	check(is_equal_approx(p._arrow_rain_radius(), 45.0), "raio L1 = 45")
	var before_casts := casts
	p._cast_arrow_rain(c)
	check(casts == before_casts + 1, "emite arrow_rain_cast 1x")
	await process_frame
	check(live().size() < 5, "escalonada: logo após o cast < 5 flechas (%d)" % live().size())
	await create_timer(0.45).timeout
	await process_frame
	check(spawned.size() == 5, "L1: 5 flechas ao fim do escalonamento (%d)" % spawned.size())
	check(spawned.all(func(a): return spawn_pos[a].distance_to(c) <= 45.001), "L1: todas dentro do raio 45")
	var exp: float = base_dmg * p.arrow_damage_multiplier * 0.5 * p._mare_damage_factor() * p._cajado_arrow_factor()
	check(spawned.all(func(a): return is_equal_approx(a.damage, exp)), "L1: dano 0.5")
	var ctx1: Variant = spawned[0].rain_ctx
	check(spawned.all(func(a): return a.rain_ctx == ctx1), "L1: mesmo ctx na chuva")
	await create_timer(1.4).timeout
	clear_world()

	# Duas chuvas seguidas: ctx diferentes
	p._cast_arrow_rain(c)
	p._cast_arrow_rain(c)
	await create_timer(0.5).timeout
	var ctxs := {}
	for a in spawned:
		ctxs[a.rain_ctx] = true
	check(spawned.size() == 10 and ctxs.size() == 2, "2 chuvas: 10 flechas, 2 ctx (%d, %d)" % [spawned.size(), ctxs.size()])
	await create_timer(1.4).timeout
	clear_world()

	# L4
	p.arrow_rain_level = 4
	check(is_equal_approx(p._arrow_rain_radius(), 60.0), "raio L4 = 60")
	p._cast_arrow_rain(c)
	await create_timer(0.5).timeout
	check(spawned.size() == 9, "L4: 9 flechas (%d)" % spawned.size())
	check(spawned.all(func(a): return spawn_pos[a].distance_to(c) <= 60.001), "L4: dentro do raio 60")
	var exp4: float = base_dmg * p.arrow_damage_multiplier * 0.7 * p._mare_damage_factor() * p._cajado_arrow_factor()
	check(spawned.all(func(a): return is_equal_approx(a.damage, exp4)), "L4: dano 0.7")
	await create_timer(1.4).timeout
	clear_world()

	# Pausa
	p.arrow_rain_level = 1
	p._cast_arrow_rain(c)
	await create_timer(0.05).timeout
	var n0: int = spawned.size()
	paused = true
	await create_timer(0.6, true).timeout
	check(spawned.size() == n0 and n0 < 5, "pausa: nenhuma flecha nova (%d -> %d)" % [n0, spawned.size()])
	paused = false
	await create_timer(0.5).timeout
	check(spawned.size() == 5, "despausa: completa (%d)" % spawned.size())
	await create_timer(1.4).timeout
	clear_world()

	# Morte
	p._cast_arrow_rain(c)
	await process_frame
	var n1: int = spawned.size()
	p.is_dead = true
	await create_timer(0.6).timeout
	check(spawned.size() == n1 and n1 < 5, "morto: nenhuma flecha nova (%d)" % n1)
	p.is_dead = false
	await create_timer(1.4).timeout
	clear_world()

	# Diamante
	p._diamond_upgrade_id = "arrow_rain"
	p.arrow_rain_level = 1
	check(is_equal_approx(p._arrow_rain_radius(), 54.0), "diamante: raio 45 x1.2")
	before_casts = casts
	p._cast_arrow_rain(c)
	await create_timer(0.3).timeout
	var first_batch: int = spawned.size()
	await create_timer(0.8).timeout
	check(casts == before_casts + 1, "diamante: sinal emitido só 1x")
	check(spawned.size() == 10, "diamante: 2 chuvas = 10 flechas (%d)" % spawned.size())
	var cx := {}
	for a in spawned:
		cx[a.rain_ctx] = true
	check(cx.size() == 2, "diamante: ctx próprio por chuva")
	check(spawned.all(func(a): return spawn_pos[a].distance_to(c) <= 54.001), "diamante: todas dentro de 54 do mesmo centro")
	check(first_batch <= 5 and first_batch >= 3, "diamante: 2ª chuva ainda não começou aos 0.3s (%d)" % first_batch)
	p._diamond_upgrade_id = ""
	await create_timer(1.4).timeout
	clear_world()

	print("RESULT failures=", failures)
	quit(1 if failures > 0 else 0)
