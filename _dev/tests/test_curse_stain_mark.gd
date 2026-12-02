extends SceneTree

# Disparo Profano cravado em objeto: mancha roxa no desenho do objeto + fumaça
# roxa contínua; some com a flecha; não vale pra flecha cravada em inimigo.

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


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _smoke_emitting(mark: Node) -> bool:
	for c in mark.get_children():
		if c is CPUParticles2D and not (c as CPUParticles2D).one_shot and (c as CPUParticles2D).emitting:
			return true
	return false


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	world.y_sort_enabled = true
	root.add_child(world)
	current_scene = world
	var tree: Node2D = load("res://scenes/world/props/arvore.tscn").instantiate()
	world.add_child(tree)
	await _frames(2)

	var a: Node2D = load(ARROW).instantiate()
	var cs: Node2D = tree.get_node((tree as BreakableProp).body_shape_path)
	var target: Vector2 = tree.position + cs.position
	a.position = target + Vector2(0, 40)
	a.direction = Vector2.UP
	a.rotation = a.direction.angle()
	a.is_curse = true
	world.add_child(a)
	await _frames(40)
	var marks: Array = _marks(tree)
	check(marks.size() == 1, "Profano deixa 1 marca (%d)" % marks.size())
	if marks.size() == 1:
		var mk: Node = marks[0]
		check(mk is CurseStainMark, "marca é do Profano")
		await create_timer(4.0).timeout
		check(is_instance_valid(mk) and _smoke_emitting(mk), "fumaça roxa continua saindo enquanto a flecha está cravada")
		a.queue_free()
		await _frames(2)
		check(not is_instance_valid(mk) or mk.is_queued_for_deletion(), "marca some junto com a flecha")

	var dummy := Node2D.new()
	world.add_child(dummy)
	var x := 400.0
	for path in ["casa", "poco", "cerca"]:
		var p: Node2D = load("res://scenes/world/props/%s.tscn" % path).instantiate()
		p.position = Vector2(x, 0)
		x += 300.0
		world.add_child(p)
		await process_frame
		var body: Node = null
		for c in p.get_children():
			if c is StaticBody2D:
				body = c
		check(CurseStainMark.attach(body, p.global_position, dummy) != null, "%s ganha mancha roxa" % path)
	var bare := StaticBody2D.new()
	world.add_child(bare)
	check(CurseStainMark.attach(bare, Vector2.ZERO, dummy) == null, "objeto sem desenho não ganha mancha")
	quit(1 if failures > 0 else 0)
