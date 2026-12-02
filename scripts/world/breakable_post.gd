class_name BreakablePost
extends BreakableProp

# Poste quebrável (lógica de tiros/quebra/renascer em BreakableProp). Cada tiro
# pisca o poste, treme, solta lascas e a lâmpada falha. Ao quebrar: a luz
# apaga com faíscas, a parte de cima (com a travessa e a lâmpada) tomba e some
# em cacos/lascas no chão, e sobra a base quebrada (poste quebrado.png, mesmo
# enquadramento). No próximo round o poste brota de volta e a luz reacende.

const BREAK_SOUND: AudioStream = preload("res://audios/effects/poste quebrando.mp3")
# Linha do poste.png onde ele parte (acima disso tomba; abaixo fica a base).
const CUT_ROW: int = 47
# Centro do poste no poste.png (colunas 7-12) → x local -6.
const POST_X: float = -6.0
const WOOD_DARK := Color("3e1d17")
const WOOD := Color("4b1f17")
const GLASS := Color("e2cbbb")
const GLASS_LIT := Color("fff2c0")

@export var broken_texture: Texture2D

var _sprite: Sprite2D
var _lamp: PointLight2D
var _whole_texture: Texture2D
var _lamp_tween: Tween


func _ready() -> void:
	if break_sound == null:
		break_sound = BREAK_SOUND
	super._ready()
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	_lamp = get_node_or_null("LampLight") as PointLight2D
	if _sprite != null:
		_whole_texture = _sprite.texture


func _lamp_local() -> Vector2:
	return _lamp.position if _lamp != null else Vector2(2, -46)


func _play_hit_feedback() -> void:
	_hit_shake(_sprite, 0.0, [_sprite])
	_spawn_bits(randi_range(2, 4), Vector2(POST_X, -22), Vector2(3, 12), 22.0, WOOD_DARK, WOOD, 0.8)
	_flicker_lamp(false)


func _on_break() -> void:
	_flicker_lamp(true)
	_spawn_bits(8, _lamp_local(), Vector2(3, 3), 40.0, GLASS_LIT, Color(1, 0.8, 0.4), 0.6)
	if _sprite == null:
		return
	# Parte de cima: cópia do topo do poste inteiro, pivô no ponto da quebra.
	var top := Sprite2D.new()
	top.name = "FallingTop"
	top.texture = _whole_texture
	top.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.centered = false
	top.region_enabled = true
	top.region_rect = Rect2(0, 0, 32, CUT_ROW)
	top.position = Vector2(POST_X, -64.0 + CUT_ROW)
	top.offset = Vector2(-16.0 - POST_X, -float(CUT_ROW))
	add_child(top)
	_sprite.texture = broken_texture
	_squash(_sprite)
	for i in 2:
		_spawn_dust(Vector2(POST_X + randf_range(-5.0, 5.0), randf_range(-3.0, 2.0)), randf_range(0.35, 0.45))
	_fall(top, func(side: float) -> void:
		var land := Vector2(POST_X + side * 26.0, -5.0)
		top.queue_free()
		_spawn_bits(10, land, Vector2(14, 4), 35.0, WOOD_DARK, WOOD)
		_spawn_bits(8, land + Vector2(side * 8.0, 0), Vector2(6, 3), 30.0, GLASS, GLASS_LIT, 0.9)
		for i in 3:
			_spawn_dust(land + Vector2(randf_range(-12.0, 12.0), randf_range(-3.0, 3.0)), randf_range(0.45, 0.6))
	)


func _on_regrow() -> void:
	var top := get_node_or_null("FallingTop")
	if top != null:
		top.queue_free()
	if _sprite != null:
		_sprite.texture = _whole_texture
		_sprite.position = Vector2.ZERO
		_grow(_sprite, Vector2(1.2, 0.1))
	# Luz reacende quando o poste termina de subir.
	if _lamp_tween != null and _lamp_tween.is_valid():
		_lamp_tween.kill()
	if _lamp != null:
		_lamp.visible = false
		_lamp_tween = create_tween()
		_lamp_tween.tween_interval(REGROW_TIME * 0.8)
		_lamp_tween.tween_callback(func() -> void: _lamp.visible = true)
	for i in 2:
		_spawn_dust(Vector2(POST_X + randf_range(-6.0, 6.0), randf_range(-3.0, 2.0)), randf_range(0.35, 0.45))


# Lâmpada falhando: apaga/acende rápido. dying = falha e fica apagada.
func _flicker_lamp(dying: bool) -> void:
	if _lamp == null:
		return
	if _lamp_tween != null and _lamp_tween.is_valid():
		_lamp_tween.kill()
	_lamp_tween = create_tween()
	var steps := [false, true, false, true, false] if dying else [false, true]
	for on in steps:
		_lamp_tween.tween_callback(func() -> void: _lamp.visible = on)
		_lamp_tween.tween_interval(0.05)
	if not dying:
		_lamp_tween.tween_callback(func() -> void: _lamp.visible = not is_broken)
