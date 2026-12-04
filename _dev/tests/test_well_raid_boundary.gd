extends SceneTree

class RaidState extends Node:
	var wave_number := 1
	var wave_active := false
	var well_is_fragile_this_wave := true

class Target extends Node2D:
	var is_dead := false
	var hits := 0

	func take_damage(_amount: float, source: String = "") -> void:
		if source == "bat":
			hits += 1

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, detail: String) -> void:
	print("PASS " if condition else "FAIL ", detail)
	failures += int(not condition)

func _run() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var raid := RaidState.new()
	raid.add_to_group("wave_manager")
	world.add_child(raid)
	var target := Target.new()
	target.position = Vector2(12, 0)
	target.add_to_group("player")
	world.add_child(target)
	var well := load("res://scenes/world/props/poco.tscn").instantiate() as BreakableProp
	world.add_child(well)
	var body := well.get_node("StaticBody2D")
	BreakableProp.notify_hit(body, well.global_position)
	_check(well.hits_left == 1 and not well.is_broken and int(well.get("_bats_pending")) == 0,
		"a late projectile during victory does not damage the well or queue bats")
	well._reset_for_round()
	raid.wave_active = true
	BreakableProp.notify_hit(body, well.global_position)
	_check(well.is_broken and int(well.get("_bats_pending")) == 2,
		"a fragile well still breaks in one shot and queues two bats during raid one")
	var observed_emergence := false
	var started_attack_during_emergence := false
	for i in 24:
		await physics_frame
		for bat in get_nodes_in_group("bat"):
			observed_emergence = observed_emergence or bat._emerging
			started_attack_during_emergence = started_attack_during_emergence or (bat._emerging and bat.is_attacking)
	_check(observed_emergence and not started_attack_during_emergence and target.hits == 0,
		"bats cannot wind up or land a bite before finishing their exit")
	target.is_dead = true
	await create_timer(0.8).timeout
	world.queue_free()
	await create_timer(0.6).timeout
	call_deferred("quit", int(failures > 0))
