extends SceneTree


class DamageTarget extends Node2D:
	var hits: Array[float] = []

	func take_damage(amount: float) -> void:
		hits.append(amount)


const TRAIL_SCRIPT := "res://scripts/effects/fenda_ground_trail.gd"
const IMPACT_SCRIPT := "res://scripts/effects/fenda_landing_impact.gd"
var failures: int = 0


func _initialize() -> void:
	create_timer(10.0).timeout.connect(func() -> void:
		check(false, "watchdog")
		quit(1)
	)
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	var player = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.fenda_level = 2
	player.critical_chance_level = 0

	var normal := target_at(world, Vector2(160, 200))
	player._fenda_cut(Vector2(80, 200), Vector2(240, 200))
	await create_timer(0.65).timeout
	check(find_trails(world).is_empty(), "Fenda normal não deixa rastro")

	player.dev_set_diamond_upgrade("fenda")
	player.fenda_level = 1
	var on_trail := target_at(world, Vector2(160, 114))
	var outside_trail := target_at(world, Vector2(160, 115))
	var entering := target_at(world, Vector2(180, 150))
	var leaving := target_at(world, Vector2(140, 100))
	var shielded := target_at(world, Vector2(150, 100))
	shielded.add_to_group("boss_shielded")
	player._fenda_cut(Vector2(80, 100), Vector2(240, 100))

	await create_timer(0.30).timeout
	check(find_trails(world).is_empty(), "rastro começa somente após o corte")
	await create_timer(0.35).timeout
	check(find_trails(world).size() == 1, "Diamante L1 deixa um rastro no chão")
	check(on_trail.hits == [30.0], "primeiro segundo do rastro começa sem acerto imediato")
	await create_timer(0.95).timeout
	check(on_trail.hits == [30.0, 5.0], "primeiro pulso causa 5 de dano")
	check(leaving.hits == [30.0, 5.0], "inimigo no rastro recebe o pulso")
	entering.position.y -= 50
	leaving.position.y += 50

	await create_timer(1.0).timeout
	check(find_trails(world).size() == 1 and on_trail.hits == [30.0, 5.0, 5.0],
		"rastro continua ativo no segundo pulso")
	await create_timer(1.0).timeout
	check(find_trails(world).is_empty(), "rastro some depois de 3 segundos")
	check(on_trail.hits == [30.0, 5.0, 5.0, 5.0], "três pulsos somam 15 de dano")
	check(outside_trail.hits == [30.0], "rastro tem alcance menor que o corte")
	check(entering.hits == [5.0, 5.0] and leaving.hits == [30.0, 5.0],
		"cada pulso usa a posição atual dos inimigos")
	check(shielded.hits.is_empty(), "rastro respeita o escudo do chefe")
	check(normal.hits == [25.0], "Fenda sem Diamante só deu o dano do corte")

	player._fenda_cut(Vector2(300, 100), Vector2(300, 100))
	await create_timer(0.60).timeout
	check(find_trails(world).is_empty(), "Fenda sem deslocamento não deixa linha no chão")
	var impact: Node2D
	for child in world.get_children():
		var script: Script = child.get_script()
		if script != null and script.resource_path == IMPACT_SCRIPT:
			impact = child
	var sounds := impact.find_children("*", "AudioStreamPlayer2D", false, false) if impact else []
	check(sounds.size() == 1 and sounds[0].playing and sounds[0].bus == &"SFX",
		"pouso da Fenda toca um único som mesmo sem acertar inimigos")

	await create_timer(0.45).timeout
	world.queue_free()
	await process_frame
	print("FAILURES: ", failures)
	quit(int(failures > 0))


func find_trails(world: Node2D) -> Array[Node]:
	return world.get_children().filter(func(node: Node) -> bool:
		var script: Script = node.get_script()
		return script != null and script.resource_path == TRAIL_SCRIPT
	)


func target_at(world: Node2D, center: Vector2) -> DamageTarget:
	var target := DamageTarget.new()
	target.position = center + Vector2(0, 12)
	target.add_to_group("enemy")
	world.add_child(target)
	return target


func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failures += 1
