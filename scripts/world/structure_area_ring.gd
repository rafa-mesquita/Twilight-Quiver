extends Node2D

# Círculo discreto no chão mostrando a área de efeito de uma estrutura
# (Estandarte, Fonte). É uma marca de chão: fica no z -1 (mesmo do Ground, mas
# desenhado depois dele por estar em Entities), então passa por trás de árvores,
# outras estruturas e personagens (z 0). Some junto com o escombro (o pai chama
# set_active). pulse() solta uma onda que sai do centro até a borda (a Fonte usa
# quando cura, pra mostrar o momento da cura).

@export var radius: float = 70.0
@export var color: Color = Color(1, 1, 1, 0.35)

# Traçado mais apagado que o `color` base (o preenchimento já é bem leve).
const ARC_ALPHA_FACTOR: float = 0.6
const PULSE_DURATION: float = 0.45

# 0..1 enquanto a onda do pulse() corre; -1 = parada.
var _pulse_t: float = -1.0


func _ready() -> void:
	show_behind_parent = true
	z_index = -1
	set_process(false)
	queue_redraw()


func set_radius(r: float) -> void:
	radius = r
	queue_redraw()


func set_active(active: bool) -> void:
	visible = active


func pulse() -> void:
	_pulse_t = 0.0
	set_process(true)
	queue_redraw()


func is_pulsing() -> bool:
	return _pulse_t >= 0.0


func _process(delta: float) -> void:
	_pulse_t += delta / PULSE_DURATION
	if _pulse_t >= 1.0:
		_pulse_t = -1.0
		set_process(false)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, color.a * 0.18))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(color.r, color.g, color.b, color.a * ARC_ALPHA_FACTOR), 1.5)
	if _pulse_t >= 0.0:
		# Onda: cresce do centro até a borda e some no caminho; o círculo inteiro
		# acende de leve junto.
		var fade: float = 1.0 - _pulse_t
		draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, color.a * 0.25 * fade))
		draw_arc(Vector2.ZERO, maxf(radius * _pulse_t, 1.0), 0.0, TAU, 64, Color(color.r, color.g, color.b, minf(color.a * 2.0, 1.0) * fade), 2.0)
