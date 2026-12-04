extends Node2D

const RIM_STEPS := 64
const IMPACT_DURATION := 0.36
const GLOW_COLOR := Color("f56e34")
const EMBER_COLOR := Color("eb8947")
const HOT_COLOR := Color("ffc47e")
const DANGER_GLOW := Color("ed405c")
const DANGER_EMBER := Color("f55c70")
const DANGER_CORE := Color("ff9297")
const SMOKE_COLOR := Color("ab9695")
const HEAT_SHADER: Shader = preload("res://shaders/fire_field_heat.gdshader")
const GROUND_SHADER: Shader = preload("res://shaders/fire_field_ground.gdshader")
const FLAME_ANCHORS: Array[Vector2] = [
	Vector2(-0.68, 0.28), Vector2(-0.39, -0.68),
	Vector2(0.56, -0.53), Vector2(0.47, 0.62),
	Vector2(-0.16, 0.63), Vector2(0.19, -0.72), Vector2(0.74, 0.16),
	Vector2(-0.30, -0.02), Vector2(0.22, 0.13),
]

@export var flame_frames: SpriteFrames

var _rim := PackedVector2Array()
var _embers := PackedVector2Array()
var _flame_origins := PackedVector2Array()
var _heat_material: ShaderMaterial
var _ground_material: ShaderMaterial
var _age: float = 0.0
var _glow_color := GLOW_COLOR
var _ember_color := EMBER_COLOR
var _hot_color := HOT_COLOR


func _ready() -> void:
	set_process(false)


func setup(axes: Vector2, hostile: bool) -> void:
	var flame_tint := Color(1.0, 0.87, 0.72, 0.78)
	if hostile:
		_glow_color = DANGER_GLOW
		_ember_color = DANGER_EMBER
		_hot_color = DANGER_CORE
		flame_tint = Color(1.13, 0.57, 0.68, 0.85)

	_setup_heat_haze(axes)
	_setup_scorched_ground(axes, hostile)
	_rim = ellipse_points(axes)
	if hostile:
		add_danger_outline(self, _rim)
	_rim.append(_rim[0])

	var rng := RandomNumberGenerator.new()
	rng.seed = 619
	for i in 32:
		var angle := TAU * i / 32.0 + rng.randf_range(-0.12, 0.12)
		var distance := sqrt(rng.randf_range(0.06, 0.96))
		_embers.append((Vector2.from_angle(angle) * axes * distance).round())

	for i in FLAME_ANCHORS.size():
		var flame := AnimatedSprite2D.new()
		flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		flame.sprite_frames = flame_frames
		var anchor := (FLAME_ANCHORS[i] * axes).round()
		_flame_origins.append(anchor)
		flame.position = anchor + Vector2(0, -2)
		var size := 0.40 + 0.05 * float((i * 3) % 5)
		var height := 1.08 if i % 3 == 0 else 0.85
		flame.scale = Vector2(size, size * height)
		flame.modulate = flame_tint
		flame.speed_scale = 0.82 + 0.13 * (i % 4)
		add_child(flame)
		flame.play()
		flame.set_frame_and_progress(i % flame_frames.get_frame_count(&"default"), fposmod(0.23 * i, 1.0))

	show()
	set_process(true)


static func ellipse_points(axes: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in RIM_STEPS:
		points.append(Vector2.from_angle(TAU * step / RIM_STEPS) * axes)
	return points


static func add_danger_outline(parent: Node2D, points: PackedVector2Array) -> void:
	var outline := Line2D.new()
	outline.name = &"DangerOutline"
	outline.points = points
	outline.closed = true
	outline.width = 1.35
	outline.default_color = Color("842634")
	parent.add_child(outline)


func _setup_heat_haze(axes: Vector2) -> void:
	var haze_axes := axes * Vector2(1.02, 1.20)
	var bounds := Rect2(Vector2(0, -axes.y * 0.18) - haze_axes, haze_axes * 2.0)
	# No renderizador Compatibility a cópia retangular usa coordenadas do viewport.
	# Captura neste ponto da ordem de desenho, depois do chão e antes dos personagens.
	var capture := BackBufferCopy.new()
	capture.name = &"HeatCapture"
	capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	capture.z_index = -1
	add_child(capture)

	_heat_material = ShaderMaterial.new()
	_heat_material.shader = HEAT_SHADER
	_add_ground_rect(&"HeatHaze", bounds, _heat_material)


func _setup_scorched_ground(axes: Vector2, hostile: bool) -> void:
	_ground_material = ShaderMaterial.new()
	_ground_material.shader = GROUND_SHADER
	_ground_material.set_shader_parameter(&"axes", axes)
	_ground_material.set_shader_parameter(&"flame_anchors", PackedVector2Array(FLAME_ANCHORS))
	_ground_material.set_shader_parameter(&"hostile", hostile)
	var border := axes * 1.12
	_add_ground_rect(&"ScorchedGround", Rect2(-border, border * 2.0), _ground_material)


func _add_ground_rect(item_name: StringName, bounds: Rect2, shader_material: ShaderMaterial) -> void:
	var layer := ColorRect.new()
	layer.name = item_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.position = bounds.position
	layer.size = bounds.size
	layer.z_index = -1
	layer.material = shader_material
	add_child(layer)


func _process(delta: float) -> void:
	_age += delta
	_heat_material.set_shader_parameter(&"age", _age)
	_ground_material.set_shader_parameter(&"age", _age)
	queue_redraw()


func _draw() -> void:
	if _rim.is_empty():
		return
	_draw_embers()
	_draw_smoke()
	if _age < IMPACT_DURATION:
		var progress := _age / IMPACT_DURATION
		var spread := lerpf(0.12, 1.0, ease(progress, 0.55))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * spread)
		draw_polyline(_rim, Color(_glow_color, (1.0 - progress) * 0.48), 7.0)
		draw_polyline(_rim, Color(_hot_color, (1.0 - progress) * 0.90), 2.0)
		draw_set_transform(Vector2.ZERO)


func _draw_embers() -> void:
	for i in _embers.size():
		var point := _embers[i]
		var flicker := 0.5 + 0.5 * sin(_age * (3.5 + float(i % 4)) + 2.1 * i)
		var width := 1.0 + float(i % 3)
		draw_rect(Rect2(point, Vector2(width + 1.0, 2.0)), Color(_glow_color, 0.21))
		draw_rect(Rect2(point, Vector2(width, 1.0)), Color(_ember_color, 0.30 + 0.34 * flicker))
		if i % 6 == 0:
			var lift := fposmod(_age * 0.9 + float(i) * 0.16, 1.0)
			var spark := (point + Vector2(lift * 3.0, -2.0 - lift * 11.0)).round()
			draw_rect(Rect2(spark, Vector2.ONE), Color(_hot_color, sin(lift * PI) * 0.70))


func _draw_smoke() -> void:
	for i in range(0, _flame_origins.size(), 2):
		var phase := fposmod(_age + i * 0.54, 2.1)
		if phase >= 1.35:
			continue
		var lift := phase / 1.35
		var drift := float(i % 5 - 2) * lift * 2.4
		var point := (_flame_origins[i] + Vector2(drift, -4.0 - lift * 19.0)).round()
		var opacity := sin(lift * PI) * 0.24
		var radius := 1.8 + lift * 3.4
		draw_circle(point + Vector2(0.0, -1.0), radius, Color(SMOKE_COLOR, opacity * 0.70))
		draw_circle(point + Vector2(1.1, 0.0), radius * 0.62, Color(SMOKE_COLOR, opacity))
