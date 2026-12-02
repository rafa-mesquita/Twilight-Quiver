extends SceneTree

# Flecha de gelo cravada em objeto: mancha de gelo pintada só no desenho do
# objeto (cópias dos sprites com shader), some com a flecha, máx 4 por objeto.

const ARROW := "res://scenes/skills/arrow.tscn"

var failures: int = 0
var world: Node2D

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _marks(prop: Node) -> Array:
	var out: Array = []
	for c in prop.get_children():
		if c.is_in_group(&"ice_frost_mark") and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _shoot(prop: Node2D, ice: bool) -> Node2D:
	var a: Node2D = load(ARROW).instantiate()
	var cs: Node2D = prop.get_node((prop as BreakableProp).body_shape_path)
	var target: Vector2 = prop.position + cs.position * prop.scale.x
	var from: Vector2 = target + Vector2(0, 40)
	a.position = from
	a.direction = (target - from).normalized()
	a.rotation = a.direction.angle()
	a.is_ice = ice
	world.add_child(a)
	return a


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	world.y_sort_enabled = true
	root.add_child(world)
	current_scene = world
	var tree: Node2D = load("res://scenes/world/props/arvore.tscn").instantiate()
	tree.scale = Vector2(1.3, 1.3)
	tree.position = Vector2(0, 0)
	world.add_child(tree)
	var post: Node2D = load("res://scenes/world/props/poste.tscn").instantiate()
	post.position = Vector2(200, 0)
	world.add_child(post)
	await _frames(2)

	# Flecha normal não marca.
	_shoot(post, false)
	await _frames(40)
	check(_marks(post).is_empty(), "flecha normal não deixa gelo")

	# Flecha de gelo marca, com 1 cópia por sprite direto.
	var a: Node2D = _shoot(tree, true)
	await _frames(40)
	var marks: Array = _marks(tree)
	check(marks.size() == 1, "flecha de gelo deixa 1 mancha (%d)" % marks.size())
	var n_sprites: int = 0
	for c in tree.get_children():
		if c is Sprite2D or c is AnimatedSprite2D:
			n_sprites += 1
	if marks.size() == 1:
		var mk: Node = marks[0]
		check(mk.get_child_count() >= n_sprites, "1 cópia por sprite do objeto (%d/%d)" % [mk.get_child_count(), n_sprites])
		var impact: Vector2 = mk.impact
		check(impact.distance_to(a.global_position) < 8.0, "impacto no ponto da flecha (%.1f px)" % impact.distance_to(a.global_position))
		# Flecha some → mancha some.
		a.queue_free()
		await _frames(2)
		check(not is_instance_valid(mk) or mk.is_queued_for_deletion(), "mancha some junto com a flecha")

	# 5 flechas → no máximo 4 manchas.
	for i in 5:
		_shoot(tree, true)
		await _frames(12)
	await _frames(30)
	check(_marks(tree).size() == 4, "máximo de 4 manchas por objeto (%d)" % _marks(tree).size())

	# Corpo sem sprites: nada.
	var body := StaticBody2D.new()
	world.add_child(body)
	check(IceFrostMark.attach(body, Vector2.ZERO, tree) == null, "objeto sem desenho não ganha mancha")
	quit(1 if failures > 0 else 0)
