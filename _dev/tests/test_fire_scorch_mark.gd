extends SceneTree

# Flecha de fogo cravada: brasa que esfria pintada no desenho do objeto, some
# com a flecha; cap de 4 marcas por objeto somando gelo e fogo.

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


func _shoot(prop: Node2D, fire: bool, ice: bool) -> Node2D:
	var a: Node2D = load(ARROW).instantiate()
	var cs: Node2D = prop.get_node((prop as BreakableProp).body_shape_path)
	var target: Vector2 = prop.position + cs.position * prop.scale.x
	var from: Vector2 = target + Vector2(0, 40)
	a.position = from
	a.direction = (target - from).normalized()
	a.rotation = a.direction.angle()
	a.is_fire = fire
	a.is_ice = ice
	world.add_child(a)
	return a


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _first_body(n: Node) -> Node:
	for c in n.get_children():
		if c is StaticBody2D:
			return c
	return null


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	world.y_sort_enabled = true
	root.add_child(world)
	current_scene = world
	var tree: Node2D = load("res://scenes/world/props/arvore.tscn").instantiate()
	world.add_child(tree)
	var tree2: Node2D = load("res://scenes/world/props/arvore.tscn").instantiate()
	tree2.position = Vector2(300, 0)
	world.add_child(tree2)
	await _frames(2)

	var a: Node2D = _shoot(tree, true, false)
	await _frames(40)
	var marks: Array = _marks(tree)
	check(marks.size() == 1, "flecha de fogo deixa 1 marca (%d)" % marks.size())
	if marks.size() == 1:
		var mk: Node = marks[0]
		check(mk is FireScorchMark, "marca é de fogo")
		check(mk.get("heat") != null and float(mk.get("heat")) > 0.4, "brasa quente logo após cravar (%s)" % str(mk.get("heat")))
		await create_timer(4.0).timeout
		check(is_instance_valid(mk) and float(mk.get("heat")) < 0.05, "brasa esfria em ~3s (%s)" % (str(mk.get("heat")) if is_instance_valid(mk) else "freed"))
		# A flecha apaga junto: chama some, glow apaga, sobra a flecha chamuscada.
		var fs := a.get_node_or_null("FireSprite") as CanvasItem
		var ns := a.get_node_or_null("Sprite2D") as CanvasItem
		var gl := a.get_node_or_null("ElementGlow") as PointLight2D
		check(fs != null and fs.modulate.a < 0.1, "chama da flecha apagou (%s)" % (str(fs.modulate.a) if fs != null else "null"))
		check(gl != null and gl.energy < 0.05, "brilho da flecha apagou (%s)" % (str(gl.energy) if gl != null else "null"))
		check(ns != null and ns.visible and ns.modulate.a > 0.9 and ns.modulate.r < 0.6, "sobra a flecha chamuscada")
		a.queue_free()
		await _frames(2)
		check(not is_instance_valid(mk) or mk.is_queued_for_deletion(), "marca some junto com a flecha")

	# Cap misto: 3 gelo + 2 fogo → 4.
	for i in 3:
		_shoot(tree2, false, true)
		await _frames(12)
	for i in 2:
		_shoot(tree2, true, false)
		await _frames(12)
	await _frames(30)
	check(_marks(tree2).size() == 4, "máx 4 marcas somando gelo e fogo (%d)" % _marks(tree2).size())

	# Cobertura: casa, poço, cerca.
	var dummy := Node2D.new()
	world.add_child(dummy)
	var x := 600.0
	for path in ["casa", "poco", "cerca"]:
		var p: Node2D = load("res://scenes/world/props/%s.tscn" % path).instantiate()
		p.position = Vector2(x, 0)
		x += 300.0
		world.add_child(p)
		await process_frame
		check(FireScorchMark.attach(_first_body(p), p.global_position, dummy) != null, "%s ganha fogo" % path)
	# Cravada em inimigo (_begin_stick sem _stick_in_place): flecha NÃO apaga.
	var ea: Node2D = load(ARROW).instantiate()
	ea.is_fire = true
	ea.position = Vector2(-500, -500)
	world.add_child(ea)
	await process_frame
	ea._begin_stick()
	await create_timer(1.0).timeout
	var efs := ea.get_node_or_null("FireSprite") as CanvasItem
	check(efs != null and efs.modulate.a > 0.95, "flecha de fogo em inimigo continua acesa (%s)" % (str(efs.modulate.a) if efs != null else "null"))
	ea.queue_free()

	var body := StaticBody2D.new()
	world.add_child(body)
	check(FireScorchMark.attach(body, Vector2.ZERO, dummy) == null, "objeto sem desenho não ganha fogo")
	quit(1 if failures > 0 else 0)
