extends Node2D

# Prévia: flechas de gelo cravando em árvores, poste e torre → mancha de gelo no
# desenho do objeto. Rodar com --write-movie.

const PROPS := [
	["res://scenes/world/props/arvore.tscn", 1.0, Vector2(-80, 20)],
	["res://scenes/world/props/arvore_2.tscn", 1.3, Vector2(-15, 20)],
	["res://scenes/world/props/poste.tscn", 1.0, Vector2(45, 20)],
	["res://scenes/world/props/arvore.tscn", 1.69, Vector2(110, 20)],
]
const SHOTS_PER_PROP := 3

var _props: Array = []
var _ents: Node2D
var _t := 0.0
var _shot := 0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("3b4a3a")
	bg.position = Vector2(-400, -300)
	bg.size = Vector2(800, 600)
	bg.z_index = -10
	add_child(bg)
	_ents = Node2D.new()
	_ents.y_sort_enabled = true
	_ents.add_to_group("world")
	add_child(_ents)
	for d in PROPS:
		var p: Node2D = load(d[0]).instantiate()
		p.scale = Vector2.ONE * float(d[1])
		p.position = d[2]
		_ents.add_child(p)
		_props.append(p)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4.4, 4.4)
	cam.position = Vector2(15, -12)
	add_child(cam)


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.5 + _shot * 0.35 and _shot < SHOTS_PER_PROP * _props.size():
		var prop: Node2D = _props[_shot % _props.size()]
		var k: int = _shot / _props.size()
		_shot += 1
		var a: Node2D = load("res://scenes/skills/arrow.tscn").instantiate()
		var cs: Node2D = prop.get_node((prop as BreakableProp).body_shape_path)
		var target: Vector2 = prop.position + cs.position * prop.scale.x + Vector2([-3, 2, 0][k], 0)
		var from: Vector2 = target + Vector2([-30, 25, 5][k], 60)
		a.position = from
		a.direction = (target - from).normalized()
		a.rotation = a.direction.angle()
		a.is_ice = true
		_ents.add_child(a)
