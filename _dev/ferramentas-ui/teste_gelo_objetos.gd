extends Node2D

# Prévia: flechas de gelo cravando em casa, poço, cerca e poste → mancha de gelo
# no desenho do objeto. Rodar com --write-movie.

const PROPS := [
	["res://scenes/world/props/casa.tscn", Vector2(-110, 40)],
	["res://scenes/world/props/poco.tscn", Vector2(-10, 40)],
	["res://scenes/world/props/cerca.tscn", Vector2(30, 40)],
	["res://scenes/world/props/cerca.tscn", Vector2(62, 40)],
	["res://scenes/world/props/cerca.tscn", Vector2(94, 40)],
	["res://scenes/world/props/poste.tscn", Vector2(135, 40)],
]
# [índice do objeto, deslocamento x do alvo, inclinação]
const SHOTS := [
	[0, -30.0, -20.0], [1, 0.0, 15.0], [2, -4.0, -10.0], [3, 6.0, 20.0],
	[4, 0.0, -15.0], [5, 0.0, 10.0], [0, 20.0, 25.0], [1, -5.0, -20.0],
	[0, -5.0, 0.0], [3, -8.0, -25.0],
]

@export var fire: bool = false  # true = flecha de fogo (brasa)
@export var curse: bool = false  # true = Disparo Profano (mancha + fumaça roxa)

var _props: Array = []
var _ents: Node2D
var _t := 0.0
var _shot := 0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("3b4a3a")
	bg.position = Vector2(-600, -400)
	bg.size = Vector2(1200, 800)
	bg.z_index = -10
	add_child(bg)
	_ents = Node2D.new()
	_ents.y_sort_enabled = true
	_ents.add_to_group("world")
	add_child(_ents)
	for d in PROPS:
		var p: Node2D = load(d[0]).instantiate()
		p.position = d[1]
		_ents.add_child(p)
		_props.append(p)
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.6, 3.6)
	cam.position = Vector2(10, -18)
	add_child(cam)


func _shape_of(prop: Node) -> Node2D:
	for c in prop.get_children():
		if c is StaticBody2D:
			for s in c.get_children():
				if s is CollisionShape2D:
					return s
	return null


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.5 + _shot * 0.4 and _shot < SHOTS.size():
		var s: Array = SHOTS[_shot]
		_shot += 1
		var prop: Node2D = _props[int(s[0])]
		var cs: Node2D = _shape_of(prop)
		var target: Vector2 = cs.global_position + Vector2(float(s[1]), 0)
		var from: Vector2 = target + Vector2(float(s[2]), 70)
		var a: Node2D = load("res://scenes/skills/arrow.tscn").instantiate()
		a.position = from
		a.direction = (target - from).normalized()
		a.rotation = a.direction.angle()
		a.is_ice = not fire and not curse
		a.is_fire = fire
		a.is_curse = curse
		_ents.add_child(a)
