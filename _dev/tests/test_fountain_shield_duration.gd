extends SceneTree

# Escudo da Fonte dura 6,5s, com relógio verde na cabeça (igual ao Escudo de Água):
# depois disso some sozinho (sem dano, sem "BLOQUEADO"). Escudo novo recomeça os 6,5s.
# O relógio sai quando o escudo expira, bloqueia ou é limpo no fim da rodada.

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

	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	await process_frame
	await process_frame

	check("FOUNTAIN_SHIELD_DURATION" in p and is_equal_approx(float(p.FOUNTAIN_SHIELD_DURATION), 6.5), "duração é 6,5s")
	check(p.has_method("_tick_fountain_shield"), "player tem _tick_fountain_shield")
	if not p.has_method("_tick_fountain_shield"):
		print("FAILURES: ", failures)
		quit(1)
		return

	p.hp = p.max_hp
	check(p.grant_fountain_shield(), "ganha o escudo")
	var clock = p.get("_fountain_shield_clock")
	check(clock != null and is_instance_valid(clock) and clock.get_parent() == p, "relógio aparece na cabeça com o escudo")
	p._tick_fountain_shield(3.25)
	check(clock != null and is_instance_valid(clock) and is_equal_approx(float(clock.get("_ratio")), 0.5), "relógio na metade com 3,25s")
	p._tick_fountain_shield(3.15)
	check(p.has_fountain_shield, "6,4s: escudo ainda ativo")
	p._tick_fountain_shield(0.2)
	check(not p.has_fountain_shield, "6,6s: escudo expirou")
	check(p._fountain_shield_bubble == null, "expirou: bolha sai")
	check(p.get("_fountain_shield_clock") == null and (clock == null or not is_instance_valid(clock) or clock.is_queued_for_deletion()), "expirou: relógio sai")
	check(is_equal_approx(p.hp, p.max_hp), "expirou: sem dano")
	check(p._fountain_shield_blocked_frame != Engine.get_process_frames(), "expirou: não conta como bloqueio")

	# Escudo novo recomeça os 6,5s.
	check(p.grant_fountain_shield(), "ganha escudo de novo")
	p._tick_fountain_shield(5.0)
	check(p.has_fountain_shield, "novo escudo: 5s ainda ativo")
	p._tick_fountain_shield(1.6)
	check(not p.has_fountain_shield, "novo escudo: expira em 6,5s")

	# Fim da rodada (clear) e bloqueio também tiram o relógio.
	p.grant_fountain_shield()
	p.clear_fountain_shield()
	check(p.get("_fountain_shield_clock") == null, "fim da rodada: relógio sai")
	p.grant_fountain_shield()
	p._consume_fountain_shield()
	check(p.get("_fountain_shield_clock") == null, "bloqueou: relógio sai")

	# Sem escudo: tick não quebra.
	p._tick_fountain_shield(1.0)
	check(not p.has_fountain_shield, "tick sem escudo é seguro")

	# O _physics_process real chama o tick.
	var src: String = FileAccess.get_file_as_string("res://scripts/player/player.gd")
	var i: int = src.find("func _physics_process(")
	var body: String = src.substr(i, 600)
	check(body.contains("_tick_fountain_shield(delta)"), "_physics_process chama _tick_fountain_shield")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
