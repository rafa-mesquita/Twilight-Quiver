extends Node2D

# Uma nuvenzinha do miasma do Totem Pantanoso (só visual — o dano é do totem).
# Mesma arte da fumaça da Duskrose, recolorida em verde e mais transparente.
# Aparece em FADE_IN, fica `lifetime` segundos e some em FADE_OUT.

@export var lifetime: float = 3.0
@export var max_alpha: float = 0.3

const FADE_IN: float = 0.35
const FADE_OUT: float = 0.5

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	# Nuvens vizinhas não ficam sincronizadas nem iguais.
	sprite.frame = randi() % sprite.sprite_frames.get_frame_count(&"default")
	sprite.flip_h = randf() < 0.5
	sprite.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(sprite, "modulate:a", max_alpha, FADE_IN)
	t.tween_interval(maxf(lifetime - FADE_IN, 0.0))
	t.tween_property(sprite, "modulate:a", 0.0, FADE_OUT)
	t.tween_callback(queue_free)
