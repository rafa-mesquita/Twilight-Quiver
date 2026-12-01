extends Node2D

# Círculo discreto no chão mostrando a área de efeito de uma estrutura
# (Estandarte, Fonte). Desenha atrás do sprite do pai (show_behind_parent).
# Some junto com o escombro (o pai chama set_active).

@export var radius: float = 70.0
@export var color: Color = Color(1, 1, 1, 0.35)


func _ready() -> void:
	show_behind_parent = true
	queue_redraw()


func set_radius(r: float) -> void:
	radius = r
	queue_redraw()


func set_active(active: bool) -> void:
	visible = active


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, color.a * 0.18))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, color, 1.5)
