extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
	else:
		failures += 1
		print("FAIL ", message)

func _run() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	await _check_shop(player, false, [1, 3, 6])
	await _check_shop(player, true, [0, 1, 3, 6])
	player.queue_free()
	await create_timer(0.65).timeout
	call_deferred("quit", int(failures > 0))

func _check_shop(player: Node, lucky: bool, costs: Array[int]) -> void:
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	shop._lucky_first_roll_free = lucky
	player.gold = 0
	shop._refresh_global_reroll()
	var button: TextureButton = shop.get_node("Root/GlobalReroll/Btn")
	var price: Label = shop.get_node("Root/GlobalReroll/CostLabel")
	if lucky:
		_check(not button.disabled and price.text == "0", "gift is enabled with no gold")
		button.pressed.emit()
		_check(player.gold == 0 and button.disabled and price.text == "1", "gift leaves one-coin roll next")
		shop._on_global_reroll()
		_check(price.text == "1" and player.gold == 0, "an unaffordable reroll leaves the price unchanged")
	else:
		_check(button.disabled and price.text == "1", "normal shop starts at one coin")
	var start := int(lucky)
	player.add_gold(10)
	shop._refresh_global_reroll()
	for index in range(start, costs.size()):
		var cost: int = costs[index]
		var previous_gold: int = player.gold
		var context := "%s reroll %d" % ["lucky" if lucky else "normal", index + 1]
		_check(price.text == str(cost) and not button.disabled, context + " displays " + str(cost))
		button.pressed.emit()
		_check(player.gold == previous_gold - cost, context + " charges " + str(cost))
	_check(button.disabled and price.text == "—" and player.gold == 0, "paid sequence ends after spending ten coins")
	var final_index: int = shop._global_rerolls_used
	shop._on_global_reroll()
	_check(final_index == costs.size() and shop._global_rerolls_used == final_index, "shop enforces its full reroll limit")
	shop.queue_free()
	await process_frame
