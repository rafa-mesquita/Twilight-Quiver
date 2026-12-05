extends SceneTree

const WELL_SCENE := "res://scenes/world/props/poco.tscn"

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
	var raid := Node2D.new()
	raid.process_mode = Node.PROCESS_MODE_DISABLED
	raid.add_to_group("wave_manager")
	world.add_child(raid)
	# O sorteio real da wave sem iniciar HUD, música e spawns no teste.
	raid.set_script(load("res://scripts/systems/wave_manager.gd"))
	var well := load(WELL_SCENE).instantiate() as BreakableProp
	well.break_sound = null
	world.add_child(well)
	_check_round_hp(raid, well, world)
	await _check_reward_rolls(raid, well, world)
	await create_timer(0.8).timeout
	world.queue_free()
	await process_frame
	quit(int(failures > 0))


func _check_round_hp(raid: Node, well: BreakableProp, world: Node2D) -> void:
	raid._well_durability_rng.seed = 42
	var saw_fragile := false
	var fragile_hp_ok := true
	var normal_hp_values := {}
	for wave_number in range(1, 257):
		raid.wave_number = wave_number
		raid._roll_well_durability()
		BreakableProp.regrow_all(self)
		if raid.well_is_fragile_this_wave:
			saw_fragile = true
			fragile_hp_ok = fragile_hp_ok and well.hits_left == 1
		else:
			normal_hp_values[well.hits_left] = true
	_check(saw_fragile and fragile_hp_ok, "fragile rounds keep 1 HP")
	var rolled_hp := normal_hp_values.keys()
	rolled_hp.sort()
	_check(rolled_hp == range(5, 16), "normal rounds roll all integer HP from 5 to 15: %s" % [rolled_hp])
	while raid.well_is_fragile_this_wave:
		raid.wave_number += 1
		raid._roll_well_durability()
	BreakableProp.regrow_all(self)
	var starting_hp := well.hits_left
	var respawned := load(WELL_SCENE).instantiate() as BreakableProp
	world.add_child(respawned)
	_check(respawned.hits_left == starting_hp, "a new well in the same round uses the existing HP roll")
	respawned.free()
	raid.wave_active = true
	var body := well.get_node("StaticBody2D")
	for hit in starting_hp - 1:
		BreakableProp.notify_hit(body, well.global_position)
	_check(well.hits_left == 1 and not well.is_broken, "a normal well lasts until its rolled hit count")
	well._reward_rng.seed = _seed_for_roll(0.08, 1.0)
	BreakableProp.notify_hit(body, well.global_position)
	_check(well.is_broken, "the final hit breaks a normal well")
	BreakableProp.regrow_all(self)
	_check(not well.is_broken and well.hits_left == starting_hp, "regrowing uses the same round's HP roll")


func _check_reward_rolls(raid: Node, well: BreakableProp, world: Node2D) -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	var enemies: Array[Node2D] = []
	for distance in [79, 80, 81]:
		var enemy := load("res://scenes/enemies/monkey_enemy.tscn").instantiate() as Node2D
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.position = Vector2(distance, 0)
		world.add_child(enemy)
		enemies.append(enemy)
	raid.well_is_fragile_this_wave = true
	var body := well.get_node("StaticBody2D")
	var reward_rng := well.get("_reward_rng") as RandomNumberGenerator
	var reference_rng := RandomNumberGenerator.new()
	var reward_names := ["gold", "full heal with Sanguinário", "petals", "area damage", "no reward"]
	# Round, resultado, quantidade e intervalo do primeiro roll.
	var cases := [
		[1, 4, 0, 0.0, 0.00375],
		[5, 4, 0, 0.0, 0.00375],
		[6, 0, 2, 0.0, 0.00375],
		[6, 0, 3, 0.00375, 0.0075],
		[6, 0, 4, 0.0075, 0.01125],
		[6, 0, 5, 0.0149, 0.015],
		[6, 4, 0, 0.015, 0.0151],
		[8, 0, 2, 0.0, 0.00375],
		[5, 1, 0, 0.02, 0.04],
		[6, 1, 0, 0.02, 0.04],
		[5, 2, 1, 0.04, 0.04 + 0.02 / 3.0],
		[5, 2, 2, 0.04 + 0.02 / 3.0, 0.04 + 0.04 / 3.0],
		[6, 2, 3, 0.04 + 0.04 / 3.0, 0.06],
		[5, 3, 0, 0.06, 0.08],
		[6, 3, 0, 0.06, 0.08],
		[6, 4, 0, 0.08, 1.0],
	]
	for reward_case: Array in cases:
		raid.wave_number = reward_case[0]
		var outcome: int = reward_case[1]
		var amount: int = reward_case[2]
		var reward_name: String = reward_names[outcome] if amount == 0 else "%d %s" % [amount, reward_names[outcome]]
		reward_name += " in round %d (roll in [%s, %s))" % [raid.wave_number, reward_case[3], reward_case[4]]
		var chosen_seed := _seed_for_roll(reward_case[3], reward_case[4])
		if chosen_seed < 0:
			_check(false, "could not find a seed for %s" % reward_name)
			continue
		BreakableProp.regrow_all(self)
		reference_rng.seed = chosen_seed
		if reward_rng != null:
			reward_rng.seed = chosen_seed
		var gold_before: int = player.gold
		var petals_before: int = player.petals
		player.position = Vector2(-100, -100)
		player._sanguinario_bonus = 0.3
		player.hp = player.max_hp - 20.0
		var hp_before: float = player.hp
		for enemy in enemies:
			enemy.hp = 30.0
		raid.wave_active = false
		BreakableProp.notify_hit(body, well.global_position)
		_check(reward_rng == null or reward_rng.state == reference_rng.state,
			"inactive round does not roll a reward (%s)" % reward_name)
		raid.wave_active = true
		BreakableProp.notify_hit(body, well.global_position)
		reference_rng.randf()
		var one_roll := reward_rng != null and reward_rng.state == reference_rng.state
		for duplicate_hit in 5:
			BreakableProp.notify_hit(body, well.global_position)
		well.break_prop()
		# Evita drops de abate de morcegos ao testar a recompensa direta.
		well._cancel_bat_release()
		await process_frame
		_check(one_roll and reward_rng.state == reference_rng.state,
			"exactly one roll per break despite repeat hits (%s)" % reward_name)
		var expected_hp: float = player.max_hp if outcome == 1 else hp_before
		var expected_near_hp := 5.0 if outcome == 3 else 30.0
		_check(player.gold == gold_before and player.hp == expected_hp and player.petals == petals_before
			and enemies[0].hp == expected_near_hp and enemies[1].hp == expected_near_hp and enemies[2].hp == 30.0,
			"wallet stays unchanged and only the selected immediate effect applies (%s)" % reward_name)
		var burst := world.get_node_or_null("WellBurst") as Node2D
		_check((burst != null) == (outcome == 3), "only area damage creates a stone burst (%s)" % reward_name)
		var quake_sound: AudioStreamPlayer2D = null
		for child in world.get_children():
			if child is AudioStreamPlayer2D and child.stream != null \
					and child.stream.resource_path.get_file() == "terremoto sismico.mp3":
				quake_sound = child
		var quake_is_softened := quake_sound != null and quake_sound.playing and quake_sound.volume_db < -6.0
		_check(quake_is_softened == (outcome == 3), "only area damage plays the softer L4 earthquake sound (%s)" % reward_name)
		if burst != null:
			var textures: Array[String] = []
			var wave_diameter := 0.0
			for child in burst.get_children():
				if child is AnimatedSprite2D:
					var frame := child.sprite_frames.get_frame_texture(&"default", 0) as AtlasTexture
					textures.append(frame.atlas.resource_path.get_file())
					if textures[-1] == "SISMIC STUN-Sheet.png":
						wave_diameter = frame.get_width() * child.scale.x
			_check(textures.has("Rock Arrow Impact.png") and textures.has("SISMIC STUN-Sheet.png"),
				"the well plays the stone projectile debris and seismic animation")
			_check(is_equal_approx(wave_diameter, 160.0), "the seismic animation matches the 80-pixel damage radius")
			await create_timer(1.4).timeout
			_check(not is_instance_valid(burst), "the stone burst disappears once its animation finishes")
		if is_instance_valid(quake_sound) and quake_sound.playing:
			await quake_sound.finished
			await process_frame
			_check(not is_instance_valid(quake_sound), "the L4 sound is released once playback finishes")
		var coins := get_nodes_in_group("gold")
		var petals := get_nodes_in_group("petal")
		_check(coins.size() == (amount if outcome == 0 else 0) and petals.size() == (amount if outcome == 2 else 0),
			"only the selected pickups appear on the ground (%s)" % reward_name)
		for pickup in coins + petals:
			if not is_instance_valid(pickup):
				continue
			# A colisão do player fica 8 px acima do centro de coleta do pickup.
			player.global_position = pickup.global_position + Vector2(0, 8)
			for frame in 3:
				await physics_frame
		_check(player.gold == gold_before + (amount if outcome == 0 else 0)
			and player.petals == petals_before + (amount if outcome == 2 else 0),
			"walking over pickups grants the selected reward once (%s)" % reward_name)
		if not coins.is_empty() or not petals.is_empty():
			await create_timer(0.35).timeout
	# Normal healing still obeys the item's penalty.
	player.hp = player.max_hp - 20.0
	player.heal(10.0)
	_check(player.hp == player.max_hp - 13.0, "normal healing keeps the Sanguinário penalty")


func _seed_for_roll(lower: float, upper: float) -> int:
	var rng := RandomNumberGenerator.new()
	for candidate in range(100000):
		rng.seed = candidate
		var roll := rng.randf()
		if roll >= lower and roll < upper:
			return candidate
	return -1
