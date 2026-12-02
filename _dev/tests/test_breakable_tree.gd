extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	for path in ["res://scenes/world/props/arvore.tscn", "res://scenes/world/props/arvore_2.tscn"]:
		var tree: Node2D = load(path).instantiate()
		tree.scale = Vector2(1.3, 1.3)
		world.add_child(tree)
		await process_frame
		check(tree is BreakableTree, "%s é BreakableTree" % path)
		check(tree.is_in_group("breakable_tree"), "entra no grupo breakable_tree")
		check(tree.hits_left == BreakableTree.HITS_TO_BREAK and BreakableTree.HITS_TO_BREAK == 5, "aguenta 5 tiros")
		var trunk_body: Node = tree.get_node("TrunkBody")
		for i in BreakableTree.HITS_TO_BREAK - 1:
			BreakableTree.notify_hit(trunk_body, tree.global_position)
		check(not tree.is_broken and tree.get_node("Canopy").visible, "4 tiros: ainda de pé")
		BreakableTree.notify_hit(trunk_body, tree.global_position)
		check(tree.is_broken, "5º tiro quebra")
		check(tree.get_node("Trunk").animation == &"broken", "tronco vira toco")
		check(is_equal_approx(tree.modulate.a, 1.0), "toco sem transparência")
		var trunk: AnimatedSprite2D = tree.get_node("Trunk")
		check(trunk.scale.y < 1.0, "desabar: toco achatado no impacto")
		await create_timer(BreakableTree.BREAK_ANIM_TIME + 0.1).timeout
		check(not tree.get_node("Canopy").visible, "copa tomba e some")
		check(trunk.scale.is_equal_approx(Vector2.ONE) and is_zero_approx(trunk.position.x), "desabar: assenta")
		var shape := (tree.get_node("TrunkBody/CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
		check(shape.size.x < 8.0 and shape.size.y < 5.0, "colisão do toco menor que a do tronco")
		BreakableTree.notify_hit(trunk_body, tree.global_position)
		check(tree.hits_left == 0 and tree.is_broken, "tiro no toco é ignorado")
		# Próximo round: renasce.
		BreakableTree.regrow_all(self)
		await create_timer(BreakableTree.REGROW_STAGGER + BreakableTree.REGROW_TIME + 0.15).timeout
		check(not tree.is_broken and tree.hits_left == BreakableTree.HITS_TO_BREAK, "próximo round: renasce com 5 tiros")
		var canopy: AnimatedSprite2D = tree.get_node("Canopy")
		check(canopy.visible and canopy.scale.is_equal_approx(Vector2.ONE) and is_zero_approx(canopy.rotation) \
			and canopy.modulate.is_equal_approx(Color.WHITE), "renasce: copa de volta inteira")
		check(trunk.animation == &"idle" and trunk.scale.is_equal_approx(Vector2.ONE), "renasce: tronco de volta")
		var shape2 := (tree.get_node("TrunkBody/CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
		check(is_equal_approx(shape2.size.x, 8.0), "renasce: colisão original")
		check((tree.get_node("FadeArea") as Area2D).monitoring, "renasce: fade volta")
		for i in BreakableTree.HITS_TO_BREAK:
			BreakableTree.notify_hit(trunk_body, tree.global_position)
		check(tree.is_broken, "renascida quebra de novo com 5 tiros")

	# Colisão compartilhada: quebrar uma árvore não encolhe as outras.
	var a: Node2D = load("res://scenes/world/props/arvore.tscn").instantiate()
	var b: Node2D = load("res://scenes/world/props/arvore.tscn").instantiate()
	world.add_child(a)
	world.add_child(b)
	await process_frame
	a.break_tree()
	var sb := (b.get_node("TrunkBody/CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
	check(is_equal_approx(sb.size.x, 8.0), "quebrar uma não altera a colisão das outras")

	# Flecha de verdade batendo no tronco conta 1 tiro.
	var t: Node2D = load("res://scenes/world/props/arvore_2.tscn").instantiate()
	t.position = Vector2(400, 300)
	world.add_child(t)
	await process_frame
	var arrow: Node2D = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow.direction = Vector2.RIGHT
	arrow.position = Vector2(370, 296)
	arrow.rotation = 0.0
	world.add_child(arrow)
	for i in 30:
		await physics_frame
	check(t.hits_left == BreakableTree.HITS_TO_BREAK - 1, "flecha no tronco desconta 1 (restam %d)" % t.hits_left)

	quit(1 if failures > 0 else 0)
