extends SceneTree

const CASES := [
	["props/casa", "StaticBody2D", true],
	["props/arvore", "TrunkBody", true],
	["props/arvore_2", "TrunkBody", true],
	["props/poste", "StaticBody2D", true],
	["props/poco", "StaticBody2D", true],
	["structures/arrow_tower", "Body", true],
	["structures/frost_tower", "Body", true],
	["structures/healing_fountain", "Body", true],
	["structures/lightning_obelisk", "Body", true],
	["structures/swamp_totem", "Body", true],
	["structures/thorn_barricade", "Body", true],
	["structures/war_banner", "Body", true],
	["props/cerca", "StaticBody2D", false],
	["props/cerca_cima", "StaticBody2D", false],
	["props/cerca_cima_end", "StaticBody2D", false],
	["props/portao_fechado", "StaticBody2D", false],
]

var _failures: int = 0
var _bat_scene: PackedScene
var _world: Node2D


func _initialize() -> void:
	await process_frame
	_bat_scene = load("res://scenes/enemies/bat_enemy.tscn")
	_world = Node2D.new()
	_world.add_to_group("world")
	root.add_child(_world)
	current_scene = _world
	for entry in CASES:
		await _check_obstacle(entry[0], entry[1], entry[2])
	await _check_emergence()
	_world.queue_free()
	await process_frame
	await process_frame
	print("RESULT failures=%d" % _failures)
	quit(1 if _failures else 0)


func _check_obstacle(scene: String, body_path: String, blocks_intact: bool) -> void:
	var obstacle: Node2D = load("res://scenes/world/%s.tscn" % scene).instantiate()
	_world.add_child(obstacle)
	obstacle.set_physics_process(false)
	if scene == "props/poco":
		# Testa a colisão do poço sem disparar uma revoada no cenário de teste.
		obstacle.hide()
	var body: StaticBody2D = obstacle.get_node(body_path)
	var shape: CollisionShape2D = body.get_node("CollisionShape2D")
	var bat: CharacterBody2D = _bat_scene.instantiate()
	_world.add_child(bat)
	bat.set_physics_process(false)
	await _sync_physics()
	_check(_crosses(bat, shape) != blocks_intact, "%s intacto" % scene)

	if obstacle.has_method("break_prop"):
		obstacle.break_sound = null
		obstacle.break_prop()
		await _check_destroyed(bat, shape, scene)
		obstacle.regrow()
		await _check_restored(bat, shape, scene)
	elif obstacle.has_method("take_damage"):
		obstacle.hit_sound = null
		obstacle.destroy_sound = null
		obstacle.take_damage(obstacle.hp)
		await _check_destroyed(bat, shape, scene)
		obstacle.revive()
		await _check_restored(bat, shape, scene)

	bat.free()
	obstacle.free()


func _check_destroyed(bat: CharacterBody2D, shape: CollisionShape2D, scene: String) -> void:
	await _sync_physics()
	_check(_crosses(bat, shape), "%s destruído" % scene)


func _check_restored(bat: CharacterBody2D, shape: CollisionShape2D, scene: String) -> void:
	await _sync_physics()
	_check(not _crosses(bat, shape), "%s restaurado" % scene)


func _check_emergence() -> void:
	var house: Node2D = load("res://scenes/world/props/casa.tscn").instantiate()
	_world.add_child(house)
	var shape: CollisionShape2D = house.get_node("StaticBody2D/CollisionShape2D")
	var bat: CharacterBody2D = _bat_scene.instantiate()
	_world.add_child(bat)
	var shape_left := shape.global_position.x - shape.shape.get_rect().size.x * 0.5
	bat.global_position = Vector2(shape_left - 10.0, shape.global_position.y + 6.0)
	bat.configure_well_flight(0, Vector2.RIGHT)
	await _sync_physics()
	bat.emerge_from_well()
	await bat.emergence_finished
	_check(bat.global_position.x <= shape_left - 6.9, "sair do poço respeita a casa")
	bat.queue_free()
	house.free()


func _crosses(bat: CharacterBody2D, shape: CollisionShape2D) -> bool:
	var center := shape.global_position + Vector2(0.0, 6.0)
	var distance := shape.shape.get_rect().size.x * 0.5 + 24.0
	bat.global_position = center - Vector2(distance, 0.0)
	return not bat.move_and_collide(Vector2(distance * 2.0, 0.0))


func _sync_physics() -> void:
	await physics_frame
	await physics_frame


func _check(condition: bool, message: String) -> void:
	print("%s %s" % ["PASS" if condition else "FAIL", message])
	if not condition:
		_failures += 1
