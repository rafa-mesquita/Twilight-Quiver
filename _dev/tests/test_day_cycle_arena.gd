extends SceneTree

# Crepúsculo na arena da Duskrose (waves 14 e 21). Pedido do Rafa: o anoitecer e as
# sombras também valem na arena, e o horário segue de onde parou — nada de voltar
# ao neutro na arena e reescurecer (fade de 20 s) na wave seguinte.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func make_prop(parent: Node, scene_path: String, h: int = 40) -> Node2D:
	var prop := Node2D.new()
	prop.scene_file_path = scene_path
	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	var img := Image.create(10, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	spr.texture = ImageTexture.create_from_image(img)
	prop.add_child(spr)
	parent.add_child(prop)
	return prop


func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	var main_prop := make_prop(world, "res://scenes/world/props/arvore.tscn")
	await process_frame
	var dc := DayCycle.new()
	root.add_child(dc)
	dc.setup(world)
	var k14: Dictionary = DayCycleKeys.state_for_wave(14)
	dc.reset_to_wave(13)

	# Wave 14 na arena: o mapa da arena entra depois do on_wave_started.
	dc.on_wave_started(14, true)
	var arena := Node2D.new()
	arena.name = "Wave14Map"
	root.add_child(arena)
	var tree_a := make_prop(arena, "res://scenes/world/props/arvore.tscn")
	var casa := make_prop(arena, "res://scenes/world/props/casa.tscn")
	var poste := make_prop(arena, "res://scenes/world/props/poste.tscn")
	var lamp := PointLight2D.new()
	lamp.name = "LampLight"
	poste.add_child(lamp)
	var vf := Node2D.new()
	vf.name = "VerticalFences"
	arena.add_child(vf)
	var f1 := make_prop(vf, "res://scenes/world/props/cerca_cima.tscn", 14)
	f1.position = Vector2(50, 0)
	var f2 := make_prop(vf, "res://scenes/world/props/cerca_cima_end.tscn", 14)
	f2.position = Vector2(50, 14)
	var roses := Node2D.new()
	roses.name = "DecorativeRoses"
	arena.add_child(roses)
	var rose := make_prop(roses, "res://scenes/world/decorative_rose.tscn")
	var wall := make_prop(arena, "res://scenes/world/wall.tscn")
	# No wave14_map.tscn tem árvore filha de árvore (Arvore4B/Arvore4B, Arvore5/Arvore6).
	var nested := make_prop(tree_a, "res://scenes/world/props/arvore_2.tscn")
	await process_frame
	dc.attach_arena(arena)
	dc._process(DayCycle.TRANSITION_TIME + 0.1)

	check(dc._cm.color.is_equal_approx(k14["tint"]), "arena W14: tom do crepúsculo (não neutro)")
	var sh_tree: ProjectedShadow = tree_a.get_node_or_null("ProjectedShadow")
	check(sh_tree != null and sh_tree.visible, "arena: árvore da arena ganhou sombra visível")
	check(casa.get_node_or_null("ProjectedShadow") != null, "arena: casa ganhou sombra")
	check(nested.get_node_or_null("ProjectedShadow") != null, "arena: árvore aninhada em outra árvore também ganha sombra")
	check(f1.get_node_or_null("ProjectedShadow") != null and f2.get_node_or_null("ProjectedShadow") == null, "arena: cerca vertical vira 1 faixa por trecho")
	check(rose.get_node_or_null("ProjectedShadow") == null and wall.get_node_or_null("ProjectedShadow") == null, "arena: rosas e paredes não ganham sombra")
	check(is_equal_approx(lamp.energy, float(k14["lamp"])), "arena: poste da arena aceso no crepúsculo (%.2f)" % lamp.energy)
	var main_sh: ProjectedShadow = main_prop.get_node_or_null("ProjectedShadow")
	check(main_sh != null and main_sh.visible, "sombras do mapa 1 continuam ativas (o mapa só fica escondido)")

	# Duskrose derrotada: arena some, wave 15 continua do mesmo horário, sem fade.
	arena.queue_free()
	await process_frame
	var before: Color = dc._cm.color
	dc.on_wave_started(15, false)
	dc._process(0.5)
	check(dc._cm.color.is_equal_approx(before) and before.is_equal_approx(DayCycleKeys.state_for_wave(15)["tint"]), "wave 15: segue do mesmo tom, sem reescurecer")
	check(dc._shadows.all(func(s): return is_instance_valid(s)), "sombras da arena liberadas somem da lista")
	check(main_sh.visible, "wave 15: sombras do mapa 1 visíveis")

	# Wave 21 (boss duplo) idem: já no crepúsculo máximo, arena não muda o tom.
	dc.on_wave_started(21, true)
	dc._process(DayCycle.TRANSITION_TIME + 0.1)
	check(dc._cm.color.is_equal_approx(DayCycleKeys.state_for_wave(21)["tint"]), "arena W21: crepúsculo")

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
