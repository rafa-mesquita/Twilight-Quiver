class_name BreakableTree
extends BreakableProp

# Árvore quebrável (lógica de tiros/quebra/renascer em BreakableProp). Cada tiro
# treme a árvore e solta folhas; ao quebrar, a copa tomba e some numa explosão
# de folhas e o tronco vira toco (animação "broken" do Trunk, mesmo
# enquadramento). No próximo round a copa brota de volta do tronco.
# Também embaralha o frame inicial do idle pra floresta não balançar em sincronia.

const BREAK_SOUND: AudioStream = preload("res://audios/effects/arvore quebrando.mp3")

@export var leaf_color: Color = Color("5c3851")
@export var leaf_color_dark: Color = Color("45283c")

var _trunk: AnimatedSprite2D
var _canopy: AnimatedSprite2D
var _canopy_base_pos: Vector2


func _ready() -> void:
	if break_sound == null:
		break_sound = BREAK_SOUND
	super._ready()
	_trunk = get_node_or_null("Trunk") as AnimatedSprite2D
	_canopy = get_node_or_null("Canopy") as AnimatedSprite2D
	var f: int = randi_range(0, 3)
	if _trunk != null:
		_trunk.frame = f
	if _canopy != null:
		_canopy.frame = f
		_canopy_base_pos = _canopy.position


func _play_hit_feedback() -> void:
	_hit_shake(_canopy, _canopy_base_pos.x, [_canopy, _trunk])
	_spawn_leaves(randi_range(3, 5), Vector2(0, -26), Vector2(14, 10), 20.0)


func _on_break() -> void:
	if _trunk != null:
		_trunk.play(&"broken")
		_squash(_trunk)
	_spawn_leaves(10, Vector2(0, -34), Vector2(18, 16), 35.0)
	for i in 3:
		_spawn_dust(Vector2(randf_range(-10.0, 10.0), randf_range(-4.0, 2.0)), randf_range(0.4, 0.55))
	if _canopy == null:
		return
	_canopy.position = _canopy_base_pos
	_canopy.modulate = Color.WHITE
	_fall(_canopy, func(side: float) -> void:
		_canopy.visible = false
		var land := Vector2(side * 30.0, -6.0)
		_spawn_leaves(22, land, Vector2(18, 6), 45.0)
		for i in 3:
			_spawn_dust(land + Vector2(randf_range(-14.0, 14.0), randf_range(-4.0, 3.0)), randf_range(0.5, 0.7))
	)


func _on_regrow() -> void:
	if _trunk != null:
		_trunk.play(&"idle")
		_trunk.position = Vector2.ZERO
		_grow(_trunk, Vector2(1.1, 0.7), REGROW_TIME * 0.6)
	if _canopy != null:
		_canopy.position = _canopy_base_pos
		_grow(_canopy, Vector2(0.3, 0.1))
	_spawn_leaves(8, Vector2(0, -24), Vector2(12, 8), 30.0)
	for i in 2:
		_spawn_dust(Vector2(randf_range(-8.0, 8.0), randf_range(-3.0, 2.0)), randf_range(0.35, 0.45))


func _spawn_leaves(count: int, center: Vector2, extents: Vector2, speed: float) -> void:
	_spawn_bits(count, center, extents, speed, leaf_color_dark, leaf_color)
