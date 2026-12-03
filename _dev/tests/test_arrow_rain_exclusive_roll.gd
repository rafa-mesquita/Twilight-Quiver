extends SceneTree

# Exclusividade na prática: rolar os slots da loja 200× nunca oferece o lado oposto da Salva.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)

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

func _offered(shop: Node, ids: Array) -> int:
	var n := 0
	for i in 200:
		shop._roll_upg_slots()
		for s in shop.upg_slots:
			if s["id"] in ids:
				n += 1
	return n

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(1))
	TranslationServer.set_locale("pt_BR")
	var wms := GDScript.new()
	wms.source_code = "extends Node\nvar wave_active: bool = false\nvar wave_number: int = 5\nfunc structure_levels() -> Dictionary:\n\treturn {}\n"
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

	check(_offered(shop, ["arrow_rain"]) > 0, "controle: sem nada, arrow_rain é oferecida em 200 rolagens")
	player.levels = {"multi_arrow": 1}
	check(_offered(shop, ["arrow_rain"]) == 0, "multi_arrow=1: nunca oferece arrow_rain (200x)")
	player.levels = {"double_arrows": 1}
	check(_offered(shop, ["arrow_rain"]) == 0, "double_arrows=1: nunca oferece arrow_rain (200x)")
	player.levels = {"arrow_rain": 1}
	check(_offered(shop, ["multi_arrow", "double_arrows"]) == 0, "arrow_rain=1: nunca oferece multi_arrow/double_arrows (200x)")
	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
