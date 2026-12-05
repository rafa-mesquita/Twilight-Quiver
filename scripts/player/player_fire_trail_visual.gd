extends Node2D

const TRAIL_SHADER := preload("res://shaders/player_fire_trail.gdshader")
const LIFETIME: float = preload("res://scripts/player/player_fire_trail.gd").LIFETIME
const SAMPLE_SPACING := 4.0
const STROKE_TIP := 2.5
const SMOKE_COLOR := Color("b0a5a1")

var _player: CharacterBody2D
var _previous_position := Vector2.ZERO
var _previous_motion := Vector2.ZERO
var _clock := 0.0
var _positions := PackedVector2Array()
var _births := PackedFloat32Array()
var _strokes := PackedInt32Array()
var _stroke := 0
var _sequence := 0
var _capture: BackBufferCopy
var _heat: MeshInstance2D
var _ground: MeshInstance2D


func follow(player: CharacterBody2D) -> void:
	_player = player
	_previous_position = player.global_position


func _ready() -> void:
	# Reconstrói a faixa depois que o jogador registra o movimento do frame.
	process_physics_priority = 100
	z_index = -1
	_capture = BackBufferCopy.new()
	_capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_capture.show_behind_parent = true
	_capture.hide()
	add_child(_capture)
	_heat = _add_layer(&"HeatHaze", true)
	_ground = _add_layer(&"ScorchedGround", false)


func _add_layer(layer_name: StringName, is_heat: bool) -> MeshInstance2D:
	var layer := MeshInstance2D.new()
	var material := ShaderMaterial.new()
	material.shader = TRAIL_SHADER
	material.set_shader_parameter(&"heat_layer", is_heat)
	layer.name = layer_name
	layer.material = material
	layer.show_behind_parent = true
	add_child(layer)
	return layer


func _physics_process(delta: float) -> void:
	_clock += delta
	if _positions.is_empty():
		if not is_instance_valid(_player):
			queue_free()
		return
	while not _births.is_empty() and _births[0] + LIFETIME <= _clock:
		_positions.remove_at(0)
		_births.remove_at(0)
		_strokes.remove_at(0)
	var mesh := _build_mesh()
	_capture.visible = mesh != null
	_heat.mesh = mesh
	_ground.mesh = mesh
	queue_redraw()


func sample_step(step_start: Vector2, step_end: Vector2) -> void:
	# As posições antes e depois do move_and_slide distinguem avanço e teleporte.
	var jumped := _previous_position.distance_squared_to(step_start) > 0.01
	_previous_position = step_end
	var motion := step_end - step_start
	var step := motion.length()
	if not _player._fire_player_trail_active() or step < 0.01:
		_previous_motion = Vector2.ZERO
		return
	var direction := motion / step
	var reverses := _previous_motion.normalized().dot(direction) < -0.85
	if _previous_motion.is_zero_approx() or jumped or reverses or _positions.is_empty():
		_stroke += 1
		# As duas pontas fazem um passo curto aparecer como uma brasa no chão.
		_append(to_local(step_start - direction * STROKE_TIP))
		_append(to_local(step_start))
		_append(to_local(step_start + direction * minf(step, STROKE_TIP)))
	var local_now := to_local(step_end)
	if _positions[-1].distance_to(local_now) >= SAMPLE_SPACING:
		_append(local_now)
	_previous_motion = motion


func _append(sample_position: Vector2) -> void:
	_positions.append(sample_position)
	_births.append(_clock)
	_strokes.append(_stroke)
	_sequence += 1


func _build_mesh() -> ArrayMesh:
	if _positions.size() < 2:
		return null
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for index in _positions.size():
		var sample := _positions[index]
		var has_before := index > 0 and _strokes[index] == _strokes[index - 1]
		var has_after := index + 1 < _positions.size() and _strokes[index] == _strokes[index + 1]
		var before := _positions[index - 1] if has_before else sample
		var after := _positions[index + 1] if has_after else sample
		var normal := (after - before).normalized().orthogonal()
		var age := (_clock - _births[index]) / LIFETIME
		var cap := 1.0 if has_before and has_after else 0.05
		var seed := _sequence - _positions.size() + index
		var width := lerpf(8.8, 6.1, absf(normal.y)) * (0.94 + 0.12 * sin(float(seed) * 0.61))
		# O shader usa a cor de vértice para suavizar as pontas e alargar o calor.
		var attributes := Color(cap, normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5)
		vertices.append(sample - normal * width)
		vertices.append(sample + normal * width)
		uv.append(Vector2(0.0, age))
		uv.append(Vector2(1.0, age))
		colors.append(attributes)
		colors.append(attributes)
		if has_before:
			var offset := index * 2
			indices.append_array([offset - 2, offset - 1, offset, offset, offset - 1, offset + 1])
	if indices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


func _draw() -> void:
	for index in _positions.size():
		var seed := _sequence - _positions.size() + index
		if seed % 5 != 1:
			continue
		var rise := (_clock - _births[index] - 0.15) / 1.10
		if rise <= 0.0 or rise >= 1.0:
			continue
		var drift := 2.0 if seed % 2 == 0 else -2.0
		var center := (_positions[index] + Vector2(rise * drift, -2.0 - rise * 13.0)).round()
		var opacity := sin(rise * PI) * 0.29
		var radius := 1.5 + rise * 2.6
		draw_circle(center, radius, Color(SMOKE_COLOR, opacity * 0.60))
		draw_circle(center + Vector2(1, -1), radius * 0.65, Color(SMOKE_COLOR, opacity))
