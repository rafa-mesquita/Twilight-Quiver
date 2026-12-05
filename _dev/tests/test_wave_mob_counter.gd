extends SceneTree

# Contador de mobs da wave (HUD): número e barra refletem o que FALTA pra wave
# acabar = cota ainda não spawnada + tudo que está no grupo "enemy" (a wave só
# fecha com o grupo vazio). Casos: insetos do invocador, rosas da Duskrose /
# invocações de boss (entram no grupo sem passar pela cota), mago convertido
# pela Maldição (sai do grupo = não segura mais a wave), wave 19+ (cota dobrada).

var failures: int = 0
var world: Node2D
var WP: Script
var WM: Script


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _enemy(extra_group: String = "") -> Node2D:
	var e := Node2D.new()
	e.add_to_group("enemy")
	if extra_group != "":
		e.add_to_group(extra_group)
	world.add_child(e)
	return e


func _clear() -> void:
	for e in get_nodes_in_group("enemy"):
		e.free()


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(1))
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	WP = load("res://scripts/systems/wave_progress.gd")
	WM = load("res://scripts/systems/wave_manager.gd")
	check(WP != null, "classe WaveProgress existe")
	if WP == null:
		quit(1)
		return

	# 1) Wave simples: 3 macacos + 2 magos (cota 5).
	var wp = WP.new()
	wp.reset()
	var p: Dictionary = wp.observe(self, 5)
	check(p.remaining == 5 and p.total == 5 and p.ratio == 0.0, "início: faltam 5 de 5 (%s)" % [p])
	var m1 := _enemy("monkey")
	_enemy("monkey")
	p = wp.observe(self, 3)
	check(p.remaining == 5 and p.total == 5, "spawnar não muda o que falta (%s)" % [p])
	m1.free()
	p = wp.observe(self, 3)
	check(p.remaining == 4 and p.total == 5 and is_equal_approx(p.ratio, 0.2), "matou 1: faltam 4, barra 20%% (%s)" % [p])
	_clear()

	# 2) Insetos do invocador: entram no grupo "enemy" fora da cota.
	wp.reset()
	_enemy("summoner_mage")
	var bugs: Array = []
	for i in 4:
		bugs.append(_enemy("insect"))
	p = wp.observe(self, 0)
	check(p.remaining == 5, "invocador + 4 insetos: faltam 5 (%s)" % [p])
	check(p.total == 5, "total cresce com as invocações (%s)" % [p])
	bugs[0].free()
	bugs[1].free()
	p = wp.observe(self, 0)
	check(p.remaining == 3 and p.total == 5 and is_equal_approx(p.ratio, 0.4), "matou 2 insetos: faltam 3 de 5, barra 40%% (%s)" % [p])
	# Inseto que nasce E morre entre duas leituras: não infla o total à toa.
	_enemy("insect").free()
	p = wp.observe(self, 0)
	check(p.total == 5, "inseto efêmero não lido não conta (%s)" % [p])
	_clear()

	# 3) Maldição: mago convertido sai do grupo enemy → não segura a wave.
	wp.reset()
	var c1 := _enemy("mage")
	_enemy("mage")
	wp.observe(self, 0)
	c1.remove_from_group("enemy")
	c1.add_to_group("curse_ally")
	p = wp.observe(self, 0)
	check(p.remaining == 1 and p.total == 2, "mago amaldiçoado vira aliado: falta 1 de 2 (%s)" % [p])
	c1.free()
	_clear()

	# 4) Boss: Duskrose (cota 1) invoca rosas.
	wp.reset()
	var boss := _enemy("duskrose")
	for i in 3:
		_enemy("rose_monster")
	p = wp.observe(self, 0)
	check(p.remaining == 4 and p.total == 4, "Duskrose + 3 rosas: faltam 4 (%s)" % [p])
	_clear()
	p = wp.observe(self, 0)
	check(p.remaining == 0 and is_equal_approx(p.ratio, 1.0), "boss e rosas mortos: 0 e barra cheia (%s)" % [p])
	check(boss == null or not is_instance_valid(boss), "sanity")

	# 5) Wave 19+: cota dobrada (vem do _build_wave_config), 6 vivos.
	var wm = WM.new()
	var cfg19: Dictionary = wm._build_wave_config(19)
	wm.wave_config = cfg19
	var quota: int = wm._calc_total_to_spawn()
	var cfg18: Dictionary = wm._build_wave_config(18)
	wm.wave_config = cfg18
	check(quota > wm._calc_total_to_spawn(), "wave 19 tem cota maior que a 18")
	wm.free()
	wp.reset()
	for i in 6:
		_enemy("monkey")
	p = wp.observe(self, quota - 6)
	check(p.remaining == quota and p.total == quota, "wave 19: faltam %d (%s)" % [quota, p])
	_clear()

	# 6) Sem wave: tudo zerado, sem dividir por zero.
	wp.reset()
	p = wp.observe(self, 0)
	check(p.remaining == 0 and p.total == 0 and p.ratio == 0.0, "sem wave: zerado (%s)" % [p])


	# 7) HUD real: número de mobs no balão, tubo fixo no quadro 0 e esvazia no fim.
	var manager: Node = WM.new()
	manager.stopped = true
	manager.wave1_min_guaranteed_drops = 0
	manager.pre_cleared_hold = 0
	manager.inter_wave_delay = 0
	world.add_child(manager)
	manager.set_process(false)
	var hud: Node = get_first_node_in_group("hud")
	await process_frame
	check(hud.wave_number_label.is_visible_in_tree() and hud.wave_number_label.text == "0",
		"HUD começa com zero antes dos primeiros mobs")
	var frame: Control = hud.hud_frame
	hud.hp_bar.hide()
	hud.update_wave_progress(9, 12, 4, false)
	check(not frame.is_visible_in_tree(), "atualizar o número com o HP oculto mantém o contador oculto")
	hud.hp_bar.show()
	check(frame.is_visible_in_tree(), "mostrar o HP traz o contador junto")
	await process_frame
	var mc: Node = hud.get_node_or_null("HudFrame/MobCounter")
	check(mc != null, "HUD criou o MobCounter no HudFrame")
	check(hud.wave_number_label.text == "9", "balão mostra os mobs que faltam (%s)" % hud.wave_number_label.text)
	check((hud.hud_frame.texture as AtlasTexture).region.position.x == 0.0, "moldura fica no quadro 0 (tubo vazio)")
	hud.update_wave_progress(14, 17, 4, false)
	check(hud.wave_number_label.text == "14", "invocação sobe o número (%s)" % hud.wave_number_label.text)
	hud.update_wave_progress(0, 17, 4, true)
	await create_timer(0.4).timeout
	check(mc._shown_ratio > 0.9, "wave limpa: segura cheio antes de esvaziar (%.2f)" % mc._shown_ratio)
	await create_timer(1.6).timeout
	check(mc._shown_ratio == 0.0, "depois esvazia tudo (%.2f)" % mc._shown_ratio)
	manager.wave_number = 4
	manager.wave_config = manager._build_wave_config(4)
	manager.wave_active = true
	manager.stopped = false
	manager._emit_progress()
	manager.dev_finish_wave()
	check(hud.cleared_overlay.visible and hud.wave_number_label.is_visible_in_tree() and hud.wave_number_label.text == "0",
		"encerrar a raid zera o contador mesmo com cota pendente")
	check(frame.z_index == hud.hp_bar.z_index and hud.wave_number_label.z_index == 0
		and frame.get_index() < hud.cleared_overlay.get_index(), "o fundo de conclusão cobre o contador e o HP juntos")
	hud.continue_button.pressed.emit()
	await create_timer(0.55).timeout
	var shop: Node = world.get_node("WaveShop")
	for bottom: bool in [true, false]:
		hud._apply_left_hud_position(bottom)
		check(frame.get_canvas_layer_node() == hud.hp_bar.get_canvas_layer_node()
			and shop.layer > frame.get_canvas_layer_node().layer, "a loja cobre o contador na mesma camada do HP")
		check(frame.anchor_top == hud.hp_bar.anchor_top and frame.scale == hud.HUD_RUNTIME_SCALE
			and hud.wave_number_label.text == "0", "o zero continua no bloco de vida, no canto escolhido")
	shop._enter_placement_mode({"scene": "res://scenes/world/structures/arrow_tower.tscn"})
	check(not shop.root_panel.visible and frame.is_visible_in_tree() and frame.get_canvas_layer_node() == hud
		and hud.wave_number_label.text == "0", "posicionamento mostra o zero no bloco de vida e recarga")
	shop._cancel_placement()
	shop.closed.emit()
	await create_timer(2.3).timeout
	check(manager.wave_active and manager.wave_number == 5 and frame.get_canvas_layer_node() == hud
		and mc._shown_ratio == 0.0 and hud.wave_number_label.text == str(manager.total_to_spawn_this_wave),
		"a próxima raid abre com a cota real no mesmo contador")
	hud.update_wave_progress(0, 1, 21, true)
	hud.play_victory()
	var victory: Control = hud.get_node("VictoryOverlay")
	check(hud.wave_number_label.text == "0" and frame.z_index == hud.hp_bar.z_index
		and frame.z_index <= victory.z_index and frame.get_index() < victory.get_index(),
		"a tela de vitória cobre o contador junto com o HP")
	victory.chosen.emit(false)
	await process_frame
	check(tr("HUD_RAID_INTRO") != "HUD_RAID_INTRO", "key do Raid N traduzida")
	quit(1 if failures > 0 else 0)
