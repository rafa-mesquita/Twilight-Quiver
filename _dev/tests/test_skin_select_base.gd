extends SceneTree

const SETTINGS := "user://settings.cfg"
const SCENE_PATH := "res://scenes/ui/skin_select.tscn"
var failures := 0


func check(condition: bool, message: String) -> void:
	print("PASS " if condition else "FAIL ", message)
	failures += int(not condition)


func check_card_name(card: Control, expected: String) -> void:
	var labels := card.find_children("*", "Label", true, false)
	check(labels.any(func(label: Label) -> bool: return label.text == expected), "cartão exibe " + expected)
	card.free()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var had_settings := FileAccess.file_exists(SETTINGS)
	var original := FileAccess.get_file_as_bytes(SETTINGS) if had_settings else PackedByteArray()
	ConfigFile.new().save(SETTINGS)
	SkinLoadout.save_loadout(SkinLoadout.default_loadout(SkinLoadout.BASE_M))
	root.size = Vector2i(1920, 1080)
	var menu_music: AudioStreamPlayer = root.get_node("MenuAudio").get("_music")
	menu_music.stream = null
	var scene := load(SCENE_PATH) as PackedScene
	var screen := scene.instantiate()
	root.add_child(screen)
	await process_frame
	if "_base" in screen:
		await check_screen(screen)
	else:
		check(false, "a tela oferece seleção da base")
	screen.free()
	await process_frame
	if had_settings:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(original)
		file.close()
	elif FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	quit(1 if failures else 0)


func check_screen(screen: Node) -> void:
	check(screen._base == SkinLoadout.load_base(), "abre na base salva")
	check(not screen._base_bar.visible, "o seletor pertence ao modo Skins")
	screen._set_inv_mode("skins")
	var female_button: Button = screen._base_buttons[SkinLoadout.BASE_F]
	female_button.pressed.emit()
	await process_frame
	check(screen._current[&"body"].base == SkinLoadout.BASE_F and screen._current[&"shirt"].base == SkinLoadout.BASE_F,
		"troca corpo e camisa para a base feminina")
	check(screen._current[&"hair"].display_name == "Forest_Archer" and screen._current[&"cape"].display_name == "Forest_Archer",
		"selecionar Feminino pela primeira vez mostra a arqueira com capa")
	var kits: Array = screen._list_available_kits()
	check(kits.has("Picked"), "o inventário feminino oferece o kit Picked")
	screen._on_kit_picked("Picked")
	check(screen._selection_has_locked(), "a Picked pode ser vista antes da conquista e o botão Salvar fica bloqueado")
	var picked_quest: String = screen._last_locked_quest_key
	check(not picked_quest.is_empty() and tr(picked_quest) != picked_quest, "o requisito da Picked aparece traduzido no inventário")
	SkinLoadout.record_run({"itemless_duo_victory": true})
	screen._on_kit_picked("Picked")
	check(not screen._selection_has_locked(), "o inventário permite equipar a Picked após a conquista")
	SkinLoadout.save_loadout(screen._current)
	var picked := SkinLoadout.load_loadout()
	for slot in [&"body", &"legs", &"shirt", &"cape", &"quiver", &"hair", &"bow"]:
		check(picked[slot].base == SkinLoadout.BASE_F and picked[slot].display_name == "Picked",
			"equipamento salvo mantém a peça da Picked: " + slot)
	screen._on_kit_picked("Default")
	var original_bow: SkinPart = screen._current[&"bow"]
	var male_bow: SkinPart = SkinLoadout.default_loadout(SkinLoadout.BASE_M)[&"bow"]
	check(not screen._is_same_part(original_bow, male_bow), "o arco reutilizado tem identidade própria em cada base")
	screen._on_card_picked(&"bow", SkinLoadout.find_part(&"bow", "Gingerale"))
	check(screen._current[&"bow"] == original_bow, "o seletor recusa até um arco masculino com textura compartilhada")
	var renderer: SkinManager = screen.preview.get_node("Skin")
	var hair: AnimatedSprite2D = renderer.get_node("HairSprite")
	var original_frames := hair.sprite_frames
	var pirate_hair := SkinLoadout.find_part(&"hair", "Pirata")
	renderer.set_part(&"hair", pirate_hair)
	check(hair.sprite_frames == original_frames, "o sprite no jogo recusa um cabelo masculino sobre o corpo feminino")
	renderer.set_part(&"body", SkinLoadout.default_loadout(SkinLoadout.BASE_M)[&"body"])
	check(not hair.visible, "a troca de corpo remove as camadas da base anterior")
	screen._apply_to_preview()
	check(kits.has("Default") and not kits.has("Forest_Archer") and not kits.has("Pirata"), "a arqueira ocupa apenas o cartão Default feminino")
	SkinLoadout.record_run({"enemy_hearts_collected": 50, "started_with_three_items": true})
	var variant_names := {"Gingerale": "Honey", "Red_Velvet": "Cheesecake"}
	var toast := SkinUnlockToast.new()
	root.add_child(toast)
	for variant: String in variant_names:
		check(kits.has(variant), "seletor feminino oferece " + variant)
		screen._on_kit_picked(variant)
		SkinLoadout.save_loadout(screen._current)
		var restored := SkinLoadout.load_loadout()
		check_card_name(screen._make_kit_card(variant), variant_names[variant])
		check_card_name(screen._make_card(&"hair", restored[&"hair"]), variant_names[variant])
		check_card_name(screen._make_card(&"bow", restored[&"bow"]), variant_names[variant])
		toast._populate(variant_names[variant])
		check(toast._name_label.text == variant_names[variant], "aviso de desbloqueio exibe " + variant_names[variant])
		check(restored[&"hair"].texture.resource_path.ends_with("/fem/hair/" + variant + ".png")
			and restored[&"shirt"].display_name == variant and restored[&"bow"].display_name == variant,
			"kit selecionado no inventário recarrega na base feminina: " + variant)
	toast.free()
	var cards_scroll: ScrollContainer = screen.cards_scroll
	var starter_card: Control = screen.cards_grid.get_child(0)
	check(starter_card.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == "Archer"),
		"o cartão equipado da base feminina exibe Archer")
	check(cards_scroll.visible and cards_scroll.size.y >= 200, "há espaço para uma fileira inteira de cards")
	screen._set_active_slot(&"body")
	var bodies: Array = screen._available[&"body"]
	check(not bodies.is_empty() and bodies.all(func(part: SkinPart) -> bool: return part.base == SkinLoadout.BASE_F),
		"a aba Corpo contém apenas corpos femininos")
	screen._on_kit_picked("Default")
	check(screen._current[&"hair"].display_name == "Forest_Archer" and not screen._selection_has_locked(),
		"o kit Default feminino pode ser equipado desde o início")
	var male_button: Button = screen._base_buttons[SkinLoadout.BASE_M]
	male_button.pressed.emit()
	check(not screen._list_available_kits().has("Picked"), "o inventário masculino não oferece a Picked")
	for variant: String in variant_names:
		check_card_name(screen._make_kit_card(variant), variant)
	check(SkinLoadout.skin_label("Default", SkinLoadout.BASE_M) == "Default" and SkinLoadout.skin_label("Forest_Archer") == "Archer",
		"as peças da Archer têm o mesmo nome do kit e o kit masculino exibe Default")
	check(screen._current[&"body"].base == SkinLoadout.BASE_M and screen._current[&"cape"].display_name == "Default"
		and screen._current[&"hair"].display_name == "Default" and screen._list_available_kits().has("Pirata"),
		"a volta à base masculina recupera o corpo e a lista de kits")
