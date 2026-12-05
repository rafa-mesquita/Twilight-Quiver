extends SceneTree

class Target extends StaticBody2D:
	var hits: Array[float] = []

	func take_damage(amount: float) -> void:
		hits.append(amount)


var world := Node2D.new()
var sounds: Array[AudioStream] = []
var failures := 0


func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1


func place(body: StaticBody2D, x: int) -> void:
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	var collider := CollisionShape2D.new()
	collider.shape = circle
	body.add_child(collider)
	body.collision_layer = 4
	body.position.x = x
	world.add_child(body)


func shoot(direction: Vector2, element: String = "") -> Node:
	sounds.clear()
	var arrow = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow.position.x = 210 if direction == Vector2.LEFT else 0
	arrow.direction = direction
	arrow.is_piercing = true
	arrow.damage = 10.0
	arrow.pierce_first_dmg_mult = 1.3
	arrow.is_stone = element == "Pedra"
	arrow.is_tide = element == "Maré"
	arrow.play_shoot_sound = false
	arrow.lifetime = 1.1
	world.add_child(arrow)
	return arrow


func _initialize() -> void:
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	world.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer2D or node is AudioStreamPlayer:
			sounds.append(node.stream))
	var ally := Target.new()
	ally.add_to_group("tank_ally")
	place(ally, 15)
	place(StaticBody2D.new(), 45)
	var enemy := Target.new()
	enemy.add_to_group("enemy")
	place(enemy, 85)
	var tower := Target.new()
	tower.add_to_group("structure")
	place(tower, 125)
	var last_enemy := Target.new()
	last_enemy.add_to_group("enemy")
	place(last_enemy, 165)

	var forward := shoot(Vector2.RIGHT)
	var object_sound: AudioStream = forward.object_impact_sound
	var enemy_sound: AudioStream = forward.impact_sound
	await create_timer(1.3).timeout
	check(sounds == [object_sound, enemy_sound, enemy_sound], "toca na parede e nos dois mobs, inclusive o mob depois da torre")
	check(enemy.hits == [10.0] and last_enemy.hits == [8.5] and tower.hits.is_empty(), "a flecha atravessa os objetos e aplica dano nos dois mobs")

	shoot(Vector2.LEFT)
	await create_timer(1.3).timeout
	check(sounds == [enemy_sound, object_sound, enemy_sound], "nova flecha: o primeiro mob não consome o som da torre e a parede seguinte fica silenciosa")
	check(last_enemy.hits == [8.5, 13.0], "primeiro inimigo recebe o bônus de perfuração da nova flecha")

	for element: String in ["Pedra", "Maré"]:
		var arrow := shoot(Vector2.RIGHT, element)
		var impact: AudioStream = arrow.STONE_IMPACT_SOUND if element == "Pedra" else arrow.TIDE_HIT_SOUND
		await create_timer(1.3).timeout
		check(sounds == [impact, impact, impact, impact], "%s: toca no primeiro objeto, nos dois mobs e ao terminar o alcance" % element)

	# Deixa terminar os sons de Maré iniciados perto do fim do último disparo.
	await create_timer(1.6).timeout
	quit(1 if failures else 0)
