extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_prop(world: Node, mirrored: bool) -> Node2D:
	var prop := Node2D.new()
	var spr := Sprite2D.new()
	var img := Image.create(10, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	spr.texture = ImageTexture.create_from_image(img)
	spr.centered = false
	spr.offset = Vector2(-5, -40)
	prop.add_child(spr)
	if mirrored:
		prop.scale = Vector2(-1, 1)
	world.add_child(prop)
	return prop

func _initialize() -> void:
	var world := Node2D.new()
	root.add_child(world)
	await process_frame
	var k1: Dictionary = DayCycleKeys.state_for_wave(1)
	var prop := make_prop(world, false)
	var sh := ProjectedShadow.attach_to(prop)
	check(sh != null, "attach_to cria a sombra")
	check(ProjectedShadow.attach_to(prop) == sh, "attach_to de novo devolve a mesma (idempotente)")
	var count := 0
	for c in prop.get_children():
		if c is ProjectedShadow:
			count += 1
	check(count == 1, "so 1 sombra no prop")
	sh.apply(k1, PackedVector2Array())
	check(is_equal_approx(sh.skew, -0.55) and is_equal_approx(sh.scale.y, 0.42) and is_equal_approx(sh.modulate.a, 0.34), "apply wave 1: skew -0.55, len 0.42, alpha 0.34")
	var mprop := make_prop(world, true)
	var msh := ProjectedShadow.attach_to(mprop)
	msh.apply(k1, PackedVector2Array())
	check(is_equal_approx(msh.skew, 0.55), "prop espelhado: skew compensado (+0.55) -> mesma direcao")
	var empty := Node2D.new()
	world.add_child(empty)
	check(ProjectedShadow.attach_to(empty) == null, "prop sem sprite: sem sombra")
	check(sh._mat.get_shader_parameter("light_count") == 0, "sem luzes: light_count 0, sem erro")
	# Sprite animado: a cópia segue o quadro.
	var aprop := Node2D.new()
	var anim := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	for i in 4:
		sf.add_frame(&"default", tex)
	anim.sprite_frames = sf
	aprop.add_child(anim)
	world.add_child(aprop)
	var ash := ProjectedShadow.attach_to(aprop)
	anim.frame = 2
	ash._process(0.0)
	var copy: AnimatedSprite2D = null
	for c in ash.get_children():
		if c is AnimatedSprite2D:
			copy = c
	check(copy != null and copy.frame == 2, "sprite animado: copia segue o quadro (2)")
	quit(1 if failures > 0 else 0)
