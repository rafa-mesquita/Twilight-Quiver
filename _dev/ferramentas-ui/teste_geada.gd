extends Node2D

# Prévia: geada animada (FrostFloorFx). Três áreas do gelo L2 (mesma da flecha,
# do Mago de Gelo e da Torre Glacial) nascendo em sequência + o campo da Brisa
# Gelada. Rodar com --write-movie.

const AREA := "res://scenes/skills/ice_slow_area.tscn"
const FIELD := "res://scenes/skills/frostwisp_field.tscn"
const SPAWNS := [
	[0.5, AREA, Vector2(-120, -35)],
	[1.1, AREA, Vector2(0, -35)],
	[1.7, AREA, Vector2(120, -35)],
	[2.6, FIELD, Vector2(0, 55)],
]

var _ents: Node2D
var _t := 0.0
var _next := 0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("6b5862")
	bg.position = Vector2(-400, -300)
	bg.size = Vector2(800, 600)
	bg.z_index = -10
	bg.z_as_relative = false
	add_child(bg)
	_ents = Node2D.new()
	_ents.y_sort_enabled = true
	_ents.add_to_group("world")
	add_child(_ents)
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.8, 3.8)
	cam.position = Vector2(0, 5)
	add_child(cam)


func _process(delta: float) -> void:
	_t += delta
	while _next < SPAWNS.size() and _t >= float(SPAWNS[_next][0]):
		var d: Array = SPAWNS[_next]
		_next += 1
		var n: Node2D = load(d[1]).instantiate()
		if "lifetime" in n:
			n.lifetime = 5.5  # duração real da área da flecha L2
		n.position = d[2]
		_ents.add_child(n)
