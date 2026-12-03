extends SceneTree

# Mesma animação da geada (FrostFloorFx) na área de slow do Leno e na poça da
# Fúria da Maré: nasce do centro, cintila e derrete pelas pontas (sem franja).
# Cada um com a sua cor (Leno rosa, água azul) — nada vira gelo.

const ICE_TEX := "res://assets/enemies/mage/ice mage slow area.png"
const LENO_TEX := "res://assets/aliados/Leno Slow area.png"
const PUDDLE_TEX := "res://assets/effects/water/poça chao.png"

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _fx_in(parent: Node) -> Array:
	var out: Array = []
	for c in parent.get_children():
		if c is FrostFloorFx:
			out.append(c)
	return out


func _tile_at(fx: Node, off: Vector2) -> Sprite2D:
	for s in fx.tiles():
		if (s as Sprite2D).position == off:
			return s
	return null


func _ramp_mid(fx: FrostFloorFx) -> Color:
	return fx.burst_particles().color_ramp.sample(0.5)


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	root.get_node("GameState").dev_godmode = false
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var leno_area_scene: PackedScene = load("res://scenes/allies/leno_slow_area.tscn")
	var leno_proj_scene: PackedScene = load("res://scenes/allies/leno_projectile.tscn")
	var arrow_scene: PackedScene = load("res://scenes/skills/arrow.tscn")
	var ice_tex: Texture2D = load(ICE_TEX)
	var leno_tex: Texture2D = load(LENO_TEX)
	var puddle_tex: Texture2D = load(PUDDLE_TEX)
	for i in 3:
		await process_frame

	# --- Leno: projétil solta UMA área em cruz (5 manchas) ---
	var proj: Node2D = leno_proj_scene.instantiate()
	world.add_child(proj)
	proj.global_position = Vector2(300, 300)
	proj._spawn_slow_area()
	var spawned: int = 0
	for c in world.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("leno_slow_area.gd"):
			spawned += 1
	check(spawned == 1, "projétil do Leno solta uma área só (tem %d)" % spawned)
	proj.queue_free()

	var area: Area2D = leno_area_scene.instantiate()
	area.lifetime = 1.6
	area.fade_duration = 0.6
	world.add_child(area)
	var fxs: Array = _fx_in(area)
	check(fxs.size() == 1, "área do Leno tem FrostFloorFx")
	if fxs.is_empty():
		print("FAILURES: ", failures)
		quit(1)
		return
	var fx: FrostFloorFx = fxs[0]
	check(fx.tiles().size() == 5, "5 manchas em cruz")
	var circles: int = 0
	for c in area.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is CircleShape2D:
			circles += 1
	check(circles == 5, "colisão: 5 círculos (mesma cobertura de antes) — tem %d" % circles)
	check(area.get_node_or_null("Sprite2D") == null, "sem sprite estático antigo")
	var center: Sprite2D = _tile_at(fx, Vector2.ZERO)
	var tip: Sprite2D = _tile_at(fx, Vector2(22, 0))
	check(center != null and tip != null, "tem mancha do centro e da ponta")
	check(center.texture == leno_tex and center.texture != ice_tex, "textura rosa do Leno, não gelo")
	check(tip.scale.x < 0.05, "ponta começa invisível")
	var mid := _ramp_mid(fx)
	check(mid.r > mid.g and mid.b > mid.g, "cristais rosados (r,b > g): %s" % mid)

	# Espera por frames (não por timer): um engasgo de frame faria o timer vencer
	# antes do primeiro passo do tween.
	for i in 120:
		if center.scale.x >= 0.8:
			break
		await process_frame
	check(center.scale.x > tip.scale.x + 0.2, "centro cresce antes da ponta (%.2f vs %.2f)" % [center.scale.x, tip.scale.x])

	await _wait(0.5)
	var grown: bool = true
	for s in fx.tiles():
		if absf((s as Sprite2D).scale.x - 1.5) > 0.03:
			grown = false
	check(grown, "manchas assentam na escala 1.5 (tamanho de antes)")
	check(fx.fringe().is_empty(), "sem franja lateral (Rafa: só a animação)")
	check(fx.sparkle_particles().emitting, "cintilantes ligados")

	await _wait(0.65)
	check(tip.modulate.a < center.modulate.a - 0.1, "derrete das pontas pro centro")
	check(is_equal_approx(area.modulate.a, 1.0), "sem fade do nó inteiro")

	# --- Fúria da Maré: poça que fica no chão ---
	var arrow: Node2D = arrow_scene.instantiate()
	arrow.is_tide = true
	arrow.play_shoot_sound = false
	world.add_child(arrow)
	var before: Array = _fx_in(world)
	arrow._spawn_tide_puddle(Vector2(120, 80))
	var after: Array = _fx_in(world)
	check(after.size() == before.size() + 1, "poça da maré é uma FrostFloorFx")
	if after.size() == before.size():
		print("FAILURES: ", failures)
		quit(1)
		return
	var wfx: FrostFloorFx = after[after.size() - 1]
	check(wfx.global_position == Vector2(120, 80), "poça no ponto do impacto")
	check(wfx.tiles().size() == 1, "uma poça central")
	var puddle: Sprite2D = wfx.tiles()[0]
	check(puddle.texture == puddle_tex and puddle.texture != ice_tex, "textura da poça, não gelo")
	check(puddle.scale.x < 0.05, "poça começa invisível")
	var wmid := _ramp_mid(wfx)
	check(wmid.b > wmid.r + 0.2, "gotas azuis, não brancas: %s" % wmid)
	await _wait(0.5)
	check(absf(puddle.scale.x - 1.4) < 0.03, "poça assenta na escala 1.4 (tamanho de antes)")
	check(wfx.fringe().is_empty(), "sem respingos laterais (só a animação)")
	# Evapora (começa em 2.5 − 1.4 = 1.1s): no meio do caminho a poça ainda tem o
	# tamanho cheio, mas parte dos pixels já sumiu, e sobe vapor.
	await _wait(1.2)
	var mat := puddle.material as ShaderMaterial
	check(mat != null, "poça tem shader de evaporação")
	if mat != null:
		var ev: float = float(mat.get_shader_parameter("evaporate"))
		check(ev > 0.1 and ev < 0.9, "evaporando aos poucos (evaporate=%.2f)" % ev)
	check(absf(puddle.scale.x - 1.4) < 0.03, "poça não encolhe ao evaporar")
	check(wfx.steam_particles() != null and wfx.steam_particles().emitting, "vapor subindo")
	await _wait(1.3)
	check(not is_instance_valid(wfx), "poça some sozinha depois de evaporar")

	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
