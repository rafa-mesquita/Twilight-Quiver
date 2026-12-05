extends SceneTree

const DAMAGE_AREA := "res://scenes/player/player_fire_trail.tscn"

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as CharacterBody2D
	world.add_child(player)
	player.fire_arrow_level = 2
	player.fire_trail_variant = "arrow_first"
	await _walk(&"move_right", 24)
	_check(world.get_node_or_null("PlayerFireTrailVisual") == null, "Fogo L2 na flecha não deixa trilha no chão atrás do player")

	player.fire_trail_variant = "player_first"
	await _walk(&"move_right", 1)
	await physics_frame
	await physics_frame
	var trail := world.get_node_or_null("PlayerFireTrailVisual/ScorchedGround") as MeshInstance2D
	_check(trail != null and trail.mesh != null, "um passo curto deixa uma brasa visível junto à área de dano")

	await _walk(&"move_right", 28)
	await _walk(&"move_down", 20)
	var visual := world.get_node_or_null("PlayerFireTrailVisual")
	var ground := visual.get_node_or_null("ScorchedGround") as MeshInstance2D if visual else null
	var haze := visual.get_node_or_null("HeatHaze") as MeshInstance2D if visual else null
	_check(ground != null and ground.mesh != null, "Fogo L2 no player desenha a faixa no caminho")
	_check(haze != null and haze.mesh != null, "o caminho desenha também a distorção do calor")
	if ground != null and ground.mesh != null:
		var bounds := ground.mesh.get_aabb()
		_check(bounds.size.x > 23.0 and bounds.size.y > 18.0, "a faixa acompanha a curva do jogador")
	var areas := world.get_children().filter(func(node: Node) -> bool: return node.scene_file_path == DAMAGE_AREA)
	_check(areas.size() >= 2 and is_equal_approx(areas[0].damage_per_second, 3.0), "as áreas de dano continuam ativas a 3 de dano/s no L2")

	player.global_position += Vector2(150, 0)
	await _walk(&"move_right", 12)
	if ground != null and ground.mesh != null:
		var arrays := ground.mesh.surface_get_arrays(0)
		var vertices: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var largest_edge := 0.0
		for index in range(0, indices.size(), 3):
			for edge in range(3):
				var a := vertices[indices[index + edge]]
				var b := vertices[indices[index + (edge + 1) % 3]]
				largest_edge = maxf(largest_edge, a.distance_to(b))
		_check(largest_edge < 35.0, "um teleporte não desenha uma ponte entre os dois trechos")

	# Usa o movimento de dash que também desloca o player na Fenda Crepuscular.
	player._is_dashing = true
	player._dash_time_left = 0.10
	player._dash_velocity = Vector2(2200.0, 0.0)
	for frame in 4:
		await physics_frame
	_check(ground != null and ground.mesh != null and ground.mesh.get_aabb().end.x > player.global_position.x - 6.0, "um dash rápido deixa a faixa até o fim do movimento")

	for frame in 130:
		await physics_frame
	_check(ground != null and ground.mesh == null, "parado, a faixa esfria e desaparece")
	_check(not world.get_children().any(func(node: Node) -> bool: return node.scene_file_path == DAMAGE_AREA), "parado, as áreas de dano também expiram")
	print("RESULT failures=%d" % failures)
	quit(1 if failures else 0)


func _walk(action: StringName, frames: int) -> void:
	Input.action_press(action)
	for frame in frames:
		await physics_frame
	Input.action_release(action)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
	print("PASS " if condition else "FAIL ", label)
