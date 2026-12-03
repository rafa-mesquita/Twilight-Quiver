extends AnimatedSprite2D

# Escudo da Fonte de Cura (nv2+): mesmo sprite/anim do Escudo de Água (L3 da Maré),
# recolorido pra verde (assets/effects/fountain/fountain_shield.png, gerado trocando
# as 2 cores azuis do water_shield.png). Fica em volta do player enquanto o escudo
# existe; ao bloquear um golpe, `pop()` estoura (cresce + some).

const SHEET: Texture2D = preload("res://assets/effects/fountain/fountain_shield.png")


func _init() -> void:
	var sf := SpriteFrames.new()
	sf.set_animation_loop(&"default", true)
	sf.set_animation_speed(&"default", 2.5)
	for i in 2:
		var at := AtlasTexture.new()
		at.atlas = SHEET
		at.region = Rect2(i * 32, 0, 32, 32)
		sf.add_frame(&"default", at)
	sprite_frames = sf
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	modulate.a = 0.5


func _ready() -> void:
	play(&"default")


func pop() -> void:
	stop()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.6, 1.6), 0.18)
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(queue_free)


# Escudo expirou sem bloquear: só desaparece (sem estourar).
func fade_out() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)
