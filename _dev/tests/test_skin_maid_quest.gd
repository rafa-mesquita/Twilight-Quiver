extends SceneTree

const SETTINGS := "user://settings.cfg"
const SLOTS := [&"hair", &"cape", &"bow", &"quiver", &"shirt", &"legs"]
var failures := 0


func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func check_unlocks(purchased: bool) -> void:
	check(SkinLoadout.is_kit_unlocked("Maid") == purchased, "liberação do kit acompanha a compra: %s" % purchased)
	for base in [SkinLoadout.BASE_F, SkinLoadout.BASE_M]:
		var parts := SkinLoadout.get_parts_by_skin_name("Maid", base)
		if base == SkinLoadout.BASE_M:
			check(parts.is_empty(), "peças da Lacewing são exclusivas da base feminina")
			continue
		for slot in SLOTS:
			var part: SkinPart = parts.get(slot)
			check(part != null and part.display_name == "Maid" and SkinLoadout.is_unlocked(part) == purchased,
				"%s/%s acompanha a compra: %s" % [base, slot, purchased])


func _run() -> void:
	var had_save := FileAccess.file_exists(SETTINGS)
	var original := FileAccess.get_file_as_bytes(SETTINGS) if had_save else PackedByteArray()
	ConfigFile.new().save(SETTINGS)
	var menu_music: AudioStreamPlayer = root.get_node("MenuAudio").get("_music")
	menu_music.stream = null
	var shop: Node = load("res://scenes/ui/loja_petalas.tscn").instantiate()
	root.add_child(shop)
	check(SkinLoadout.kit_base("Maid") == SkinLoadout.BASE_F, "kit com base feminina")
	var entries: Array = shop._catalog_for("skins")
	var ids := entries.map(func(entry: Dictionary) -> String: return entry.id)
	var ix := ids.find("Maid")
	check(ix > 0 and ix == ids.find("World_Cup") + 1, "Maid ao lado de World Cup na loja")
	check_unlocks(false)
	var screen: Node = load("res://scenes/ui/skin_select.tscn").instantiate()
	root.add_child(screen)
	screen._set_inv_mode("skins")
	for base in [SkinLoadout.BASE_M, SkinLoadout.BASE_F]:
		screen._set_base(base)
		check(screen._list_available_kits().has("Maid") == (base == SkinLoadout.BASE_F), "lista de kits da base %s" % base)
		var hair: Array = screen._available[&"hair"]
		check(hair.any(func(piece: SkinPart) -> bool: return piece.display_name == "Maid" and not SkinLoadout.is_unlocked(piece)) == (base == SkinLoadout.BASE_F),
			"cabelo da Lacewing segue a base selecionada: %s" % base)
	if ix >= 0:
		var entry: Dictionary = entries[ix]
		check(shop._display_name(entry) == "Lacewing", "a oferta e a confirmação usam o nome Lacewing")
		check(entry.price == 350 and entry.price == entries[ids.find("World_Cup")].price, "kit custa 350 pétalas")
		var preview: Dictionary = shop._parts_for(entry)
		var body: SkinPart = preview.get(&"body")
		var mask_part: SkinPart = preview.get(&"cape")
		check(body != null and body.base == SkinLoadout.BASE_F and body.display_name == "Default", "loja usa o corpo feminino Default")
		check(mask_part != null and mask_part.display_name == "Maid", "loja usa a máscara branca da Maid")
		PetalBank.deposit(350)
		shop._confirm_purchase(entry)
		check(PetalBank.get_total() == 0 and shop._is_owned(entry), "compra debita o preço e persiste a posse")
		check_unlocks(true)
		for child in shop.get_children():
			if child is AudioStreamPlayer and child.playing:
				await child.finished
		await process_frame
	screen.free()
	shop.free()
	await process_frame
	if had_save:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(original)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	quit(1 if failures else 0)
