extends SceneTree

var failures: int = 0


class Mob extends Node2D:
	var hp: float = 100.0

	func take_damage(amount: float) -> void:
		hp -= amount
		if hp <= 0.0:
			queue_free()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("PASS " if condition else "FAIL ", message)


func make_mob(world: Node, pos: Vector2) -> Mob:
	var mob := Mob.new()
	mob.position = pos
	mob.add_to_group("enemy")
	world.add_child(mob)
	return mob


func players(parent: Node, stream: AudioStream) -> Array[AudioStreamPlayer2D]:
	var found: Array[AudioStreamPlayer2D] = []
	for child in parent.get_children():
		if child is AudioStreamPlayer2D and child.stream == stream:
			found.append(child)
	return found


func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var barricade: Node2D = load("res://scenes/world/structures/thorn_barricade.tscn").instantiate()
	world.add_child(barricade)
	barricade.set_physics_process(false)
	var left := make_mob(world, Vector2(-35, -6))
	var right := make_mob(world, Vector2(35, -6))
	right.process_mode = Node.PROCESS_MODE_DISABLED
	var outside := make_mob(world, Vector2(80, 0))
	var lethal := make_mob(world, Vector2(0, -20))
	lethal.hp = 1.0
	barricade._structure_process(0.5)
	var left_sounds := players(left, barricade.thorn_sound)
	var right_sounds := players(right, barricade.thorn_sound)
	check(left_sounds.size() == 1 and right_sounds.size() == 1, "cada mob ferido recebe um som proprio")
	check(right_sounds.size() == 1 and right_sounds[0].can_process(), "o som toca mesmo com o mob imobilizado")
	check(outside.hp == 100.0 and players(outside, barricade.thorn_sound).is_empty(), "mob fora do contato fica sem som")
	check(lethal.is_queued_for_deletion() and players(lethal, barricade.thorn_sound).is_empty(), "contato letal nao inicia som de espinhos")
	check(players(world, barricade.thorn_sound).is_empty(), "espinhos nao deixam sons soltos no mundo")
	var previous_sound: AudioStreamPlayer2D = left_sounds.front() if not left_sounds.is_empty() else null
	var had_sound := previous_sound != null
	left.take_damage(1000.0)
	await process_frame
	check(had_sound and not is_instance_valid(previous_sound), "som de espinhos e liberado com o mob morto")
	barricade.take_damage(5.0)
	barricade.take_damage(5.0)
	var impacts := players(world, barricade.hit_sound)
	check(impacts.size() == 2, "dois golpes seguidos na madeira geram dois sons")
	var limited := impacts.all(func(sound: AudioStreamPlayer2D) -> bool:
		return sound.bus == &"BarricadeHits" and sound.playback_type == AudioServer.PLAYBACK_TYPE_STREAM
	)
	check(impacts.size() == 2 and limited, "impactos usam o canal com limite de volume")
	var hit_bus := AudioServer.get_bus_index(&"BarricadeHits")
	check(hit_bus >= 0 and AudioServer.get_bus_send(hit_bus) == &"SFX"
		and AudioServer.get_bus_effect_count(hit_bus) == 1
		and AudioServer.get_bus_effect(hit_bus, 0) is AudioEffectHardLimiter, "limite compartilhado preserva o controle de efeitos")
	check(barricade.hit_sound.get_length() < 0.25 and barricade.thorn_sound.get_length() < 0.15, "madeira e espinhos usam impactos curtos")
	barricade.take_damage(barricade.hp)
	check(players(world, barricade.hit_sound).size() == 3 and players(world, barricade.destroy_sound).size() == 1,
		"golpe final toca a batida e o som de quebra")
	current_scene = null
	world.queue_free()
	await process_frame
	print("RESULT failures=%d" % failures)
	quit(1 if failures else 0)
