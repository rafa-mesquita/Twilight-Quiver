extends SceneTree

const SETTINGS := "user://settings.cfg"
const PETAL := preload("res://assets/Hud/petals.png")
const PINK := Color("ffacd8")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	failures += int(not ok)


func has_price(parent: Node, price: int) -> bool:
	for node: Node in parent.find_children("*", "HBoxContainer", true, false):
		if not node.is_visible_in_tree() or node.get_child_count() != 2:
			continue
		var label := node.get_child(0) as Label
		var icon := node.get_child(1) as TextureRect
		if label and icon and icon.texture == PETAL and label.text.ends_with(str(price)) and label.get_theme_color("font_color") == PINK:
			return true
	return false


func run() -> void:
	for sound: AudioStreamPlayer in root.get_node("MenuAudio").find_children("*", "AudioStreamPlayer", false, false):
		sound.stream = null
	var existing := FileAccess.file_exists(SETTINGS)
	var previous := FileAccess.get_file_as_bytes(SETTINGS) if existing else PackedByteArray()
	ConfigFile.new().save(SETTINGS)
	PetalBank.deposit(391)
	var shop: Node = load("res://scenes/ui/loja_petalas.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	var card: Control = shop._grid.get_child(0)
	check(shop._selected.id == "Red_Hair" and has_price(card, 150), "cartão de skin mostra preço rosa seguido da pétala")
	check(has_price(shop._buy_button, 150), "botão de compra mostra preço rosa seguido da pétala")
	for parent: Node in [card, shop._preview_slot]:
		var shadow := parent.find_child("Shadow", true, false)
		check(shadow != null and shadow.get_index() == 0, "sombra sob as camadas da skin em " + str(parent.name))
	shop._buy_button.pressed.emit()
	check(shop._confirm_modal != null and has_price(shop._confirm_modal, 150), "confirmação apresenta o mesmo preço e ícone")
	shop._close_confirm()
	SkinLoadout.mark_skin_purchased("Red_Hair")
	shop._select(shop._selected)
	check(shop._buy_button.disabled and not has_price(shop._buy_button, 150), "peça já adquirida mostra apenas o estado de compra")
	shop._set_category("itens")
	var item: Dictionary = shop._catalog_for("itens").back()
	shop._select(item)
	check(shop._buy_button.disabled and not has_price(shop._buy_button, item.price), "saldo insuficiente desativa a compra")
	check(has_price(shop._grid.get_child(-1), item.price), "preço nos cartões de itens usa a mesma apresentação")
	check(shop._preview_slot.find_child("Shadow", true, false) == null, "itens mantêm seu ícone")
	shop.free()
	if existing:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(previous)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	quit(int(failures > 0))
