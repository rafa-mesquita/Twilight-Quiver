class_name ChainVfx
extends Object

# Helpers compartilhados do visual/áudio da Cadeia de Raios. Usados tanto pelo
# proc de cadeia da flecha (arrow.gd) quanto pelo raio automático do L2 da Cadeia
# (player.gd). Centraliza o desenho da faísca e o som (com throttle global) pra
# não duplicar entre os dois.

const CHAIN_SOUND: AudioStream = preload("res://audios/upgrades/cadeia de raios/Cadeia de raios effect_02.mp3")
const CHAIN_SOUND_THROTTLE_MS: int = 80
const CHAIN_SOUND_VOLUME_DB: float = -10.0

# Throttle global do som — várias faíscas juntas (multi-arrow, ou proc + auto-bolt)
# tocam só uma vez por janela.
static var _last_chain_sound_msec: int = -1000


# Desenha a faísca elétrica (zig-zag amarelo) entre dois pontos no mundo. `world`
# é o nó pai (tipicamente o grupo "world" ou a cena atual).
static func spark_between(world: Node, from: Vector2, to: Vector2) -> void:
	if world == null:
		return
	var dir: Vector2 = to - from
	if dir.length() < 0.01:
		return
	var perp: Vector2 = Vector2(-dir.y, dir.x).normalized()
	var line := Line2D.new()
	line.width = 2.5
	# Amarelo elétrico saturado (R/G altos, B baixo) — modulate > 1 pra brilho extra.
	line.default_color = Color(2.2, 1.9, 0.4, 1.0)
	line.z_index = 10
	# Zigue-zague: 7 segmentos com offset perpendicular randômico nos pontos do meio.
	var segments: int = 7
	for i in segments + 1:
		var t: float = float(i) / float(segments)
		var p: Vector2 = from.lerp(to, t)
		if i > 0 and i < segments:
			p += perp * randf_range(-7.0, 7.0)
		line.add_point(p)
	world.add_child(line)
	line.global_position = Vector2.ZERO  # add_point usa coords absolutas
	var tw := line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.18)
	tw.tween_callback(line.queue_free)


# Estática amarela no corpo de quem levou o raio (1º alvo da flecha da Cadeia):
# 3 arcos curtos em zigue-zague que piscam em volta do corpo (redesenha a cada
# STATIC_STEP) + faíscas de 1px soltas, e some. Fica como filho do alvo pra
# acompanhar ele andando/sendo empurrado. Pixel art: linha de 1px, sem contorno.
const STATIC_COLOR: Color = Color(1.0, 0.89, 0.42, 1.0)
const STATIC_CORE: Color = Color(1.0, 0.97, 0.78, 1.0)
const STATIC_FLICKERS: int = 4
const STATIC_STEP: float = 0.07
const STATIC_FADE: float = 0.12
const STATIC_NODE_NAME: StringName = &"ChainStatic"


static func static_on(target: Node) -> void:
	if target == null or not is_instance_valid(target) or not (target is Node2D):
		return
	if not (target as Node2D).is_inside_tree():
		return
	# Já tem estática rolando nesse alvo (multi-arrow acertando junto): reinicia
	# a que existe em vez de empilhar.
	var old: Node = target.get_node_or_null(NodePath(String(STATIC_NODE_NAME)))
	if old != null:
		old.name = &"ChainStaticOld"
		old.queue_free()
	var body: Rect2 = body_rect(target as Node2D)
	var holder := Node2D.new()
	holder.name = STATIC_NODE_NAME
	holder.position = body.get_center()
	target.add_child(holder)
	var half: Vector2 = body.size * 0.5
	var tw := holder.create_tween()
	for k in STATIC_FLICKERS:
		tw.tween_callback(func() -> void: _crackle(holder, half))
		tw.tween_interval(STATIC_STEP)
	tw.tween_property(holder, "modulate:a", 0.0, STATIC_FADE)
	tw.tween_callback(holder.queue_free)


# Retângulo do corpo do alvo em coords locais (centro + tamanho do sprite). Sem
# sprite reconhecível, usa um corpo 14x16 apoiado na origem (pés).
static func body_rect(target: Node2D) -> Rect2:
	for path in ["AnimatedSprite2D", "Sprite2D", "Sprite"]:
		var s: Node = target.get_node_or_null(NodePath(path))
		if s is AnimatedSprite2D:
			var a: AnimatedSprite2D = s
			if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation):
				var tex: Texture2D = a.sprite_frames.get_frame_texture(a.animation, a.frame)
				if tex != null:
					var sz: Vector2 = tex.get_size() * a.scale.abs()
					var c: Vector2 = a.position + a.offset * a.scale
					if not a.centered:
						c += sz * 0.5
					return Rect2(c - sz * 0.25, sz * 0.5)
		elif s is Sprite2D:
			var sp: Sprite2D = s
			var r: Rect2 = sp.get_rect()
			var sz2: Vector2 = r.size * sp.scale.abs()
			var c2: Vector2 = sp.position + (r.position + r.size * 0.5) * sp.scale
			return Rect2(c2 - sz2 * 0.25, sz2 * 0.5)
	return Rect2(Vector2(-7, -16), Vector2(14, 16))


static func _crackle(holder: Node2D, half: Vector2) -> void:
	if not is_instance_valid(holder):
		return
	for c in holder.get_children():
		c.queue_free()
	# Arcos tangentes à elipse do corpo, em ângulos espalhados (1 por terço).
	var rx: float = maxf(half.x + 2.0, 5.0)
	var ry: float = maxf(half.y + 2.0, 6.0)
	var base: float = randf() * TAU
	for i in 3:
		var ang: float = base + float(i) * TAU / 3.0 + randf_range(-0.4, 0.4)
		var line := Line2D.new()
		line.width = 1.0
		line.default_color = STATIC_CORE if i == 0 else STATIC_COLOR
		line.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var steps: int = 4
		for j in steps:
			var a: float = ang + float(j) * 0.28
			var rad: float = 1.0 + (0.18 if j % 2 == 0 else -0.12)
			var p := Vector2(cos(a) * rx * rad, sin(a) * ry * rad)
			line.add_point(p.round() + Vector2(0.5, 0.5))
		holder.add_child(line)
	# Faíscas de 1px um pouco pra fora do corpo.
	for i in 2:
		var a2: float = randf() * TAU
		var dot := ColorRect.new()
		dot.color = STATIC_CORE
		dot.size = Vector2.ONE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.position = Vector2(cos(a2) * (rx + 3.0), sin(a2) * (ry + 3.0)).round()
		holder.add_child(dot)


# Toca o som da cadeia em `pos` (espacializado), com throttle global.
static func play_chain_sound(world: Node, pos: Vector2) -> void:
	if world == null:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_chain_sound_msec < CHAIN_SOUND_THROTTLE_MS:
		return
	_last_chain_sound_msec = now
	var p := AudioStreamPlayer2D.new()
	p.bus = &"SFX"
	p.stream = CHAIN_SOUND
	p.volume_db = CHAIN_SOUND_VOLUME_DB
	world.add_child(p)
	p.global_position = pos
	p.play()
	var ref: AudioStreamPlayer2D = p
	world.get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if is_instance_valid(ref):
			ref.queue_free()
	)
