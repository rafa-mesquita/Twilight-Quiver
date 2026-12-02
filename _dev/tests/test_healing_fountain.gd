extends SceneTree

# Fonte de Cura (carga + coleta): carrega por 10/8/5s; carregada, cura 25/40/80
# de uma vez quando o player (ferido) está dentro do raio 200/260/300. Só aí o
# cooldown recomeça. Carrega só durante a wave; a carga pronta fica esperando.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_player(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 50.0\nvar max_hp: float = 200.0\nvar healed: float = 0.0\nvar is_dead: bool = false\nvar has_fountain_shield: bool = false\nfunc heal(a: float, _by_ally: bool = false) -> void:\n\thealed += a\n\thp = minf(hp + a, max_hp)\nfunc grant_fountain_shield() -> bool:\n\tif has_fountain_shield:\n\t\treturn false\n\thas_fountain_shield = true\n\treturn true\n"
	s.reload()
	var n := Node2D.new()
	n.set_script(s)
	n.add_to_group("player")
	world.add_child(n)
	n.global_position = pos
	return n

func make_ally(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar healed: float = 0.0\nfunc heal(a: float, _by_ally: bool = false) -> void:\n\thealed += a\n"
	s.reload()
	var n := Node2D.new()
	n.set_script(s)
	n.add_to_group("ally")
	world.add_child(n)
	n.global_position = pos
	return n

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var wms := GDScript.new()
	wms.source_code = "extends Node\nvar wave_active: bool = true\n"
	wms.reload()
	var wm := Node.new()
	wm.set_script(wms)
	wm.add_to_group("wave_manager")
	root.add_child(wm)
	await process_frame
	var f: Node2D = load("res://scenes/world/structures/healing_fountain.tscn").instantiate()
	world.add_child(f)
	f.global_position = Vector2.ZERO
	var player := make_player(world, Vector2(80, 0))
	var ally := make_ally(world, Vector2(50, 0))
	await process_frame
	f._charge = 0.0
	check(is_equal_approx(f.heal_radius, 100.0) and is_equal_approx(f.heal_amount, 25.0) and is_equal_approx(f.charge_time, 10.0), "L1: raio 100, cura 25, carrega em 10s")
	check(is_equal_approx(f.get_node("AreaRing").radius, 100.0), "L1: anel com raio 100")
	f._structure_process(5.0)
	check(is_equal_approx(player.healed, 0.0) and not f.is_charged(), "5s: ainda carregando, nao cura")
	check(f.get_node("ChargeClock").visible and is_equal_approx(f.get_node("ChargeClock")._ratio, 0.5), "relogio na metade")
	f._structure_process(5.0)
	check(is_equal_approx(player.healed, 25.0), "10s: carregou e curou 25 (player dentro e ferido)")
	var played: Array = []
	for ch in world.get_children():
		if ch is AudioStreamPlayer2D:
			played.append((ch as AudioStreamPlayer2D).stream)
	check(f.charged_sound != null and played.has(f.charged_sound), "som de carga pronta tocou")
	check(f.heal_sound != null and played.has(f.heal_sound) and f.charged_sound != f.heal_sound, "som de cura tocou (diferente do de carga)")
	check(not f.is_charged(), "depois de pegar a cura: cooldown recomeca")
	check(is_equal_approx(ally.healed, 0.0), "aliado nao pega a cura (so o player)")
	f._structure_process(9.0)
	check(is_equal_approx(player.healed, 25.0), "9s depois: ainda nao curou de novo")
	# Carregada com o player fora: espera.
	player.global_position = Vector2(300, 0)
	f._structure_process(2.0)
	check(f.is_charged() and is_equal_approx(player.healed, 25.0), "carregada e player fora: espera")
	player.global_position = Vector2(60, 0)
	f._structure_process(0.016)
	check(is_equal_approx(player.healed, 50.0) and not f.is_charged(), "player passa por dentro: pega a cura")
	# Player com vida cheia: não desperdiça a carga.
	player.hp = player.max_hp
	f._structure_process(10.0)
	check(f.is_charged() and is_equal_approx(player.healed, 50.0), "vida cheia: nao gasta a carga")
	check(not player.has_fountain_shield, "nv1 com vida cheia: sem escudo")
	player.hp = 100.0
	f._structure_process(0.016)
	check(is_equal_approx(player.healed, 75.0), "tomou dano: pega a carga guardada")
	# Fora da wave: não carrega.
	wm.wave_active = false
	f._structure_process(20.0)
	check(not f.is_charged(), "fora da wave: nao carrega")
	wm.wave_active = true
	f.set_level(2)
	check(is_equal_approx(f.heal_radius, 130.0) and is_equal_approx(f.heal_amount, 40.0) and is_equal_approx(f.charge_time, 8.0), "L2: raio 130, cura 40, a cada 8s")
	# Nv2+: vida cheia vira escudo (gasta a carga); já com escudo, guarda a carga.
	player.global_position = Vector2(60, 0)
	player.hp = player.max_hp
	var healed_before: float = player.healed
	f._charge = f.charge_time
	f._structure_process(0.016)
	check(player.has_fountain_shield and not f.is_charged(), "nv2 vida cheia: ganha escudo e a carga e gasta")
	check(is_equal_approx(player.healed, healed_before), "escudo nao conta como cura")
	f._charge = f.charge_time
	f._structure_process(0.016)
	check(f.is_charged(), "nv2 vida cheia ja com escudo: guarda a carga")
	player.hp = 100.0
	f._structure_process(0.016)
	check(is_equal_approx(player.healed, healed_before + 40.0) and not f.is_charged(), "nv2 ferido: cura normal")
	f.set_level(3)
	check(is_equal_approx(f.heal_radius, 150.0) and is_equal_approx(f.heal_amount, 80.0) and is_equal_approx(f.charge_time, 5.0), "L3: raio 150, cura 80, a cada 5s")
	check(is_equal_approx(f.get_node("AreaRing").radius, 150.0), "L3: anel 150")
	quit(1 if failures > 0 else 0)
