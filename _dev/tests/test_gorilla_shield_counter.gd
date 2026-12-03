extends SceneTree

# Boss Gorilla: o contador de mobs acompanha a LEVA de magos que segura o
# escudo. Leva toda morta = tubo cheio e 0 no balão (escudo caiu); quando o boss
# invoca a leva nova, o tubo desce pelo ralo e o balão volta pro tamanho da leva.
# Antes da 1ª leva e depois do boss morrer o contador volta a contar a wave.

var failures: int = 0
var world: Node2D


class FakeGorilla extends Node2D:
	var n: int = -1
	func shield_counter() -> int:
		return n


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(1))
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	# 1) Contabilidade da leva.
	var wp = load("res://scripts/systems/wave_progress.gd").new()
	wp.reset()
	var p: Dictionary = wp.observe_horde(10)
	check(p.remaining == 10 and p.total == 10 and p.ratio == 0.0, "leva de 10: faltam 10 (%s)" % [p])
	p = wp.observe_horde(6)
	check(p.remaining == 6 and is_equal_approx(p.ratio, 0.4), "matou 4: barra 40%% (%s)" % [p])
	p = wp.observe_horde(9)
	check(p.remaining == 9 and p.total == 13, "invocador soltou 3 insetos: total cresce (%s)" % [p])
	p = wp.observe_horde(0)
	check(p.remaining == 0 and p.ratio == 1.0, "leva toda morta: cheio (%s)" % [p])
	p = wp.observe_horde(11)
	check(p.remaining == 11 and p.total == 11 and p.ratio == 0.0, "leva nova de 11: volta pro fundo (%s)" % [p])

	# 2) Gorilla real expõe a contagem do escudo.
	var g_script: Script = load("res://scripts/enemies/mage_monkey.gd")
	check(g_script != null and "shield_counter" in str(g_script.get_script_method_list().map(func(m): return m.name)), "mage_monkey tem shield_counter()")

	# 3) wave_manager manda o modo leva pra HUD quando há Gorilla com escudo.
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	var wm: Node = load("res://scripts/systems/wave_manager.gd").new()
	wm.stopped = true  # não roda _process/spawn sozinho
	world.add_child(wm)
	wm.wave_number = 7
	wm.wave_config = {}
	await process_frame
	var g := FakeGorilla.new()
	g.add_to_group("mage_monkey")
	world.add_child(g)
	for i in 3:
		var e := Node2D.new()
		e.add_to_group("enemy")
		world.add_child(e)
	g.n = -1
	wm._emit_progress()
	check(hud.wave_number_label.text == "3", "antes da 1ª leva conta a wave normal (%s)" % hud.wave_number_label.text)
	g.n = 10
	wm._emit_progress()
	var mc: Node = hud.get_node("HudFrame/MobCounter")
	check(mc.horde and hud.wave_number_label.text == "10", "leva do escudo no balão (%s)" % hud.wave_number_label.text)
	g.n = 0
	wm._emit_progress()
	await create_timer(2.5).timeout
	check(mc._shown_ratio > 0.95, "escudo caiu: tubo segura cheio, sem esvaziar (%.2f)" % mc._shown_ratio)
	check(hud.wave_number_label.text == "0", "balão mostra 0")
	g.n = 12
	wm._emit_progress()
	check(hud.wave_number_label.text == "12", "leva nova: balão volta pra 12 (%s)" % hud.wave_number_label.text)
	await create_timer(0.3).timeout
	check(mc._drain_state == 2 and mc._shown_ratio < 0.95, "tubo desce pelo ralo (%d, %.2f)" % [mc._drain_state, mc._shown_ratio])
	await create_timer(1.2).timeout
	check(mc._drain_state == 0 and mc._shown_ratio < 0.05, "depois do ralo volta ao normal, vazio (%d, %.2f)" % [mc._drain_state, mc._shown_ratio])
	g.n = 6
	wm._emit_progress()
	await create_timer(0.8).timeout
	check(absf(mc._shown_ratio - 0.5) < 0.1, "matou 6 de 12: enche até a metade (%.2f)" % mc._shown_ratio)
	# Boss morreu: volta a contar a wave (3 inimigos de mentira ainda vivos).
	g.n = -1
	wm._emit_progress()
	check(not mc.horde and hud.wave_number_label.text == "3", "boss morto: volta a contar a wave (%s)" % hud.wave_number_label.text)
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
