extends Node2D

# Prévia das propostas do tiro de água (Fúria da Maré): 4 faixas (atual, A, B, C)
# atirando da esquerda pra direita com a flecha real (arrow.tscn, is_tide) e
# depois a Chuva de Flechas caindo com cada uma. Nas propostas, o desenho é
# trocado pelo sheet de _dev/ferramentas-agua/tiro_agua_*.png, o rastro vai pra
# cor da poça e o splash do impacto é recolorido pra mesma paleta.
# Rodar com janela + --write-movie:
#   "$G" --path . --audio-driver Dummy --fixed-fps 60 --write-movie out.avi --quit-after 900 res://_dev/ferramentas-agua/previa_tiro_agua.tscn

const ARROW := preload("res://scenes/skills/arrow.tscn")
const BG := preload("res://assets/Hud/maps/duskhollow.png")
const IMPACT := preload("res://assets/effects/water/water_impact.png")

const P_D := Color("62b8ec")
const P_B := Color("80ccf2")
const P_L := Color("a0dcfb")
const P_H := Color("e8f5fc")

# [rótulo, sheet, tamanho do quadro, quadros, fps, cabeça (px no quadro), estilo]
var PROPOSTAS: Array = [
	["ATUAL", null, Vector2i.ZERO, 0, 0.0, Vector2.ZERO, ""],
	["A  gota", "res://_dev/ferramentas-agua/tiro_agua_a.png", Vector2i(20, 9), 8, 16.0, Vector2(14.5, 4.5), "a"],
	["B  bolha + espuma", "res://_dev/ferramentas-agua/tiro_agua_b.png", Vector2i(17, 11), 8, 14.0, Vector2(11.0, 5.5), "b"],
	["C  jato", "res://_dev/ferramentas-agua/tiro_agua_c.png", Vector2i(26, 9), 8, 18.0, Vector2(21.0, 4.5), "c"],
]
const LANE_Y := [-96.0, -36.0, 24.0, 84.0]
const START_X := -200.0
const SHOT_EVERY := 0.55
const FASE_TIROS := 7.5   # segundos de tiro reto
const FASE_CHUVA := 6.5   # depois, chuva

var _t := 0.0
var _next_shot := 0.3
var _next_rain := 0.0
var _impact_recolor: Texture2D
var _sheets := {}
var _ents: Node2D


func _ready() -> void:
	var bg := Sprite2D.new()
	bg.texture = BG
	bg.scale = Vector2(1.0, 1.0)
	bg.z_index = -10
	add_child(bg)
	_ents = Node2D.new()
	_ents.y_sort_enabled = true
	add_child(_ents)
	for i in PROPOSTAS.size():
		var lb := Label.new()
		lb.text = PROPOSTAS[i][0]
		lb.position = Vector2(-232, LANE_Y[i] - 20)
		lb.add_theme_font_size_override("font_size", 8)
		lb.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		lb.add_theme_constant_override("outline_size", 3)
		lb.z_index = 20
		add_child(lb)
		if PROPOSTAS[i][1] != null:
			_sheets[i] = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(PROPOSTAS[i][1])))
	_impact_recolor = _recolor_impact()
	get_tree().node_added.connect(_on_node_added)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4.0, 4.0)
	cam.position = Vector2(0, -6)
	add_child(cam)


func _process(delta: float) -> void:
	_t += delta
	if _t < FASE_TIROS:
		if _t >= _next_shot:
			_next_shot += SHOT_EVERY
			for i in PROPOSTAS.size():
				_shoot(i, _t < FASE_TIROS * 0.5)
	elif _t < FASE_TIROS + FASE_CHUVA:
		if _t >= _next_rain + FASE_TIROS:
			_next_rain += 0.45
			for i in PROPOSTAS.size():
				_rain(i)


func _shoot(i: int, reto: bool) -> void:
	var a: Node2D = ARROW.instantiate()
	a.is_tide = true
	a.speed = 110.0
	a.lifetime = 2.6 if reto else 1.6
	a.position = Vector2(START_X, LANE_Y[i])
	var dir := Vector2.RIGHT
	if not reto:
		# Segunda metade: tiros em ângulos variados (diagonal e pra esquerda).
		var angs := [-0.5, 0.35, PI - 0.3, -2.4, 0.0]
		var k := int(_t / SHOT_EVERY) % angs.size()
		dir = Vector2.from_angle(angs[k])
		a.position = Vector2(-20 + 40 * (k % 2), LANE_Y[i])
	a.direction = dir
	a.set_meta(&"lane", i)
	_ents.add_child(a)
	_apply(a, i)


func _rain(i: int) -> void:
	var a: Node2D = ARROW.instantiate()
	a.is_tide = true
	a.is_rain = true
	a.play_shoot_sound = false
	a.position = Vector2(randf_range(-120, 160), LANE_Y[i] + randf_range(-10, 10))
	a.set_meta(&"lane", i)
	_ents.add_child(a)
	_apply(a, i)


func _water_sprite(a: Node) -> AnimatedSprite2D:
	for c in a.get_children():
		if c is AnimatedSprite2D and c.name != &"FireSprite" and c.name != &"StoneSprite":
			return c
	return null


func _apply(a: Node2D, i: int) -> void:
	if i == 0:
		return
	var p: Array = PROPOSTAS[i]
	var spr := _water_sprite(a)
	if spr == null:
		return
	var size: Vector2i = p[2]
	var sf := SpriteFrames.new()
	sf.set_animation_speed(&"default", p[4])
	for f in int(p[3]):
		var at := AtlasTexture.new()
		at.atlas = _sheets[i]
		at.region = Rect2(f * size.x, 0, size.x, size.y)
		sf.add_frame(&"default", at)
	spr.sprite_frames = sf
	spr.play(&"default")
	spr.frame = randi() % int(p[3])
	var head: Vector2 = p[5]
	spr.offset = Vector2(size) * 0.5 - head
	spr.modulate.a = 0.92
	# Tiro indo pra esquerda: espelha em y pro brilho continuar em cima.
	if absf(wrapf(a.rotation, -PI, PI)) > PI * 0.5:
		spr.flip_v = true
		spr.offset.y = -spr.offset.y
	var trail: Line2D = a.get_node_or_null("Trail")
	if trail != null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		grad.colors = PackedColorArray([Color(P_L, 0.0), Color(P_B, 0.6)])
		trail.gradient = grad
		var wc := Curve.new()
		wc.add_point(Vector2(0.0, 0.15))
		wc.add_point(Vector2(1.0, 1.0))
		trail.width_curve = wc
		match String(p[6]):
			"a":
				trail.width = 4.0
				a.trail_max_points = 9
			"b":
				trail.width = 5.0
				a.trail_max_points = 7
			"c":
				trail.width = 3.0
				a.trail_max_points = 13
	_add_droplets(spr, String(p[6]))


func _add_droplets(spr: Node2D, estilo: String) -> void:
	var pt := CPUParticles2D.new()
	pt.local_coords = false
	pt.amount = {"a": 6, "b": 10, "c": 14}[estilo]
	pt.lifetime = {"a": 0.35, "b": 0.4, "c": 0.3}[estilo]
	pt.position = Vector2(-2, 0)
	pt.direction = Vector2.LEFT
	pt.spread = {"a": 25.0, "b": 50.0, "c": 35.0}[estilo]
	pt.initial_velocity_min = 10.0
	pt.initial_velocity_max = {"a": 25.0, "b": 30.0, "c": 45.0}[estilo]
	pt.gravity = Vector2(0, 90)
	pt.scale_amount_min = 1.0
	pt.scale_amount_max = 1.6
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([P_H, P_L, Color(P_B, 0.0)])
	pt.color_ramp = ramp
	spr.add_child(pt)


func _on_node_added(n: Node) -> void:
	# Splash do impacto nas propostas: mesma anim, paleta da poça.
	if not (n is AnimatedSprite2D):
		return
	var s := n as AnimatedSprite2D
	await get_tree().process_frame
	if not is_instance_valid(s) or s.sprite_frames == null:
		return
	var f0 := s.sprite_frames.get_frame_texture(&"default", 0)
	if not (f0 is AtlasTexture) or (f0 as AtlasTexture).atlas != IMPACT:
		return
	# Qual faixa: pela altura (a do atual fica com o splash original).
	var lane := 0
	var best := 1e9
	for i in LANE_Y.size():
		var d := absf(s.global_position.y - LANE_Y[i])
		if d < best:
			best = d
			lane = i
	if lane == 0:
		return
	for f in s.sprite_frames.get_frame_count(&"default"):
		var at := s.sprite_frames.get_frame_texture(&"default", f) as AtlasTexture
		at.atlas = _impact_recolor


func _recolor_impact() -> Texture2D:
	# Troca cada pixel pela cor da poça mais próxima em brilho (escuro → D,
	# médio → B, claro → H), mantendo o alfa.
	var img := IMPACT.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var lum := c.get_luminance()
			var nc := P_D if lum < 0.43 else (P_B if lum < 0.7 else P_H)
			img.set_pixel(x, y, Color(nc, c.a))
			n += 1
	print("recolor impact px=", n)
	return ImageTexture.create_from_image(img)
