extends SceneTree

# Botão "Vender" do pet: o tooltip que aparece no hover não pode roubar o mouse
# do botão (senão o hover pisca e o clique só pega no "pixel perfeito").

class FakeWM extends Node:
	var wave_number: int = 4
	var wave_active: bool = false

class FakeHud extends Node:
	const UPGRADE_DISPLAY_ORDER: Array[String] = []
	func _get_upgrade_icon_atlas(_id: String, _lvl: int) -> Texture2D:
		return null

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _catchers(n: Node, out: Array) -> void:
	if n is Control and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		out.append(n)
	for c in n.get_children():
		_catchers(c, out)


func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var wm := FakeWM.new()
	wm.add_to_group("wave_manager")
	world.add_child(wm)
	var hud := FakeHud.new()
	hud.add_to_group("hud")
	world.add_child(hud)
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(-3000, -3000)
	world.add_child(player)
	player.capivara_joe_level = 2
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	world.add_child(shop)
	await process_frame
	shop._refresh_pets_box()
	await process_frame
	await process_frame
	var btn: Button = null
	for col in shop.pets_box.get_children():
		for c in col.get_children():
			if c is Button:
				btn = c
	check(btn != null, "botão Vender existe")
	if btn == null:
		quit(1)
		return
	shop._on_pet_sell_hovered("capivara_joe", btn)
	for i in 4:
		await process_frame
	var tip: Control = shop._augment_tooltip
	var b: Rect2 = btn.get_global_rect()
	var t: Rect2 = tip.get_global_rect()
	print("botão ", b, " tooltip ", t)
	var catchers: Array = []
	_catchers(tip, catchers)
	check(catchers.is_empty(), "tooltip não pega mouse (pegam: %s)" % str(catchers.map(func(n): return n.get_class())))
	check(btn is PetSellButton, "botão Vender é a plaquinha em pixel art")
	check(btn.get_node_or_null("Face") != null and (btn.get_node("Face") as Control).show_behind_parent, "moldura desenhada atrás do texto")
	btn.pressed.emit()
	await process_frame
	check(shop._sell_confirm_dialog != null and shop._sell_confirm_dialog.visible, "clicar abre a confirmação de venda")
	quit(1 if failures > 0 else 0)
