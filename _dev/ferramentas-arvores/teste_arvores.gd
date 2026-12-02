extends Node2D

# Cena de prévia: 4 árvores (2 tipos, escalas diferentes) e 2 postes levando flechas de
# verdade até quebrar. Rodar com --write-movie pra gravar.

const TREES := [
	["res://scenes/world/props/arvore.tscn", 1.0, Vector2(-90, 20)],
	["res://scenes/world/props/arvore_2.tscn", 1.3, Vector2(-25, 20)],
	["res://scenes/world/props/arvore.tscn", 1.69, Vector2(50, 20)],
	["res://scenes/world/props/arvore_2.tscn", 1.1, Vector2(115, 20)],
	["res://scenes/world/props/poste.tscn", 1.0, Vector2(-140, 20)],
	["res://scenes/world/props/poste.tscn", 1.0, Vector2(175, 20)],
]

var _trees: Array = []
var _t := 0.0
var _shot := 0
var _regrown := false
var _ents: Node2D


func _ready() -> void:
	add_to_group("world")
	# Escurece um pouco pra luz dos postes aparecer.
	var cm := CanvasModulate.new()
	cm.color = Color(0.55, 0.55, 0.68)
	add_child(cm)
	var bg := ColorRect.new()
	bg.color = Color("3b4a3a")
	bg.position = Vector2(-400, -300)
	bg.size = Vector2(800, 600)
	bg.z_index = -10
	add_child(bg)
	var ents := Node2D.new()
	_ents = ents
	ents.y_sort_enabled = true
	add_child(ents)
	for d in TREES:
		var t: Node2D = load(d[0]).instantiate()
		t.scale = Vector2.ONE * float(d[1])
		t.position = d[2]
		ents.add_child(t)
		_trees.append(t)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4.4, 4.4)
	cam.position = Vector2(18, -8)
	add_child(cam)


func _process(delta: float) -> void:
	_t += delta
	# Uma flecha a cada 0.22s, alternando as árvores; começa em 0.5s.
	if _t > 0.5 + _shot * 0.22 and _shot < BreakableProp.HITS_TO_BREAK * _trees.size():
		var tree: Node2D = _trees[_shot % _trees.size()]
		_shot += 1
		var arrow: Node2D = load("res://scenes/skills/arrow.tscn").instantiate()
		var cs: Node2D = tree.get_node((tree as BreakableProp).body_shape_path)
		var target: Vector2 = tree.position + cs.position * tree.scale.x
		var from: Vector2 = target + Vector2(randf_range(-25, 25), 60)
		arrow.position = from
		arrow.direction = (target - from).normalized()
		arrow.rotation = arrow.direction.angle()
		_ents.add_child(arrow)
	# Depois de todas quebrarem: "próximo round" → renascem.
	if _t > 8.0 and not _regrown:
		_regrown = true
		BreakableProp.regrow_all(get_tree())
