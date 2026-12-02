extends SceneTree

# Loja com compra extra: card que conflita com a seleção (Roleta x elemental/Joker)
# não pode brilhar — o clique nele não faz nada.

class FakeWM extends Node:
	var wave_number: int = 4
	var wave_active: bool = false

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var wm := FakeWM.new()
	wm.add_to_group("wave_manager")
	world.add_child(wm)
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set("gold", 200)
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	world.add_child(shop)
	await process_frame
	shop.upg_slots = [
		{"id": "elemental_roulette", "price": 25, "available": true},
		{"id": "fire_arrow", "price": 4, "available": true},
		{"id": "multi_arrow", "price": 4, "available": true},
	]
	shop._selected_upgrade_idxs.clear()
	shop._selected_upgrade_idxs.append(1)
	shop._refresh_button_states()
	var cards: Array = shop.upg_cards
	check(not cards[0].get_node("BonusGlow").visible, "Roleta não brilha com elemental escolhido")
	check(cards[2].get_node("BonusGlow").visible, "upgrade livre brilha")
	shop._selected_upgrade_idxs.clear()
	shop._selected_upgrade_idxs.append(0)
	shop._refresh_button_states()
	check(not cards[1].get_node("BonusGlow").visible, "elemental não brilha com Roleta escolhida")
	quit(1 if failures > 0 else 0)
