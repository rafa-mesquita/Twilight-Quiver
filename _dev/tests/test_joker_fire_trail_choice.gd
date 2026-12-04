extends SceneTree

# Coringa (Último Desejo) que leva o Fogo ao L2 tem que abrir a escolha de rastro
# (player x flecha), igual à compra normal. Fogo L2→L3 ou outro upgrade: não abre.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


class FakePlayer:
	extends Node2D
	var levels: Dictionary = {"fire_arrow": 1, "hp": 3}
	var gold: int = 0
	var joker_used: bool = false
	var joker_uses_this_run: int = 0
	var fire_trail_variant: String = "player_first"

	func get_upgrade_count(id: String) -> int:
		return int(levels.get(id, 0))

	func apply_upgrade(id: String) -> void:
		levels[id] = int(levels.get(id, 0)) + 1

	func pet_level_cap(_id: String) -> int:
		return 4


func _run_case(player: FakePlayer, pick: String, trail: String = "") -> Dictionary:
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	await process_frame
	var state := {"closed": false}
	shop.closed.connect(func() -> void: state["closed"] = true)
	shop._open_joker_modal()
	await process_frame
	shop._joker_selected_id = pick
	shop._on_joker_confirm()
	await process_frame
	state["fire_modal"] = shop._fire_choice_modal != null and is_instance_valid(shop._fire_choice_modal)
	state["closed_before_pick"] = state["closed"]
	if state["fire_modal"] and not trail.is_empty():
		var card := (shop._fire_choice_modal as Control).find_child(trail, true, false) as Button
		if card != null:
			for pressed: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.position = card.get_global_rect().get_center()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = pressed
				root.push_input(click, true)
		state["closed_after_pick"] = state["closed"] and shop._fire_choice_modal == null
	shop.queue_free()
	await process_frame
	return state


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	TranslationServer.set_locale("pt_BR")
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world  # o som de "próxima wave" pendura na cena atual
	var player := FakePlayer.new()
	player.add_to_group("player")
	root.add_child(player)

	# Fogo L1 → L2 pelo coringa: abre a escolha, loja ainda não fecha.
	var r1: Dictionary = await _run_case(player, "fire_arrow", "arrow_first")
	check(player.get_upgrade_count("fire_arrow") == 2, "coringa subiu o Fogo pra L2")
	check(r1["fire_modal"], "coringa no Fogo L2: abre a escolha de rastro")
	check(not r1["closed_before_pick"], "coringa no Fogo L2: loja só fecha depois da escolha")
	check(r1["closed_after_pick"] and player.fire_trail_variant == "arrow_first", "carta da flecha aplica a escolha e fecha a loja")
	player.levels["fire_arrow"] = 1
	var player_choice: Dictionary = await _run_case(player, "fire_arrow", "player_first")
	check(player_choice["closed_after_pick"] and player.fire_trail_variant == "player_first", "carta do player aplica a escolha e fecha a loja")

	# Fogo L2 → L3 pelo coringa: nada de escolha.
	var r2: Dictionary = await _run_case(player, "fire_arrow")
	check(not r2["fire_modal"], "coringa no Fogo L3: não abre escolha")
	check(r2["closed"], "coringa no Fogo L3: loja fecha direto")

	# Outro upgrade: nada de escolha.
	var r3: Dictionary = await _run_case(player, "hp")
	check(not r3["fire_modal"], "coringa em outro upgrade: não abre escolha")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
