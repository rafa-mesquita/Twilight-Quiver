extends SceneTree

class Enemy extends Node2D:
	var hp: float = 1.0

	func take_damage(amount: float) -> void:
		hp -= amount


var failures: int = 0
var world := Node2D.new()
var player: Node2D


func _check(condition: bool, message: String) -> void:
	print("PASS: " if condition else "FAIL: ", message)
	if not condition:
		failures += 1


func _enemy(hp: float = 1.0) -> Enemy:
	var enemy := Enemy.new()
	enemy.hp = hp
	enemy.position = Vector2(80, 0)
	enemy.add_to_group("enemy")
	world.add_child(enemy)
	return enemy


func _spectrals() -> Array[Node]:
	return world.get_children().filter(func(child: Node) -> bool:
		return "is_spectral" in child and child.is_spectral)


func _shoot(enemy: Enemy, roll_seed: int, source: Node, suppress_spectral: bool = false) -> void:
	var arrow: Node2D = player.arrow_scene.instantiate()
	arrow.damage = 20.0
	arrow.source = source
	arrow.play_shoot_sound = false
	arrow.suppress_spectral = suppress_spectral
	world.add_child(arrow)
	seed(roll_seed)
	arrow._on_hit(enemy)


func _initialize() -> void:
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	player = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(0, 400)
	world.add_child(player)
	await process_frame
	player._diamond_upgrade_id = ""

	# Find deterministic rolls on either side of the 30% threshold.
	var success_seed: int = -1
	var miss_seed: int = -1
	for candidate in 4096:
		seed(candidate)
		var roll := randf()
		if roll >= 0.29 and roll < 0.30:
			success_seed = candidate
		elif roll >= 0.30 and roll < 0.31:
			miss_seed = candidate
		if success_seed >= 0 and miss_seed >= 0:
			break
	_check(success_seed >= 0 and miss_seed >= 0, "rolls just below and above 30%")

	var first_spectral_target := _enemy()
	_shoot(_enemy(), success_seed, player)
	_check(_spectrals().is_empty() and player._spectral_kill_counter == 0, "no upgrade: kill does not count")

	player.apply_upgrade("spectral_arrow")
	_shoot(_enemy(), success_seed, player)
	var first_burst := _spectrals()
	_check(first_burst.size() == 1 and player._spectral_kill_counter == 0, "first kill: spawn and reset")

	var survivor := _enemy(100.0)
	if first_burst.size() == 1:
		var spectral = first_burst[0]
		_check(spectral.spectral_target == first_spectral_target and is_equal_approx(spectral.damage, 10.0),
			"L1 spectral homes in for 50% of the killing arrow's damage")
		spectral._spectral_strike()
		var chain := _spectrals()
		_check(chain.size() == 1 and chain[0].spectral_gen == 2
			and chain[0].spectral_target == survivor and is_equal_approx(chain[0].damage, 6.0)
			and player._spectral_kill_counter == 0, "spectral kill chains at 60% without counting")
	for spectral in _spectrals():
		spectral._die()

	_shoot(_enemy(), miss_seed, player)
	_check(_spectrals().is_empty() and player._spectral_kill_counter == 1, "new cycle: first kill misses")
	_shoot(_enemy(), success_seed, player, true)
	_shoot(_enemy(), success_seed, world)
	_shoot(survivor, success_seed, player)
	_check(_spectrals().is_empty() and player._spectral_kill_counter == 1,
		"suppressed kills, non-player kills and nonlethal hits do not count")
	_shoot(_enemy(), miss_seed, player)
	_check(_spectrals().size() == 1 and player._spectral_kill_counter == 0, "second valid kill: guaranteed spawn and reset")

	print("RESULT failures=", failures)
	quit(1 if failures > 0 else 0)
