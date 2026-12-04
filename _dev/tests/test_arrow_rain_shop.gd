extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)

func _initialize() -> void:
	var shop: Node = load("res://scripts/ui/wave_shop.gd").new()
	var wm: Node = load("res://scripts/systems/wave_manager.gd").new()
	check(shop.UPGRADE_POOL.any(func(u): return u.id == "arrow_rain" and u.max_level == 4), "na loja")
	check(shop.EXCLUSIVE_PAIRS.any(func(g): return g.has("arrow_rain") and g.has("multi_arrow") and g.has("double_arrows")), "exclusivo na loja")
	check(wm.FREE_UPGRADE_POOL.any(func(u): return u.id == "arrow_rain"), "no boas-vindas")
	check(wm._UPGRADE_MUTEX_GROUPS.any(func(g): return g.has("arrow_rain") and g.has("multi_arrow") and g.has("double_arrows")), "grupo exclusivo do wave_manager")
	# sincronia: todo id de UPGRADE_POOL da loja que está no FREE pool bate; arrow_rain nos dois
	var free_ids: Array = wm.FREE_UPGRADE_POOL.map(func(u): return u.id)
	var shop_ids: Array = shop.UPGRADE_POOL.map(func(u): return u.id)
	check("arrow_rain" in free_ids and "arrow_rain" in shop_ids, "arrow_rain nos dois pools")
	check(shop.UPGRADE_CATEGORIES["arrow_rain"] == "SHOP_UPG_CAT_ARROW_VOLLEY", "categoria")
	check(shop.UPGRADE_TITLE_COLORS.has("arrow_rain"), "cor do título")
	check(shop._get_upgrade_descs_array("arrow_rain").size() == 4, "4 descs")
	check(shop._augment_title_for("arrow_rain") == "SHOP_UPG_ARROW_RAIN", "título do ver mais")
	check(shop._diamond_desc_key("arrow_rain") == "SHOP_DIAMANTE_DESC_ARROW_RAIN", "chave do diamante")
	for loc in ["pt_BR", "en", "es", "fr"]:
		TranslationServer.set_locale(loc)
		for k in ["SHOP_UPG_ARROW_RAIN", "SHOP_ARROW_RAIN_DESC_1", "SHOP_ARROW_RAIN_DESC_2", "SHOP_ARROW_RAIN_DESC_3", "SHOP_ARROW_RAIN_DESC_4", "SHOP_DIAMANTE_DESC_ARROW_RAIN", "DMG_PANEL_ARROW_RAIN"]:
			check(TranslationServer.translate(k) != k, "%s traduzida em %s" % [k, loc])
	TranslationServer.set_locale("pt_BR")
	check(load("res://assets/Hud/shop/upgrade/arrow_rain.png").get_size() == Vector2(152, 47), "carta 4×38×47")
	check(wm.FREE_REWARD_CARD_PATHS.has("arrow_rain") and ResourceLoader.exists(wm.FREE_REWARD_CARD_PATHS["arrow_rain"]), "arte no boas-vindas")
	check(wm.FREE_REWARD_CARD_PATHS["arrow_rain"] != wm.FREE_REWARD_CARD_PATHS["double_arrows"], "arte própria")
	await _check_volley_card_titles()

	# Player real: boas-vindas / amuleto filtram via _welcome_upgrade_pool e _player_blocks_upgrade
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	await process_frame
	p._diamond_upgrade_id = ""
	var has_id := func(pool: Array, id: String) -> bool:
		return pool.any(func(u): return u.id == id)
	check(has_id.call(wm._welcome_upgrade_pool(p), "arrow_rain"), "(a) player novo: boas-vindas inclui arrow_rain")
	check(not wm._player_blocks_upgrade(p, "arrow_rain"), "(a) player novo: não bloqueia")
	p.multi_arrow_level = 1
	check(wm._player_blocks_upgrade(p, "arrow_rain"), "(b) multi_arrow bloqueia arrow_rain")
	check(not has_id.call(wm._welcome_upgrade_pool(p), "arrow_rain"), "(b) boas-vindas sem arrow_rain com multi")
	p.multi_arrow_level = 0
	p.double_arrows_level = 1
	check(wm._player_blocks_upgrade(p, "arrow_rain"), "(b) double_arrows bloqueia arrow_rain")
	check(not has_id.call(wm._welcome_upgrade_pool(p), "arrow_rain"), "(b) boas-vindas sem arrow_rain com double")
	p.double_arrows_level = 0
	p.arrow_rain_level = 1
	check(wm._player_blocks_upgrade(p, "multi_arrow"), "(c) arrow_rain bloqueia multi_arrow")
	check(wm._player_blocks_upgrade(p, "double_arrows"), "(c) arrow_rain bloqueia double_arrows")
	check(wm._player_blocks_upgrade(p, "arrow_rain"), "(c) já possui")
	# (d) amuleto filtra o FREE_UPGRADE_POOL com _player_blocks_upgrade + _diamond_blocks_free (mesmo do boas-vindas)
	p.arrow_rain_level = 0
	var amulet_pool: Array = []
	for e in wm.FREE_UPGRADE_POOL:
		if not wm._player_blocks_upgrade(p, e["id"]) and not wm._diamond_blocks_free(p, e["id"]):
			amulet_pool.append(e)
	check(has_id.call(amulet_pool, "arrow_rain"), "(d) filtro do amuleto inclui arrow_rain p/ player novo")
	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)


func _check_volley_card_titles() -> void:
	var rain: Image = load("res://assets/Hud/shop/upgrade/arrow_rain.png").get_image()
	var multi: Image = load("res://assets/Hud/shop/upgrade/multi_arrow.png").get_image()
	check(rain.get_pixel(6, 7) == multi.get_pixel(6, 7) and rain.get_pixel(6, 8) == multi.get_pixel(6, 8),
		"Chuva de Flechas tem o mesmo preenchimento marrom da faixa no nível 1")
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	var card: Control = shop.upg_cards[0]
	var title: Label = card.get_node("TitleLabel")
	var description: Label = card.get_node("DescLabel")
	var price: Label = card.get_node("PriceLabel")
	var base_offsets: Vector2 = title.get_meta("base_horizontal_offsets")
	for id in ["multi_arrow", "double_arrows", "arrow_rain"]:
		for level in range(1, 5):
			shop._build_card(card, {"id": id, "name": shop._augment_title_for(id), "available": true}, level, "upgrade")
			var art: AtlasTexture = card.get_node("Bg").texture
			check(title.offset_left == base_offsets.x + 16.0 and art.region.position.x == (level - 1) * 38,
				"%s L%d usa o recuo da categoria e o quadro do nível" % [id, level])
			check(title.get_theme_color("font_color") == Color("e6bc96")
					and description.get_theme_color("font_color") == Color("3d1500")
					and price.get_theme_color("font_color") == Color("3d1500"),
				"%s L%d destaca apenas o título em marrom claro" % [id, level])
	shop._build_card(card, {"id": "fire_arrow", "name": "SHOP_UPG_FIRE_ARROW", "available": true}, 1, "upgrade")
	check(title.offset_left == base_offsets.x, "reutilizar o slot restaura o recuo das outras categorias")
	shop.queue_free()
