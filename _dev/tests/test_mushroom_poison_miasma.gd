extends SceneTree

# Cogumelo venenoso da Capivara: ao explodir, a área de veneno solta a nuvem roxa
# (fumaça do Totem Pantanoso recolorida) EM VOLTA do cogumelo — mesmo com o mundo
# deslocado da origem — e as nuvens somem junto com o veneno.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _puffs(world: Node) -> Array:
	var out: Array = []
	for c in world.get_children():
		if c.scene_file_path == "res://scenes/allies/capivara_mushroom_miasma.tscn":
			out.append(c)
	return out


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	world.position = Vector2(40, 30)
	root.add_child(world)
	current_scene = world
	var m: Node2D = load("res://scenes/allies/capivara_mushroom.tscn").instantiate()
	m.is_damage_variant = true
	m.position = Vector2(110, 80)
	world.add_child(m)
	var normal: Node2D = load("res://scenes/allies/capivara_mushroom.tscn").instantiate()
	normal.position = Vector2(300, 80)
	world.add_child(normal)
	await process_frame
	# Desenho próprio do venenoso (sem filtro roxo); o normal continua igual.
	var ms: AnimatedSprite2D = m.get_node("AnimatedSprite2D")
	var ns: AnimatedSprite2D = normal.get_node("AnimatedSprite2D")
	var mtex: Texture2D = ms.sprite_frames.get_frame_texture(&"idle", 0)
	var ntex: Texture2D = ns.sprite_frames.get_frame_texture(&"idle", 0)
	check(mtex is AtlasTexture and (mtex as AtlasTexture).atlas.resource_path.ends_with("cogumelo venenoso.png"), "venenoso usa o desenho novo")
	check(ms.modulate == Color.WHITE, "venenoso sem filtro roxo")
	check(ms.sprite_frames.get_frame_count(&"idle") == 3, "venenoso mantém os 3 quadros da respiração")
	check(ntex is AtlasTexture and (ntex as AtlasTexture).atlas.resource_path.ends_with("Sprite-capivara-joe-Sheet.png"), "cogumelo de buff continua com o desenho normal")
	var center: Vector2 = m.global_position
	m._trigger_damage_explosion()
	await process_frame
	await process_frame

	var aoe: Node2D = null
	for c in world.get_children():
		if c.name.begins_with("CapivaraMushroomAoe"):
			aoe = c
	check(aoe != null, "área de veneno criada")
	if aoe != null:
		check(aoe.global_position.distance_to(center) < 0.5, "área nasce no cogumelo (%s vs %s)" % [aoe.global_position, center])
	var puffs: Array = _puffs(world)
	check(puffs.size() == 7, "7 nuvens roxas (centro + anel) (veio %d)" % puffs.size())
	var far: int = 0
	for p in puffs:
		if (p as Node2D).global_position.distance_to(center) > 30.0:
			far += 1
	check(far == 0, "todas as nuvens em volta do cogumelo")
	if puffs.size() > 0:
		var p0: Node = puffs[0]
		check(is_equal_approx(float(p0.lifetime), 4.5), "nuvem dura o veneno menos o fade (%.2f)" % float(p0.lifetime))
		var spr: AnimatedSprite2D = p0.get_node("AnimatedSprite2D")
		var tex: Texture2D = spr.sprite_frames.get_frame_texture(&"default", 0)
		var path: String = (tex as AtlasTexture).atlas.resource_path if tex is AtlasTexture else ""
		check(path.ends_with("miasma do cogumelo.png"), "usa a fumaça roxa (%s)" % path)
		check(spr.scale.x < 1.15, "nuvem nasce menor e cresce (%.2f)" % spr.scale.x)

	# O Totem continua com a nuvem de sempre (não cresce).
	var tm: Node2D = load("res://scenes/effects/totem_miasma.tscn").instantiate()
	world.add_child(tm)
	check(is_equal_approx((tm.get_node("AnimatedSprite2D") as Node2D).scale.x, 1.8), "nuvem do Totem não mudou")

	await create_timer(5.3).timeout
	check(_puffs(world).is_empty(), "nuvens somem quando o veneno acaba")
	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
