extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var path := "res://scenes/world/structures/lightning_obelisk.tscn"
	var obelisk: Structure = load(path).instantiate()
	world.add_child(obelisk)
	await process_frame
	check(obelisk.level == 1, "instancia nova nasce no nivel 1")
	obelisk.take_damage(99999.0)
	check(obelisk.is_dead, "morre com dano enorme")
	obelisk.set_level(2)
	check(not obelisk.is_dead and obelisk.level == 2 and is_equal_approx(obelisk.hp, obelisk.max_hp), "upgrade no escombro reconstrói cheio")
	obelisk.set_level(7)
	check(obelisk.level == 3, "set_level(7) clampa em 3")
	obelisk.set_level(0)
	check(obelisk.level == 1, "set_level(0) clampa em 1")
	obelisk.hp = 10.0
	obelisk.heal(5.0)
	check(is_equal_approx(obelisk.hp, 15.0), "heal soma")
	obelisk.heal(99999.0)
	check(is_equal_approx(obelisk.hp, obelisk.max_hp), "heal capa em max_hp")
	obelisk.take_damage(99999.0)
	obelisk.heal(5.0)
	check(is_equal_approx(obelisk.hp, 0.0), "heal no escombro nao faz nada")

	var owned: Array = [{"scene_path": path, "position": Vector2.ZERO, "instance": null, "dead_for": 9.0}]
	check(StructureCatalog.levels_by_id(owned) == {"lightning_obelisk": 1}, "levels_by_id sem level conta 1")
	var e: Dictionary = StructureCatalog.upgrade_entry(owned, "lightning_obelisk")
	check(int(e.get("level", 0)) == 2 and is_equal_approx(float(owned[0]["dead_for"]), 0.0), "upgrade_entry vai pra 2 e zera dead_for")
	StructureCatalog.upgrade_entry(owned, "lightning_obelisk")
	var e3: Dictionary = StructureCatalog.upgrade_entry(owned, "lightning_obelisk")
	check(e3.is_empty() and int(owned[0]["level"]) == 3, "no L3 devolve {} e nao passa de 3")
	check(StructureCatalog.upgrade_entry(owned, "war_banner").is_empty(), "nao possuida devolve {}")
	check(StructureCatalog.price_for_level(1) == 7 and StructureCatalog.price_for_level(2) == 11 and StructureCatalog.price_for_level(3) == 25, "price_for_level 7/11/25")
	quit(1 if failures > 0 else 0)
