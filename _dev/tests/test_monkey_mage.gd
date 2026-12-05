extends SceneTree

const MAGE_SCENES: Array[String] = [
	"mage_enemy.tscn",
	"summoner_mage.tscn",
	"fire_mage.tscn",
	"ice_mage.tscn",
	"electric_mage.tscn",
]

var failures: int = 0
var world: Node2D


func _initialize() -> void:
	create_timer(15.0).timeout.connect(func() -> void:
		check(false, "watchdog")
		quit(1))
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	await test_arm_hits()
	await test_shield_protectors()
	await test_initial_horde_with_bat()
	world.queue_free()
	await process_frame
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)


func test_arm_hits() -> void:
	var boss = spawn_boss()
	await wait_for_physics(2)

	# Centros dos pixels visíveis na borda da manga e da mão no idle de 64×64.
	# Os outros dois trajetos passam a 2,5 px da silhueta (raio da flecha: 2 px).
	await check_arrow(boss, -25.5, true, "flecha rente à manga")
	await check_arrow(boss, -28.5, false, "flecha logo fora da manga")
	await check_arrow(boss, 19.5, true, "flecha rente à mão")
	await check_arrow(boss, 22.5, false, "flecha logo fora da mão")
	boss.queue_free()
	await process_frame


func test_shield_protectors() -> void:
	var bats := [spawn_bat(-100.0), spawn_bat(100.0)]
	var boss = spawn_boss()
	check(not boss.is_in_group("boss_shielded"), "só morcegos ao entrar: sem escudo")
	await wait_for_physics(2)
	check(bats.all(func(bat): return not bat.is_in_group("boss_minion")),
		"morcegos fora da leva do escudo")
	check(boss.shield_counter() == -1, "só morcegos: contador segue no modo wave")
	await check_arrow(boss, 0.0, true, "só morcegos: flecha causa dano")
	for bat in bats:
		bat.queue_free()
	await process_frame

	for scene in MAGE_SCENES:
		var mage = load("res://scenes/enemies/" + scene).instantiate()
		mage.position = Vector2(0, 100)
		mage.gold_drop_chance = 0.0
		world.add_child(mage)
		await wait_for_physics(2)
		check(boss.is_in_group("boss_shielded") and boss.shield_counter() == 1,
			"%s mantém o escudo" % scene)
		if scene == MAGE_SCENES[0]:
			await check_arrow(boss, 0.0, false, "só mago: escudo bloqueia a flecha")
			bats = [spawn_bat(-100.0), spawn_bat(100.0)]
			await wait_for_physics(2)
			check(boss.shield_counter() == 1, "mago e morcegos: só o mago conta")
			await check_arrow(boss, 0.0, false, "mago e morcegos: escudo bloqueia a flecha")
		mage.take_damage(mage.hp)
		if scene == MAGE_SCENES[0]:
			var before: float = boss.hp
			boss.take_damage(1.0)
			check(boss.hp == before - 1.0, "último mago morto: dano no mesmo quadro passa")
		await wait_for_physics(2)
		check(not boss.is_in_group("boss_shielded") and boss.shield_counter() == 0,
			"%s morreu com morcegos vivos: escudo cai" % scene)
		if scene == MAGE_SCENES[0]:
			check(bats.all(func(bat): return is_instance_valid(bat) and bat.hp > 0.0),
				"morcegos continuam vivos após a morte do mago")
			await check_arrow(boss, 0.0, true, "último mago morreu: flecha volta a causar dano")
	boss.queue_free()
	for bat in bats:
		bat.queue_free()
	await process_frame


func test_initial_horde_with_bat() -> void:
	var bat := spawn_bat(-100.0)
	var boss = spawn_boss(0.25)
	boss.summon_cast_delay = 0.1
	boss.minion_horde_size = 1
	boss.summon_sound = null
	await wait_for_physics(40)
	check(boss.is_in_group("boss_shielded") and boss.shield_counter() == 1
		and not bat.is_in_group("boss_minion"),
		"só morcego na entrada: o mago invocado ativa o escudo")


func spawn_boss(initial_grace: float = 60.0) -> CharacterBody2D:
	var boss = load("res://scenes/enemies/mage_monkey.tscn").instantiate()
	boss.skip_entrance_animation = true
	boss.initial_horde_grace = initial_grace
	world.add_child(boss)
	return boss


func spawn_bat(x: float) -> CharacterBody2D:
	var bat = load("res://scenes/enemies/bat_enemy.tscn").instantiate()
	bat.position = Vector2(x, 100)
	world.add_child(bat)
	return bat


func check_arrow(boss, x: float, deals_damage: bool, label: String) -> void:
	var before: float = boss.hp
	var arrow = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow.position = boss.position + Vector2(x, 12)
	arrow.play_shoot_sound = false
	arrow.impact_sound = null
	world.add_child(arrow)
	arrow.set_direction(Vector2.UP)
	var expected_hp: float = before - (arrow.damage if deals_damage else 0.0)
	await wait_for_physics(16)
	check(is_equal_approx(boss.hp, expected_hp), label)
	arrow.queue_free()


func wait_for_physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failures += 1
