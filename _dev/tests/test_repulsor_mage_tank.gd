extends SceneTree

# Com Claudio/Verde (tank_ally) em campo, o mago mira no tanque a QUALQUER distância.
# A exceção do tanque (não empurrar quem mira nele) existe pro tanque não perder a
# atenção — no mago empurrar não muda o alvo, então ele tem que ser empurrado.
# Macaco mirando no tanque continua sem empurrão. Cenas reais, longe da origem.

const MAGES := [
	"res://scenes/enemies/mage_enemy.tscn",
	"res://scenes/enemies/fire_mage.tscn",
	"res://scenes/enemies/ice_mage.tscn",
	"res://scenes/enemies/electric_mage.tscn",
	"res://scenes/enemies/summoner_mage.tscn",
]

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _spawn_wave(world: Node2D, at: Vector2, origin: Vector2) -> void:
	var wave: Node2D = load("res://scenes/skills/repulsor_wave.tscn").instantiate()
	wave.radius = 45.0
	wave.strength = 190.0
	wave.push_origin = origin
	wave.position = at
	world.add_child(wave)


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var player := CharacterBody2D.new()
	player.add_to_group("player")
	player.position = Vector2(1000, 1000)
	world.add_child(player)
	var tank := Node2D.new()
	tank.add_to_group("tank_ally")
	world.add_child(tank)

	var mages: Array = []
	var i: int = 0
	for path in MAGES:
		var m: Node2D = load(path).instantiate()
		m.position = Vector2(1140, 880 + i * 60)
		world.add_child(m)
		mages.append(m)
		i += 1
	# Macaco colado no tanque (tanque mais perto que o player → mira no tanque).
	tank.position = Vector2(700, 1000)
	var monkey: Node2D = load("res://scenes/enemies/monkey_enemy.tscn").instantiate()
	monkey.position = Vector2(690, 1000)
	world.add_child(monkey)
	for f in 3:
		await physics_frame

	for m in mages:
		check(m.current_target == tank, "%s mira no tanque" % m.name)
		_spawn_wave(world, m.global_position, player.global_position)
		var away: Vector2 = (m.global_position - player.global_position).normalized()
		check(m.knockback_velocity.dot(away) > 100.0,
			"%s mirando no tanque é empurrado pra longe do player (kb=%s)" % [m.name, m.knockback_velocity])

	check(monkey.current_target == tank, "macaco perto do tanque mira nele")
	_spawn_wave(world, monkey.global_position, player.global_position)
	check(monkey.knockback_velocity == Vector2.ZERO, "macaco mirando no tanque continua sem empurrão")

	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
