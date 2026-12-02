class_name ProjectedShadow
extends Node2D

# Sombra projetada de um prop/estrutura: cópia preta dos sprites diretos do pai,
# desenhada atrás dele (show_behind_parent), achatada (scale.y) e inclinada (skew)
# a partir do pé. O DayCycle chama apply() com o estado do dia. Props espelhados
# (scale.x = -1) têm a inclinação compensada pra todas as sombras irem pro mesmo
# lado. Sprites animados: a cópia segue o quadro/animação do original.

const SHADER: Shader = preload("res://shaders/projected_shadow.gdshader")
const NODE_NAME: StringName = &"ProjectedShadow"

var length_mult: float = 1.0
var _pairs: Array = []  # [original, cópia]
var _height: float = 40.0
var _mat: ShaderMaterial


static func attach_to(prop: Node2D, mult: float = 1.0) -> ProjectedShadow:
	var existing := prop.get_node_or_null(NodePath(String(NODE_NAME))) as ProjectedShadow
	if existing != null:
		return existing
	var sprites: Array = []
	for c in prop.get_children():
		if c is Sprite2D or c is AnimatedSprite2D:
			sprites.append(c)
	if sprites.is_empty():
		return null
	var s := ProjectedShadow.new()
	s.name = NODE_NAME
	s.length_mult = mult
	s.show_behind_parent = true
	s._build(sprites)
	prop.add_child(s)
	prop.move_child(s, 0)
	return s


func _build(sprites: Array) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_height = 0.0
	for src in sprites:
		var copy: Node2D = (src as Node2D).duplicate(0)
		copy.modulate = Color(0, 0, 0, 1)
		copy.self_modulate = Color(1, 1, 1, 1)
		copy.material = _mat
		for child in copy.get_children():
			child.queue_free()
		add_child(copy)
		_pairs.append([src, copy])
		_height = maxf(_height, _sprite_height(src))
	if _height <= 0.0:
		_height = 40.0


func apply(state: Dictionary, lights: PackedVector2Array) -> void:
	var parent := get_parent() as Node2D
	var mirror: float = 1.0
	if parent != null and parent.is_inside_tree():
		mirror = signf(parent.get_global_transform().determinant())
		if mirror == 0.0:
			mirror = 1.0
	var length: float = float(state["len"]) * length_mult
	scale = Vector2(1.0, length)
	skew = float(state["skew"]) * mirror
	modulate = Color(1, 1, 1, float(state["alpha"]))
	_mat.set_shader_parameter("lights", lights)
	_mat.set_shader_parameter("light_count", mini(lights.size(), 16))
	_mat.set_shader_parameter("strength", clampf(float(state["lamp"]) / 1.4, 0.0, 1.0))
	_mat.set_shader_parameter("base_pos", global_position if is_inside_tree() else position)
	_mat.set_shader_parameter("max_len", _height * length / maxf(cos(absf(float(state["skew"]))), 0.2))


func _process(_delta: float) -> void:
	for pair in _pairs:
		var src: Node = pair[0]
		var copy: Node = pair[1]
		if not is_instance_valid(src):
			continue
		if src is AnimatedSprite2D:
			var a := src as AnimatedSprite2D
			var c := copy as AnimatedSprite2D
			if c.animation != a.animation:
				c.animation = a.animation
			c.frame = a.frame
			c.flip_h = a.flip_h
			c.visible = a.visible
		elif src is Sprite2D:
			if (copy as Sprite2D).texture != (src as Sprite2D).texture:
				(copy as Sprite2D).texture = (src as Sprite2D).texture
			(copy as Sprite2D).flip_h = (src as Sprite2D).flip_h
			(copy as Sprite2D).frame = (src as Sprite2D).frame
			(copy as Sprite2D).visible = (src as Sprite2D).visible


func _sprite_height(s: Node) -> float:
	if s is Sprite2D:
		return (s as Sprite2D).get_rect().size.y * absf((s as Sprite2D).scale.y)
	var a := s as AnimatedSprite2D
	if a.sprite_frames == null or not a.sprite_frames.has_animation(a.animation):
		return 40.0
	var tex: Texture2D = a.sprite_frames.get_frame_texture(a.animation, 0)
	return (float(tex.get_height()) if tex != null else 40.0) * absf(a.scale.y)
