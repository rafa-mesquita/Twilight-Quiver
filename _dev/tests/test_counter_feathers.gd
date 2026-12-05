extends SceneTree

# Penas animadas do contador (opção C): saem da moldura e viram uma camada que
# balança/brilha; cada abate (mob_killed do contador) abre as penas em lilás.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var fwm := Node.new()
	fwm.add_to_group("wave_manager")
	world.add_child(fwm)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await process_frame

	# As coordenadas de extração abaixo são da moldura superior.
	hud._apply_left_hud_position(false)
	var initial_feathers: Node = hud.hud_frame.get_node_or_null("CounterFeathers")
	check(initial_feathers != null, "contador zerado já tem penas antes da primeira wave")
	hud.update_wave_progress(10, 10, 1)
	await process_frame
	var f: CounterFeathers = hud.hud_frame.get_node_or_null("CounterFeathers")
	check(f != null and f == initial_feathers, "o combate reutiliza as penas do contador")
	if f == null:
		quit(1)
		return
	check(f.pieces.size() > 200, "penas extraídas (%d px)" % f.pieces.size())
	var atlas := hud.hud_frame.texture as AtlasTexture
	check(atlas != null and atlas.region.position == Vector2.ZERO, "moldura continua no quadro 0")
	var base: Image = atlas.atlas.get_image()
	var holes := 0
	for p in f.pieces:
		if base.get_pixel(p[0], p[1]).a < 0.1:
			holes += 1
	check(holes == f.pieces.size(), "pixels das penas saíram da moldura (%d/%d)" % [holes, f.pieces.size()])
	# Hexágono e haste intactos: nenhuma peça dentro do hexágono.
	var in_hex := 0
	for p in f.pieces:
		if p[0] >= 12 and p[1] >= 25 and p[1] <= 46:
			in_hex += 1
	check(in_hex == 0, "hexágono intacto")

	hud.update_wave_progress(10, 10, 1)
	check(hud.hud_frame.get_children().filter(func(n): return n is CounterFeathers).size() == 1, "não duplica as penas")

	check(f._flare == 0.0, "sem flare antes do abate")
	hud.update_wave_progress(9, 10, 1)
	check(f._flare > 0.9, "abate abre as penas (flare %.2f)" % f._flare)
	await create_timer(0.6).timeout
	check(f._flare == 0.0, "flare volta ao normal")
	var t0: float = f._t
	await create_timer(0.2).timeout
	check(f._t > t0, "penas animando")

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
