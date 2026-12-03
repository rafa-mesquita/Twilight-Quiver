extends SceneTree

# Tiro de inimigo sempre desenhado acima de tudo do mundo (z absoluto alto), pra
# nunca sumir atrás de efeitos de poder. Tiro de inimigo convertido pela Maldição
# (aliado) e os tiros do player continuam no Y-sort normal.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _on_top(n: CanvasItem) -> bool:
	return not n.z_as_relative and n.z_index >= 1000


func _spawn(path: String, props: Dictionary = {}) -> Node:
	var n: Node = load(path).instantiate()
	for k in props:
		if k in n:
			n.set(k, props[k])
	current_scene.add_child(n)
	return n


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	var has_layer: bool = ClassDB.class_exists("EnemyShotLayer") or ResourceLoader.exists("res://scripts/systems/enemy_shot_layer.gd")
	check(has_layer, "existe EnemyShotLayer")
	if has_layer:
		var L: GDScript = load("res://scripts/systems/enemy_shot_layer.gd")
		check(int(L.Z) >= 1000, "Z do tiro de inimigo >= 1000 (acima do maior z do mundo, 300)")

	var mage: Node = _spawn("res://scenes/enemies/mage_projectile.tscn")
	var mage_ally: Node = _spawn("res://scenes/enemies/mage_projectile.tscn", {"is_ally_source": true})
	var insect: Node = _spawn("res://scenes/enemies/insect_projectile.tscn")
	var insect_ally: Node = _spawn("res://scenes/enemies/insect_projectile.tscn", {"is_ally_source": true})
	var dusk: Node = _spawn("res://scenes/effects/duskrose_projectile.tscn")
	var fire_e: Node = _spawn("res://scenes/skills/fire_skill_projectile.tscn", {"is_enemy_source": true, "show_landing_indicator": true})
	var fire_p: Node = _spawn("res://scenes/skills/fire_skill_projectile.tscn", {"is_enemy_source": false})
	var ice_e: Node = _spawn("res://scenes/skills/ice_skill_projectile.tscn", {"is_enemy_source": true})
	var ice_ally: Node = _spawn("res://scenes/skills/ice_skill_projectile.tscn", {"is_enemy_source": false})
	if fire_e.has_method("setup"):
		fire_e.setup(Vector2.ZERO, Vector2(100, 0))
	await process_frame

	check(_on_top(mage), "tiro do mago no topo")
	check(not _on_top(mage_ally), "tiro do mago aliado (Maldição) fica no Y-sort")
	check(_on_top(insect), "tiro do inseto no topo")
	check(not _on_top(insect_ally), "tiro do inseto aliado fica no Y-sort")
	check(_on_top(dusk), "tiro da Duskrose no topo")
	check(_on_top(fire_e), "bola de fogo do mago no topo")
	check(not _on_top(fire_p), "Q de fogo do player fica no Y-sort")
	check(_on_top(ice_e), "bola de gelo do mago no topo")
	check(not _on_top(ice_ally), "bola de gelo do mago aliado fica no Y-sort")
	# A marca de pouso do fogo é no chão: não sobe junto.
	var ind: CanvasItem = fire_e.get("_landing_indicator") as CanvasItem
	check(ind != null and not ind.z_as_relative and ind.z_index < 0, "marca de pouso do fogo continua no chão")

	var archer_src: String = FileAccess.get_file_as_string("res://scripts/enemies/archer_enemy.gd")
	check(archer_src.contains("EnemyShotLayer.apply(arrow)"), "flecha do arqueiro inimigo vai pro topo")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
