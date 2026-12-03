extends Node2D

# Prévia: animação da geada (FrostFloorFx) na área de slow do Leno (rosa) e na
# poça da Fúria da Maré (azul). Rodar com --write-movie.

const LENO := "res://scenes/allies/leno_slow_area.tscn"
const ARROW_SCRIPT := "res://scripts/skills/arrow.gd"
const SPAWNS := [
	[0.4, "leno", Vector2(-75, -20)],
	[0.9, "agua", Vector2(45, -30)],
	[1.4, "agua", Vector2(85, 10)],
	[1.9, "leno", Vector2(-35, 40)],
	[2.3, "agua", Vector2(40, 45)],
]

var _ents: Node2D
var _arrow_script: Script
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
	_arrow_script = load(ARROW_SCRIPT)
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.8, 3.8)
	cam.position = Vector2(0, 8)
	add_child(cam)


func _process(delta: float) -> void:
	_t += delta
	while _next < SPAWNS.size() and _t >= float(SPAWNS[_next][0]):
		var d: Array = SPAWNS[_next]
		_next += 1
		if d[1] == "leno":
			var n: Node2D = load(LENO).instantiate()
			n.lifetime = 3.5
			n.position = d[2]
			_ents.add_child(n)
		else:
			# Mesmos valores da poça do jogo (arrow.gd _spawn_tide_puddle).
			var a := _arrow_script
			var fx := FrostFloorFx.create(a.TIDE_PUDDLE_OFFSETS, a.TIDE_PUDDLE_DURATION,
				a.TIDE_PUDDLE_FADE, a.TIDE_PUDDLE_ALPHA, FrostFloorFx.STYLE_TIDE)
			fx.position = d[2]
			add_child(fx)
