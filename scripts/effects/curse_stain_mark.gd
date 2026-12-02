class_name CurseStainMark
extends IceFrostMark

# Marca do Disparo Profano (flecha de maldição) cravado num objeto: mancha roxa
# no desenho do objeto (mesmo shader/máscara do gelo, cores de maldição) + um
# fiapo contínuo de fumaça roxa subindo do ponto da flecha enquanto ela fica
# cravada. Some junto com a flecha; entra no mesmo limite de 4 marcas.

const CURSE_EDGE := Color(0.33, 0.09, 0.5)
const CURSE_CORE := Color(0.78, 0.5, 1.0)
const SMOKE_A := Color(0.62, 0.3, 0.9, 0.6)
const SMOKE_B := Color(0.32, 0.1, 0.5, 0.0)


static func attach(surface: Node, at: Vector2, arrow: Node2D) -> CurseStainMark:
	return _attach_mark(CurseStainMark.new(), surface, at, arrow) as CurseStainMark


func _configure_material(m: ShaderMaterial) -> void:
	m.set_shader_parameter("frost_color", CURSE_EDGE)
	m.set_shader_parameter("core_color", CURSE_CORE)
	m.set_shader_parameter("strength", 0.85)


func _spawn_impact_fx() -> void:
	var p := CPUParticles2D.new()
	p.amount = 9
	p.lifetime = 2.2
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 2.0
	p.direction = Vector2(0, -1)
	p.spread = 18.0
	p.initial_velocity_min = 9.0
	p.initial_velocity_max = 16.0
	p.gravity = Vector2(1.5, -3.0)
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	var grad := Gradient.new()
	grad.set_color(0, SMOKE_A)
	grad.set_color(1, SMOKE_B)
	p.color_ramp = grad
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(p)
	p.global_position = impact
	p.global_scale = Vector2.ONE
	p.emitting = true
