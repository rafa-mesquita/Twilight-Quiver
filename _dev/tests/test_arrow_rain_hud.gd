extends SceneTree

# Chuva de Flechas na HUD: contador (ícone tintado pelo elemental, pisca quando
# cai a chuva), chip de upgrade, build/leaderboard, painel de dano (TAB), dev e
# lista do Amuleto da Descoberta.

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
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(600, 500)
	world.add_child(p)
	p._diamond_upgrade_id = ""
	p.set_process(false)
	p.set_physics_process(false)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	for i in 3:
		await process_frame

	var icon: Control = hud.rain_counter_icon
	var label: Label = icon.get_node("CountLabel")
	var sprite: TextureRect = icon.get_node("Sprite")
	var yellow := Color(1.0, 0.92, 0.45, 1.0)
	check(not icon.visible, "escondido sem o upgrade")
	p.apply_upgrade("arrow_rain")
	check(icon.visible and label.text == "1", "aparece ao comprar")
	hud._on_arrow_rain_counter_changed(0, 1)
	check(label.text == "1" and label.get_theme_color("font_color") != yellow, "mostra o próximo ataque, número branco")
	# Gatilho 4/4/3/2 (L1-L4).
	hud._on_arrow_rain_counter_changed(3, 1)
	check(label.text == "4" and label.get_theme_color("font_color") == yellow and icon.modulate.r > 0.95, "L1: 4º ataque iminente (amarelo + ícone branco)")
	hud._on_arrow_rain_counter_changed(2, 1)
	check(label.get_theme_color("font_color") != yellow and icon.modulate.r < 0.9, "L1: 3º ataque ainda não")
	hud._on_arrow_rain_counter_changed(3, 2)
	check(label.get_theme_color("font_color") == yellow, "L2: 4º ataque iminente")
	hud._on_arrow_rain_counter_changed(1, 4)
	check(label.text == "2" and label.get_theme_color("font_color") == yellow, "L4: 2º ataque iminente")
	hud._on_arrow_rain_counter_changed(0, 4)
	check(label.get_theme_color("font_color") != yellow, "L4: 1º ataque ainda não")
	hud._on_arrow_rain_counter_changed(1, 3)
	check(label.get_theme_color("font_color") != yellow, "L3: 2º ataque ainda não (gatilho 3)")
	hud._on_arrow_rain_counter_changed(2, 3)
	check(label.get_theme_color("font_color") == yellow, "L3: 3º ataque iminente")

	# Tinta por elemental (nenhum → cor padrão).
	hud._on_arrow_rain_counter_changed(0, 1)
	check(sprite.self_modulate.is_equal_approx(hud.RAIN_ICON_COLORS.none), "sem elemental: cor padrão")
	for pair in [["fire", "fire_arrow_level"], ["ice", "ice_arrow_level"], ["curse", "curse_arrow_level"],
			["chain", "chain_lightning_level"], ["stone", "stone_arrow_level"], ["tide", "tide_arrow_level"]]:
		p.set(pair[1], 1)
		hud._on_arrow_rain_counter_changed(0, 1)
		check(sprite.self_modulate.is_equal_approx(hud.RAIN_ICON_COLORS[pair[0]]), "tinta do elemental %s" % pair[0])
		p.set(pair[1], 0)

	# Pisca quando cai a chuva e volta ao normal.
	hud._on_arrow_rain_counter_changed(0, 1)
	var base_r: float = icon.modulate.r
	hud._on_arrow_rain_cast(Vector2.ZERO)
	check(hud._rain_flash > 0.5 and icon.modulate.r > base_r + 0.3, "pisca ao cair a chuva")
	await create_timer(0.6).timeout
	await process_frame
	await process_frame
	check(hud._rain_flash == 0.0 and is_equal_approx(icon.modulate.r, base_r), "volta ao normal depois do pisca")

	# Player emite e o HUD acompanha (compra, ataque, reset).
	p.arrow_rain_level = 0
	p._arrow_rain_counter = 0
	hud._on_arrow_rain_counter_changed(0, 0)
	check(not icon.visible, "nível 0 esconde")
	p.apply_upgrade("arrow_rain")
	check(icon.visible, "compra mostra")
	p._release_arrow()
	check(label.text == "2", "depois de 1 ataque mostra 2 (veio %s)" % label.text)
	p.reset_arrow_rain_counter()
	check(label.text == "1", "reset da wave volta pra 1")

	# Fade de "player embaixo da HUD".
	check(hud._fadeable_icons().has(icon), "ícone fica translúcido com o player embaixo")

	# Reposicionamento: com dash + chuva os ícones não se sobrepõem, chuva depois.
	hud.esquivando_skill_icon.visible = true
	hud.graviton_counter_icon.visible = false
	icon.visible = true
	await process_frame
	await process_frame
	var step: float = hud.ICON_ROW_STEP
	check(is_equal_approx(hud.esquivando_skill_icon.offset_left, hud.ICON_ROW_X0)
		and is_equal_approx(icon.offset_left, hud.ICON_ROW_X0 + step), "mobilidade + chuva lado a lado")
	check(hud.esquivando_skill_icon.offset_right <= icon.offset_left, "ícones não se sobrepõem")
	hud.repulsor_counter_icon.visible = true
	await process_frame
	await process_frame
	check(icon.offset_left > hud.repulsor_counter_icon.offset_left, "chuva fica depois do Repulsor")

	# Chip + build + painel de dano.
	check(hud.UPGRADE_DISPLAY_ORDER.has("arrow_rain"), "chip: ordem")
	check(hud._UPG_CAPS.get("arrow_rain", 0) == 4, "chip: cap 4")
	check(hud._UPG_PATHS.get("arrow_rain", "") == "res://assets/Hud/shop/upgrade/arrow_rain.png", "chip: arte")
	var atlas: AtlasTexture = hud._get_upgrade_icon_atlas("arrow_rain", 2)
	check(atlas != null and atlas.region == Rect2(38, 0, 38, 47), "chip: frame do nível 2 (%s)" % str(atlas.region if atlas else null))
	check(hud._BUILD_UPGRADE_IDS.has("arrow_rain"), "build do leaderboard (_BUILD_UPGRADE_IDS)")
	check(hud._DEV_RESPAWN_UPGRADE_IDS.has("arrow_rain"), "respawn do dev (_DEV_RESPAWN_UPGRADE_IDS)")
	var dp = load("res://scripts/ui/damage_panel.gd")
	check(dp.SOURCE_LABELS.get("arrow_rain", "") == "DMG_PANEL_ARROW_RAIN", "painel de dano")
	var rbm = load("res://scripts/ui/run_build_modal.gd")
	var in_modal := false
	for cat in rbm._CATEGORIES:
		for e in cat["entries"]:
			if e[0] == "arrow_rain":
				in_modal = e[1] == "SHOP_UPG_ARROW_RAIN"
	check(in_modal, "modal de build da run")
	check(load("res://scripts/ui/build_modal_test.gd")._UPGRADE_IDS.has("arrow_rain"), "cena de teste do modal")
	check("arrow_rain" in load("res://scripts/systems/skin_loadout.gd")._UPGRADE_IDS, "Amuleto da Descoberta (skin_loadout)")

	# Dev: lista do painel, catálogo (grupo volley, exclusivo) e botão gerado.
	var dev = load("res://scripts/ui/dev_panel.gd")
	check("arrow_rain" in dev._ALL_UPGRADE_IDS, "dev_panel._ALL_UPGRADE_IDS")
	var C = load("res://scripts/ui/dev/dev_catalog.gd")
	check(C.GROUPS.any(func(g): return g["id"] == "volley" and "arrow_rain" in g["ids"]), "dev catalog: grupo volley")
	check(C.upgrade_ids().has("arrow_rain") and C.kind("arrow_rain") == "upgrade" and C.max_level("arrow_rain") == 4, "dev catalog: id/kind/max")
	check(C.lock_reason("arrow_rain", {"multi_arrow": 1}, 2).get("type") == "exclusive", "dev: trava com multi_arrow")
	var tab = load("res://scripts/ui/dev/dev_build_tab.gd").new()
	root.add_child(tab)
	tab.refresh({}, {}, "player_first", func(_i, _l): return null)
	var row: Control = tab.row("arrow_rain")
	check(row != null and row.get_node_or_null("Pip4") != null, "dev: botão (linha com 4 pips) gerado")
	var got: Array = []
	tab.level_requested.connect(func(id, lvl): got.append([id, lvl]))
	if row != null and row.get_node_or_null("Pip3") != null:
		row.get_node("Pip3").pressed.emit()
	check(got == [["arrow_rain", 3]], "dev: clicar no pip 3 pede nível 3")

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
