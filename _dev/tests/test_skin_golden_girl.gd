extends SceneTree

const KIT := "Golden_Girl"
const SETTINGS := "user://settings.cfg"
const QUEST_LABEL := "PLAYER_QUEST_GOLDEN_GIRL"

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var had_settings := FileAccess.file_exists(SETTINGS)
	var backup := FileAccess.get_file_as_bytes(SETTINGS) if had_settings else PackedByteArray()
	ConfigFile.new().save(SETTINGS)
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var game_state := root.get_node("GameState")
	game_state.dev_godmode = true
	var dev_player := _new_player(world)
	_pick_up(world, dev_player, 1000)
	_check(not SkinLoadout.is_kit_unlocked(KIT, SkinLoadout.BASE_F), "godmode não libera a skin")
	dev_player.free()
	game_state.dev_godmode = false
	var player := _new_player(world)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	hud._auto_send_enabled = false
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	world.add_child(shop)
	var quest := SkinLoadout.get_quest_for(KIT, SkinLoadout.BASE_F)
	_check(quest.get("value") == 1000 and quest.get("label") == QUEST_LABEL, "quest de 1.000 de ouro")
	_check(not SkinLoadout.is_kit_unlocked(KIT, SkinLoadout.BASE_F), "uma conta nova começa com a skin bloqueada")

	_pick_up(world, player, 600)
	_check(player.spend_gold(500), "compra usa 500 de ouro da carteira")
	player.capivara_joe_level = 1
	shop._sell_pet("capivara_joe")
	_check(player.gold > 100, "a venda reembolsa ouro na carteira")
	_check(hud._collect_run_stats(1).get("gold_collected") == 600, "o reembolso não conta ouro pela segunda vez")
	_check(not SkinLoadout.evaluate_live_unlocks(hud._collect_run_stats(1)).has(KIT), "600 não dispara o aviso")
	hud._save_run_progress_like_death()
	_check(SkinLoadout.quest_progress_suffix(quest).ends_with("600 / 1000"), "o menu mostra o recorde da run")
	player.free()

	player = _new_player(world)
	hud._connect_player_signals()
	_check(hud._collect_run_stats(1).get("gold_collected") == 0, "a nova run começa em zero")
	_pick_up(world, player, 999)
	_check(player.spend_gold(990), "gastar ouro durante a run")
	var stats: Dictionary = hud._collect_run_stats(1)
	_check(not SkinLoadout.evaluate_live_unlocks(stats).has(KIT), "999 mais a run anterior não disparam o aviso")
	_check(not SkinLoadout.is_kit_unlocked(KIT, SkinLoadout.BASE_F), "999 mais a run anterior não liberam a skin")
	hud._poll_skin_unlocks(0.5)
	_check(not hud._skin_unlock_toasted.has(KIT), "HUD mantém o aviso oculto em 999")
	_pick_up(world, player, 1)
	_check(player.gold == 10, "saldo fica abaixo do requisito")
	_check(hud._skin_unlock_toasted.has(KIT), "HUD avisa a conquista em 1.000 de ouro coletado")
	_check(hud._skin_unlocks_saved_during_run == [KIT], "a celebração do fim da run mantém a conquista já gravada")
	_check(SkinLoadout.is_kit_unlocked(KIT, SkinLoadout.BASE_F), "desbloqueio já está gravado no instante da coleta")
	hud._save_run_progress_like_death()
	_check(SkinLoadout.is_kit_unlocked(KIT, SkinLoadout.BASE_F), "sair da run grava o desbloqueio")
	_check(not SkinLoadout.record_run({"gold_collected": 2}).has(KIT), "uma run menor não repete o desbloqueio")
	_check(SkinLoadout.is_kit_unlocked(KIT, SkinLoadout.BASE_F), "a skin continua desbloqueada depois da run menor")
	_check(SkinLoadout.quest_progress_suffix(quest).ends_with("1000 / 1000"), "o recorde permanece em 1.000")
	_check_art()
	await create_timer(1.3).timeout
	world.free()
	if had_settings:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(backup)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	print("FAILURES: ", failures)
	quit(int(failures > 0))


func _check_art() -> void:
	_check(SkinLoadout.kit_base(KIT) == SkinLoadout.BASE_F, "kit no catálogo feminino")
	_check(SkinLoadout.get_parts_by_skin_name(KIT, SkinLoadout.BASE_M).is_empty(), "kit ausente do catálogo masculino")
	var parts := SkinLoadout.kit_preview_parts(KIT)
	SkinLoadout.save_loadout(parts)
	var equipped := SkinLoadout.load_loadout()
	var preview: Node = load("res://scenes/ui/player_preview.tscn").instantiate()
	root.add_child(preview)
	SkinLoadout.apply_to(preview)
	var glow := preview.get_node_or_null("GoldenGirlGlow") as CanvasItem
	_check(glow != null and glow.visible and glow.get_index() < preview.get_node("BowBackSprite").get_index(),
		"conjunto completo tem brilho atrás dos sprites")
	if glow != null:
		var glow_material := glow.material as ShaderMaterial
		_check(glow_material.get_shader_parameter("halo_strength") == 0.0,
			"prévia preserva as cintilações sem recortar a luz difusa")
	var manager: SkinManager = preview.get_node("Skin")
	manager.set_part(&"cape", null)
	_check(glow == null or not glow.visible, "tirar uma peça remove o brilho")
	manager.set_part(&"cape", equipped.get(&"cape"))
	_check(glow != null and glow.visible, "reequipar a última peça restaura o brilho")
	var ashen := SkinLoadout.get_parts_by_skin_name("Ashen", SkinLoadout.BASE_F)
	manager.set_part(&"body", ashen.get(&"body"))
	_check(glow == null or not glow.visible, "personalizar o corpo feminino remove o brilho")
	manager.set_part(&"body", equipped.get(&"body"))
	var sash := SkinPart.new()
	sash.slot = &"alfaja"
	sash.base = SkinLoadout.BASE_F
	sash.texture = (equipped[&"shirt"] as SkinPart).texture
	manager.set_part(&"alfaja", sash)
	_check(glow == null or not glow.visible, "acrescentar uma faixa remove o brilho")
	manager.set_part(&"alfaja", null)
	_check(glow != null and glow.visible, "voltar ao kit original restaura o brilho")
	manager.set_part(&"body", SkinLoadout.default_loadout(SkinLoadout.BASE_M).get(&"body"))
	_check(glow == null or not glow.visible, "trocar de base remove o brilho")
	preview.free()
	var world_sizes := {&"hair": Vector2(192, 256), &"shirt": Vector2(192, 256),
		&"legs": Vector2(192, 256), &"cape": Vector2(192, 256),
		&"quiver": Vector2(192, 224), &"bow": Vector2(160, 64)}
	for slot in world_sizes:
		var part: SkinPart = equipped.get(slot)
		_check(part != null and part.display_name == KIT, "%s equipa a peça Golden Girl" % slot)
		if part != null and part.display_name == KIT:
			_check(part.texture.get_size() == world_sizes[slot], "%s usa a grade de animação do jogo" % slot)
			if slot == &"bow":
				_check(part.texture_back != null and part.texture_back.get_size() == Vector2(192, 224), "arco mantém a camada traseira")
	var cape: SkinPart = equipped.get(&"cape")
	if cape != null and cape.display_name == KIT:
		var mask := cape.texture.get_image().get_region(Rect2i(0, 0, 32, 32))
		var gems := 0
		for y in mask.get_height():
			for x in mask.get_width():
				gems += int(mask.get_pixel(x, y) == Color("48c9a6"))
		var gem := Vector2i(18, 15)
		var inside := mask.get_pixelv(gem) == Color("48c9a6")
		for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			inside = inside and mask.get_pixelv(gem + direction).a == 1.0
		_check(gems == 1 and inside, "máscara tem um único píxel turquesa dentro do tecido")
	var portrait_layers := {&"hair": "hair", &"shirt": "shirt", &"cape": "cape"}
	for slot in portrait_layers:
		var path := ShopPlayerFace.resolve_texture_path(portrait_layers[slot], equipped.get(slot))
		_check(path.ends_with("/golden_girl.png") and load(path).get_size() == Vector2(858, 66), "retrato %s tem os 13 quadros" % slot)
	_check_portrait_mask(equipped)
	var original_locale := TranslationServer.get_locale()
	for locale in ["pt_BR", "en", "es", "fr"]:
		TranslationServer.set_locale(locale)
		var description := TranslationServer.translate(QUEST_LABEL)
		_check(description != QUEST_LABEL and description.replace(" ", "").replace(".", "").replace(",", "").contains("1000"), "requisito traduzido em %s" % locale)
	TranslationServer.set_locale(original_locale)


func _check_portrait_mask(equipped: Dictionary) -> void:
	var mask_texture: Texture2D = load(ShopPlayerFace.resolve_texture_path("cape", equipped.get(&"cape")))
	var shirt_texture: Texture2D = load(ShopPlayerFace.resolve_texture_path("shirt", equipped.get(&"shirt")))
	var head_texture: Texture2D = load(ShopPlayerFace.resolve_texture_path("head", equipped.get(&"body")))
	var head := head_texture.get_image()
	var first := head.get_region(Rect2i(0, 0, 66, 66)).get_used_rect().position
	var mask := mask_texture.get_image()
	var covered := true
	for frame in 13:
		var cell := Rect2i(frame * 66, 0, 66, 66)
		var origin := cell.position + head.get_region(cell).get_used_rect().position - first
		for x in range(17, 24):
			covered = covered and mask.get_pixelv(origin + Vector2i(x, 38)).a == 1.0
		for y in range(43, 65):
			covered = covered and mask.get_pixelv(origin + Vector2i(36, y)).a == 1.0
	_check(covered, "os 13 quadros cobrem a junção da bochecha e unem a máscara à gola")
	var shirt := shirt_texture.get_image()
	var colors: Dictionary = {}
	for y in 66:
		for x in 66:
			var color := shirt.get_pixel(x, y)
			if color.a > 0:
				colors[color] = true
	_check(colors.size() == 4, "a blusa é uma camada amarela simples, separada das joias da máscara")


func _new_player(world: Node) -> Node:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	return player


func _pick_up(world: Node, player: Node, amount: int) -> void:
	var coin: Node = load("res://scenes/pickups/gold.tscn").instantiate()
	coin.value = amount
	world.add_child(coin)
	coin.body_entered.emit(player)
	coin.body_entered.emit(player)
	coin.free()


func _check(condition: bool, message: String) -> void:
	print("PASS " if condition else "FAIL ", message)
	failures += int(not condition)
