extends Node2D

# Prévia da loja com compra extra (wave 4): contador ◆◆ + brilho nos cards.
# Seleciona 1 upgrade, depois o 2º, depois desmarca. Rodar com --write-movie.

class FakeWM extends Node:
	var wave_number: int = 4
	var wave_active: bool = false

var _shop: Node
var _t := 0.0
var _step := 0


func _ready() -> void:
	add_to_group("world")
	var wm := FakeWM.new()
	wm.add_to_group("wave_manager")
	add_child(wm)
	var player: Node2D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(-2000, -2000)
	add_child(player)
	player.set("gold", 60)
	_shop = load("res://scenes/ui/wave_shop.tscn").instantiate()
	add_child(_shop)


func _process(delta: float) -> void:
	_t += delta
	var plan := [[1.5, 0], [3.0, 2], [4.5, 2], [5.5, 0]]
	if _step < plan.size() and _t > plan[_step][0]:
		_shop.call("_buy_upgrade", plan[_step][1])
		_step += 1
