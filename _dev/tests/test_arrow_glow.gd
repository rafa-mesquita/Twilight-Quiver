extends SceneTree

# Flechas elementais que emitem luz (fogo, gelo, maldição, raio) ganham um glow
# suave colorido; as outras (normal, pedra, maré...) não.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_arrow(world: Node, flag: String) -> Node:
	var a: Node = load("res://scenes/skills/arrow.tscn").instantiate()
	if flag != "":
		a.set(flag, true)
	a.play_shoot_sound = false
	world.add_child(a)
	return a

func glow_of(a: Node) -> PointLight2D:
	return a.get_node_or_null("ElementGlow") as PointLight2D

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	await process_frame
	var expected := {
		"is_fire": Color(1.0, 0.55, 0.2),
		"is_ice": Color(0.55, 0.85, 1.0),
		"is_curse": Color(0.72, 0.38, 1.0),
		"is_chain": Color(1.0, 0.92, 0.4),
	}
	for flag in expected.keys():
		var g := glow_of(make_arrow(world, flag))
		check(g != null and g.color.is_equal_approx(expected[flag]), "%s: glow colorido" % flag)
	for flag in ["", "is_stone", "is_tide"]:
		check(glow_of(make_arrow(world, flag)) == null, "%s: sem glow" % (flag if flag != "" else "flecha normal"))
	quit(1 if failures > 0 else 0)
