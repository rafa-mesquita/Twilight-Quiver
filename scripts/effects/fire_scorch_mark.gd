class_name FireScorchMark
extends IceFrostMark

# Marca da flecha de fogo cravada num objeto: brasa laranja no ponto da flecha
# que esfria (borda primeiro) até virar mancha de queimado. Reusa as cópias de
# sprite, o sync e o ciclo de vida da IceFrostMark (some junto com a flecha,
# entra no mesmo limite de 4 marcas por objeto). Faíscas ao cravar e um fiapo
# de fumaça enquanto está quente.

const FIRE_SHADER: Shader = preload("res://shaders/fire_scorch_mark.gdshader")
const COOL_TIME: float = 3.0
const SMOKE_STOP_HEAT: float = 0.35
const SPARK_A := Color("ffe39a")
const SPARK_B := Color("ff6a1f")
const SMOKE := Color(0.42, 0.40, 0.40, 0.45)

var heat: float = 1.0
var _age: float = 0.0
var _smoke: CPUParticles2D


static func attach(surface: Node, at: Vector2, arrow: Node2D) -> FireScorchMark:
	return _attach_mark(FireScorchMark.new(), surface, at, arrow) as FireScorchMark


func _get_shader() -> Shader:
	return FIRE_SHADER


func _process(delta: float) -> void:
	_age += delta
	heat = clampf(1.0 - _age / COOL_TIME, 0.0, 1.0)
	if _mat != null:
		_mat.set_shader_parameter("heat", heat)
	if _smoke != null and _smoke.emitting and heat < SMOKE_STOP_HEAT:
		_smoke.emitting = false
	super._process(delta)


func _spawn_impact_fx() -> void:
	_spawn_sparks()
	_spawn_smoke()


func _spawn_sparks() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = randi_range(4, 6)
	p.lifetime = 0.45
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 2.0
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 36.0
	p.gravity = Vector2(0, 60)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.5
	var grad := Gradient.new()
	grad.set_color(0, SPARK_A)
	grad.set_color(1, Color(SPARK_B, 0.0))
	p.color_ramp = grad
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(p)
	p.global_position = impact
	p.global_scale = Vector2.ONE
	p.emitting = true
	p.finished.connect(p.queue_free)


func _spawn_smoke() -> void:
	var p := CPUParticles2D.new()
	p.amount = 6
	p.lifetime = 1.3
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.5
	p.direction = Vector2(0, -1)
	p.spread = 12.0
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 14.0
	p.gravity = Vector2(2, -2)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var grad := Gradient.new()
	grad.set_color(0, SMOKE)
	grad.set_color(1, Color(SMOKE, 0.0))
	p.color_ramp = grad
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(p)
	p.global_position = impact
	p.global_scale = Vector2.ONE
	p.emitting = true
	_smoke = p
