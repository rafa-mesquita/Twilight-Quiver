extends SceneTree

# Marca de gelo em TODOS os objetos do mapa e estruturas: o corpo atingido de
# cada um precisa achar o desenho. Paredes invisíveis do mapa não ganham marca.

const PROPS := [
	"res://scenes/world/props/arvore.tscn",
	"res://scenes/world/props/arvore_2.tscn",
	"res://scenes/world/props/casa.tscn",
	"res://scenes/world/props/cerca.tscn",
	"res://scenes/world/props/cerca_cima.tscn",
	"res://scenes/world/props/cerca_cima_end.tscn",
	"res://scenes/world/props/poco.tscn",
	"res://scenes/world/props/poste.tscn",
	"res://scenes/world/structures/arrow_tower.tscn",
	"res://scenes/world/structures/frost_tower.tscn",
	"res://scenes/world/structures/healing_fountain.tscn",
	"res://scenes/world/structures/lightning_obelisk.tscn",
	"res://scenes/world/structures/swamp_totem.tscn",
	"res://scenes/world/structures/thorn_barricade.tscn",
	"res://scenes/world/structures/war_banner.tscn",
]

var failures: int = 0
var world: Node2D


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _bodies(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is StaticBody2D:
			out.append(c)
		_bodies(c, out)


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	world.y_sort_enabled = true
	root.add_child(world)
	current_scene = world
	var dummy_arrow := Node2D.new()
	world.add_child(dummy_arrow)

	var x: float = 0.0
	for path in PROPS:
		var p: Node2D = load(path).instantiate()
		p.position = Vector2(x, 0)
		x += 300.0
		world.add_child(p)
		await process_frame
		var bodies: Array = []
		_bodies(p, bodies)
		var pname: String = (path as String).get_file().get_basename()
		check(not bodies.is_empty(), "%s tem corpo" % pname)
		for b in bodies:
			var mk: IceFrostMark = IceFrostMark.attach(b, (b as Node2D).global_position, dummy_arrow)
			check(mk != null and mk.get_child_count() > 0, "%s (%s) ganha gelo" % [pname, b.name])

	# Mapa: paredes/bordas invisíveis não ganham gelo.
	var map: Node2D = load("res://scenes/world/wave14_map.tscn").instantiate()
	world.add_child(map)
	await process_frame
	for wall_name in ["Wall", "Wall2", "Boundaries/WallTop", "Boundaries/WallLeft"]:
		var w: Node = map.get_node_or_null(wall_name)
		check(w != null, "mapa tem %s" % wall_name)
		if w != null:
			check(IceFrostMark.attach(w, Vector2.ZERO, dummy_arrow) == null, "%s (invisível) sem gelo" % wall_name)
	# Objetos dentro do mapa real também ganham.
	for prop_name in ["CercaSul3", "Poste"]:
		var pr: Node = map.get_node_or_null(prop_name)
		var bodies: Array = []
		if pr != null:
			_bodies(pr, bodies)
		check(not bodies.is_empty() and IceFrostMark.attach(bodies[0], Vector2.ZERO, dummy_arrow) != null, "mapa: %s ganha gelo" % prop_name)
	quit(1 if failures > 0 else 0)
