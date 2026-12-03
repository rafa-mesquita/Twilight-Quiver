extends SceneTree

# Painel da direita da loja mostra as estruturas que você tem (ícone + nível),
# numa linha ESTRUTURAS abaixo de ALIADOS/ITENS. Sem estrutura: um chip vazio "—".

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


class FakePlayer:
	extends Node2D
	var levels: Dictionary = {}
	var gold: int = 0
	var joker_used: bool = false
	var joker_uses_this_run: int = 0

	func get_upgrade_count(id: String) -> int:
		return int(levels.get(id, 0))

	func pet_level_cap(_id: String) -> int:
		return 4


func _labels_text(n: Node) -> Array:
	var out: Array = []
	for c in n.find_children("*", "Label", true, false):
		out.append((c as Label).text)
	return out


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	TranslationServer.set_locale("pt_BR")
	var wms := GDScript.new()
	wms.source_code = "extends Node\nvar wave_active: bool = false\nvar wave_number: int = 5\nvar lv: Dictionary = {}\nfunc structure_levels() -> Dictionary:\n\treturn lv\n"
	wms.reload()
	var wm := Node.new()
	wm.set_script(wms)
	wm.add_to_group("wave_manager")
	root.add_child(wm)
	var player := FakePlayer.new()
	player.add_to_group("player")
	root.add_child(player)

	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	await process_frame

	var header: Label = shop.get_node_or_null("Root/StatsCard/StructuresHeader") as Label
	var box: Control = shop.get_node_or_null("Root/StatsCard/StructuresBox") as Control
	check(header != null and header.text == "SHOP_HEADER_STRUCTURES", "painel tem o cabeçalho ESTRUTURAS")
	check(box != null, "painel tem a StructuresBox")
	check(shop.has_method("_refresh_structures_box"), "loja tem _refresh_structures_box")
	if box == null or not shop.has_method("_refresh_structures_box"):
		print("FAILURES: ", failures)
		quit(1)
		return

	# Sem estruturas: 1 chip vazio.
	shop._refresh_structures_box()
	await process_frame
	check(box.get_child_count() == 1 and _labels_text(box).has("—"), "sem estrutura: 1 chip vazio \"—\"")

	# Com estruturas: um chip por estrutura, na ordem do catálogo, com o nível.
	wm.lv = {"healing_fountain": 3, "arrow_tower": 2}
	shop._refresh_structures_box()
	await process_frame
	check(box.get_child_count() == 2, "2 estruturas → 2 chips (veio %d)" % box.get_child_count())
	if box.get_child_count() == 2:
		var c0: Node = box.get_child(0)
		var c1: Node = box.get_child(1)
		check(String(c0.get_meta("aug_id", "")) == "arrow_tower" and String(c1.get_meta("aug_id", "")) == "healing_fountain", "ordem do catálogo (torre antes da fonte)")
		check(_labels_text(c0).has("2"), "torre mostra nível 2")
		check(_labels_text(c1).has("MAX"), "fonte nível 3 mostra MAX")
		var icon: TextureRect = c0.find_children("*", "TextureRect", true, false)[0] if not c0.find_children("*", "TextureRect", true, false).is_empty() else null
		check(icon != null and icon.texture != null, "chip tem o ícone da estrutura")

	# Todas as 7: cabem na largura do painel.
	var all := {}
	for e in StructureCatalog.ENTRIES:
		all[String(e["id"])] = 1
	wm.lv = all
	shop._refresh_structures_box()
	await process_frame
	await process_frame
	check(box.get_child_count() == StructureCatalog.ENTRIES.size(), "7 estruturas → 7 chips")
	var card: Control = shop.get_node("Root/StatsCard")
	var box_rect: Rect2 = box.get_global_rect()
	var card_rect: Rect2 = card.get_global_rect()
	check(box_rect.end.x <= card_rect.end.x and box_rect.position.x >= card_rect.position.x, "7 chips cabem na largura do painel")
	check(box_rect.end.y <= card_rect.end.y, "linha cabe na altura do painel (box %s, card %s)" % [box_rect, card_rect])

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
