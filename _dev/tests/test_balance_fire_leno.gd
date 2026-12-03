extends SceneTree

# Balance 2026-12-02: queima do Fogo L3 9→7 e L4 12→9 (L1/L2 iguais);
# Leno L1 12 dmg / 2.0s, L2+ 26 dmg / 1.4s.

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
	# O player lê os itens equipados do settings.cfg real: o Diamante de Primeira
	# Classe equipado sorteava o Fogo e multiplicava a queima. Aqui é sem Diamante.
	p._diamond_upgrade_id = ""

	# Sem bônus de dano: _apply_dmg_pct_to_dps devolve o base.
	var expected := {1: 6.0, 2: 7.0, 3: 7.0, 4: 9.0 * 1.3}
	for lv in expected:
		p.fire_arrow_level = lv
		var got: float = p._fire_burn_dps()
		check(is_equal_approx(got, expected[lv]), "queima L%d = %.2f (veio %.2f)" % [lv, expected[lv], got])
	p.fire_arrow_level = 0

	var leno_expected := {1: [12.0, 2.0], 2: [26.0, 1.4], 3: [26.0, 1.4], 4: [26.0, 1.4]}
	for lv in leno_expected:
		p.leno_level = lv
		p._refresh_lenos()
		await process_frame
		var ok: bool = not p._lenos.is_empty()
		for l in p._lenos:
			ok = ok and is_equal_approx(float(l.damage), leno_expected[lv][0]) \
				and is_equal_approx(float(l.attack_cooldown), leno_expected[lv][1])
		check(ok, "Leno L%d: %d dmg / %.1fs" % [lv, int(leno_expected[lv][0]), leno_expected[lv][1]])

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
