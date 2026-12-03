extends SceneTree

# Escudo da Fonte dura só a rodada em que foi ganho: some no fim da wave e a
# Fonte não dá escudo novo fora da wave (a carga fica guardada pra próxima).

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	root.get_node("GameState").dev_godmode = false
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

	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	await process_frame
	await process_frame

	# 1) Fim da rodada tira o escudo, sem dano nem "BLOQUEADO".
	p.hp = p.max_hp
	check(p.grant_fountain_shield(), "ganha o escudo")
	await process_frame
	var bubble: Node = p._fountain_shield_bubble
	check(p.has_method("clear_fountain_shield"), "player tem clear_fountain_shield")
	if p.has_method("clear_fountain_shield"):
		p.clear_fountain_shield()
		check(not p.has_fountain_shield, "fim da rodada: escudo some")
		check(p._fountain_shield_bubble == null, "fim da rodada: bolha sai")
		check(is_equal_approx(p.hp, p.max_hp), "fim da rodada: sem dano")
		check(p._fountain_shield_blocked_frame != Engine.get_process_frames(), "fim da rodada: não conta como bloqueio")
		p.clear_fountain_shield()  # sem escudo: não quebra
		check(not p.has_fountain_shield, "clear sem escudo é seguro")
	await create_timer(0.4).timeout
	check(bubble == null or not is_instance_valid(bubble), "bolha estoura e é liberada")

	var wm_src: String = FileAccess.get_file_as_string("res://scripts/systems/wave_manager.gd")
	check(wm_src.contains("clear_fountain_shield"), "fim de wave (wave_manager) chama clear_fountain_shield")

	# 2) Fora da wave a Fonte carregada não dá escudo — guarda a carga.
	var f: Node2D = load("res://scenes/world/structures/healing_fountain.tscn").instantiate()
	world.add_child(f)
	f.global_position = Vector2.ZERO
	p.global_position = Vector2(40, 0)
	await process_frame
	f.set_level(2) if f.has_method("set_level") else f.set("level", 2)
	await process_frame
	wm.wave_active = false
	f._charge = f.charge_time
	f._try_give_heal()
	check(not p.has_fountain_shield, "fora da wave: Fonte não dá escudo")
	check(f.is_charged(), "fora da wave: carga fica guardada")

	# 3) Na wave: dá o escudo normalmente.
	wm.wave_active = true
	f._try_give_heal()
	check(p.has_fountain_shield and not f.is_charged(), "na wave: dá o escudo e gasta a carga")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
