extends Node2D

# Prévia das animações do cogumelo da Capivara: nascem em sequência, idle com
# esporos, player pega (velocidade / cura / L3 os dois) e inimigo pisa no de dano.

const MUSH := "res://scenes/allies/capivara_mushroom.tscn"
const SPOTS := [Vector2(-45, 6), Vector2(-15, -14), Vector2(15, 6), Vector2(45, -14)]

var _ents: Node2D
var _player: Node2D
var _mush: Array = []
var _t := 0.0
var _done := {}


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("3b4a3a")
	bg.position = Vector2(-400, -300)
	bg.size = Vector2(800, 600)
	add_child(bg)
	_ents = Node2D.new()
	_ents.y_sort_enabled = true
	_ents.add_to_group("world")
	add_child(_ents)
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.position = Vector2(-70, 30)
	_ents.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	var cam := Camera2D.new()
	cam.zoom = Vector2(5, 5)
	cam.position = Vector2(0, 0)
	add_child(cam)


func _once(key: String, at: float) -> bool:
	if _t >= at and not _done.has(key):
		_done[key] = true
		return true
	return false


func _pick(i: int, pos: Vector2) -> void:
	_player.position = pos
	_mush[i]._on_body_entered(_player)


func _process(delta: float) -> void:
	_t += delta
	for i in SPOTS.size():
		if _once("spawn%d" % i, 0.4 + i * 0.45):
			var m: Node2D = load(MUSH).instantiate()
			m.is_damage_variant = (i == 3)
			m.position = SPOTS[i]
			_ents.add_child(m)
			_mush.append(m)
	# Velocidade (HP cheio).
	if _once("pick0", 4.0):
		_player.hp = _player.max_hp
		_pick(0, SPOTS[0] + Vector2(0, 8))
	# Cura (HP baixo).
	if _once("pick1", 5.4):
		_player.hp = _player.max_hp * 0.3
		_pick(1, SPOTS[1] + Vector2(0, 8))
	# L3: cura + velocidade.
	if _once("pick2", 6.8):
		_player.capivara_joe_level = 3
		_player.hp = _player.max_hp * 0.3
		_pick(2, SPOTS[2] + Vector2(0, 8))
	# Inimigo pisa no de dano.
	if _once("enemy", 8.2):
		var e := Node2D.new()
		e.add_to_group("enemy")
		_ents.add_child(e)
		_mush[3]._on_body_entered(e)
