extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_sprite_prop(parent: Node) -> Node2D:
	var prop := Node2D.new()
	var spr := Sprite2D.new()
	var img := Image.create(10, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	spr.texture = ImageTexture.create_from_image(img)
	prop.add_child(spr)
	parent.add_child(prop)
	return prop

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	var prop := make_sprite_prop(world)
	var poste := Node2D.new()
	var lamp := PointLight2D.new()
	lamp.name = "LampLight"
	poste.add_child(lamp)
	world.add_child(poste)
	await process_frame
	var dc := DayCycle.new()
	root.add_child(dc)
	dc.setup(world)
	var k1: Dictionary = DayCycleKeys.state_for_wave(1)
	var k14: Dictionary = DayCycleKeys.state_for_wave(14)
	var sh: ProjectedShadow = prop.get_node_or_null("ProjectedShadow")
	check(sh != null, "setup: prop ganhou sombra projetada")
	check(dc._cm.color.is_equal_approx(k1["tint"]), "setup: tom da wave 1")
	dc.reset_to_wave(14)
	check(is_equal_approx(lamp.energy, 1.4), "reset 14: poste aceso (1.4)")
	dc.on_wave_started(14, true)
	dc._process(DayCycle.TRANSITION_TIME + 0.1)
	check(dc._cm.color.is_equal_approx(k14["tint"]) and sh.visible, "arena: mantém o crepúsculo e a sombra (ver test_day_cycle_arena)")
	dc.on_wave_started(15, false)
	dc._process(DayCycle.TRANSITION_TIME + 0.1)
	check(sh.visible and dc._cm.color.is_equal_approx(k14["tint"]), "wave seguinte: crepusculo segue e sombra visível")
	dc.reset_to_wave(1)
	check(dc._cm.color.is_equal_approx(k1["tint"]), "reset 1 (run nova): volta ao fim de tarde")
	# Meio da transição: entre os dois estados.
	dc.on_wave_started(7, false)
	dc._process(DayCycle.TRANSITION_TIME * 0.5)
	var mid: float = float(dc.current_state["skew"])
	check(mid > 0.35 and mid < 0.55, "transicao: no meio do caminho (skew %.2f)" % mid)
	# Estrutura registrada 2x: 1 sombra só.
	var st := make_sprite_prop(world)
	DayCycle.register_structure(st)
	DayCycle.register_structure(st)
	var n := 0
	for c in st.get_children():
		if c is ProjectedShadow:
			n += 1
	check(n == 1, "register_structure 2x: 1 sombra")
	quit(1 if failures > 0 else 0)
