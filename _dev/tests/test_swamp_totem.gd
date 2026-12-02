extends SceneTree

# Totem Pantanoso: carrega 10/8/8s (só na wave); carregado, espera inimigo entrar
# no raio 100/115/130 e solta o miasma por 4/4/5s com 11/15/23 de dano por segundo
# (ticks de 0.5s, 1º tick na hora). Nível 3 puxa os inimigos (menos boss) pro centro.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_enemy(world: Node, pos: Vector2, boss := false) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 1000.0\nvar taken: float = 0.0\nfunc take_damage(a: float) -> void:\n\ttaken += a\n\thp -= a\n"
	s.reload()
	var n := Node2D.new()
	n.set_script(s)
	n.add_to_group("enemy")
	if boss:
		n.add_to_group("boss")
	world.add_child(n)
	n.global_position = pos
	return n

func puffs(world: Node) -> int:
	var c := 0
	for ch in world.get_children():
		if ch.get_script() != null and ch.get_script().resource_path.ends_with("totem_miasma.gd") and not ch.is_queued_for_deletion():
			c += 1
	return c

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
	var t: Node2D = load("res://scenes/world/structures/swamp_totem.tscn").instantiate()
	world.add_child(t)
	t.global_position = Vector2.ZERO
	await process_frame
	check(is_equal_approx(t.gas_radius, 100.0) and is_equal_approx(t.gas_dps, 11.0) and is_equal_approx(t.gas_duration, 4.0) and is_equal_approx(t.charge_time, 10.0), "L1: raio 100, 11 dps, 4s, carrega em 10s")
	check(is_equal_approx(t.max_hp, 200.0), "L1: 200 de vida")
	check(is_equal_approx(t.get_node("AreaRing").radius, 100.0), "L1: anel com raio 100")
	check(t.get_node("Eyes").modulate.a < 0.05, "olhos apagados sem carga")
	var near := make_enemy(world, Vector2(50, 0))
	var far := make_enemy(world, Vector2(180, 0))
	t._structure_process(5.0)
	check(not t.is_releasing() and is_equal_approx(near.taken, 0.0), "5s: ainda carregando, sem gas")
	check(t.get_node("Eyes").modulate.a > 0.0 and t.get_node("Eyes").modulate.a < 1.0, "olhos acendendo com a carga")
	var clock: Node2D = t.get_node("ChargeClock")
	check(clock.visible and absf(clock._ratio - 0.5) < 0.02, "relogio na metade da carga (5s de 10s)")
	# Carrega com o inimigo longe: espera.
	near.global_position = Vector2(200, 0)
	t._structure_process(5.0)
	check(t.is_charged() and not t.is_releasing(), "carregado sem inimigo na area: espera")
	check(is_equal_approx(t.get_node("Eyes").modulate.a, 1.0), "olhos acesos com a carga pronta")
	check(is_equal_approx(clock._ratio, 1.0), "relogio cheio: pronto pra soltar o veneno")
	near.global_position = Vector2(50, 0)
	t._structure_process(0.016)
	check(t.is_releasing() and not t.is_charged(), "inimigo entrou: solta o miasma e zera a carga")
	check(is_equal_approx(near.taken, 5.5), "1o tick na hora: 11 dps * 0.5s = 5.5")
	check(is_equal_approx(far.taken, 0.0), "inimigo fora do raio nao toma dano")
	var sfx := false
	for ch in world.get_children():
		if ch is AudioStreamPlayer2D and (ch as AudioStreamPlayer2D).stream == t.release_sound:
			sfx = true
	check(t.release_sound != null and sfx, "som do veneno tocou ao soltar")
	check(puffs(world) == t.puff_offsets(100.0).size(), "nuvens cobrindo a area (%d)" % puffs(world))
	t._structure_process(1.0)
	check(is_equal_approx(near.taken, 16.5), "+1s de gas: mais 11 de dano")
	check(clock.visible and is_equal_approx(clock._ratio, 0.75), "gas solto: relogio esvazia (3s de 4s restando)")
	t._structure_process(3.0)
	check(not t.is_releasing(), "gas acaba depois de 4s")
	var taken_after: float = near.taken
	t._structure_process(1.0)
	check(is_equal_approx(near.taken, taken_after), "sem gas: sem dano")
	# Fora da wave: não carrega.
	wm.wave_active = false
	t._structure_process(20.0)
	check(not t.is_charged(), "fora da wave: nao carrega")
	check(not clock.visible, "fora da wave sem carga: relogio escondido")
	wm.wave_active = true
	# Nível 2.
	t.set_level(2)
	check(is_equal_approx(t.gas_radius, 115.0) and is_equal_approx(t.gas_dps, 15.0) and is_equal_approx(t.gas_duration, 4.0) and is_equal_approx(t.charge_time, 8.0), "L2: raio 115, 15 dps, 4s, 8s")
	check(is_equal_approx(t.pull_speed, 0.0), "L2: nao puxa")
	# Nível 3: puxa pro centro (boss não).
	t.set_level(3)
	check(is_equal_approx(t.gas_radius, 130.0) and is_equal_approx(t.gas_dps, 23.0) and is_equal_approx(t.gas_duration, 5.0) and is_equal_approx(t.charge_time, 8.0), "L3: raio 130, 23 dps, 5s, 8s")
	check(is_equal_approx(t.get_node("AreaRing").radius, 130.0), "L3: anel 130")
	var boss := make_enemy(world, Vector2(0, 60), true)
	t._charge = t.charge_time
	t._structure_process(0.016)
	check(t.is_releasing(), "L3: soltou o gas")
	var before: float = near.global_position.length()
	t._structure_process(0.5)
	check(near.global_position.length() < before, "L3: inimigo puxado pro centro")
	check(is_equal_approx(boss.global_position.y, 60.0), "L3: boss nao e puxado")
	# Cobertura: anel externo + raio da nuvem (~32px) alcança a borda em todos os níveis.
	for r in [100.0, 115.0, 130.0]:
		var maxd := 0.0
		for o in t.puff_offsets(r):
			maxd = maxf(maxd, o.length())
		check(maxd + 30.0 >= r - 1.0, "nuvens alcancam a borda do raio %d" % int(r))
	# Escombro: para tudo.
	t.take_damage(9999.0)
	check(not t.is_releasing() and not t.get_node("Eyes").visible, "quebrado: sem gas e olhos apagados")
	quit(1 if failures > 0 else 0)
