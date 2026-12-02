class_name IceFrostMark
extends Node2D

# Mancha de gelo da flecha de gelo cravada num objeto do mapa. Fica como último
# filho do objeto, com uma cópia de cada sprite direto dele (mesma ideia da
# ProjectedShadow) usando um shader de máscara radial: gelo forte no ponto de
# impacto, sumindo pra fora, só dentro do desenho do objeto. As cópias seguem o
# original (quadro, animação, transform, visibilidade, alfa) — se a copa cai ao
# quebrar, o gelo dela cai junto. Some junto com a flecha (segue o fade dela).

const SHADER: Shader = preload("res://shaders/ice_frost_mark.gdshader")
const GROUP: StringName = &"ice_frost_mark"
const MAX_PER_PROP: int = 4
const RADIUS: float = 14.0
const CRYSTAL_A := Color("f2fbff")
const CRYSTAL_B := Color("9fdcff")

var impact: Vector2 = Vector2.ZERO
var _arrow: Node2D
var _pairs: Array = []  # [original, cópia]
var _mat: ShaderMaterial


static func attach(surface: Node, at: Vector2, arrow: Node2D) -> IceFrostMark:
	return _attach_mark(IceFrostMark.new(), surface, at, arrow)


# Base comum (gelo e fogo): acha o objeto, aplica o limite de marcas (somando
# todos os tipos) e monta a marca recebida.
static func _attach_mark(mark: IceFrostMark, surface: Node, at: Vector2, arrow: Node2D) -> IceFrostMark:
	var prop: Node2D = _find_prop(surface)
	if prop == null:
		mark.free()
		return null
	# Limite por objeto: a mais antiga sai.
	var existing: Array = []
	for c in prop.get_children():
		if c.is_in_group(GROUP) and not c.is_queued_for_deletion():
			existing.append(c)
	while existing.size() >= MAX_PER_PROP:
		(existing.pop_front() as Node).queue_free()
	mark.impact = at
	mark._arrow = arrow
	mark._build(_direct_sprites(prop))
	prop.add_child(mark)
	mark._spawn_impact_fx()
	return mark


# Sobe até 3 pais a partir do corpo atingido até achar o nó com os sprites.
static func _find_prop(surface: Node) -> Node2D:
	var n: Node = surface
	for i in 4:
		if n == null:
			return null
		# Nunca sobe até o container do mundo/cena: lá tem sprites soltos (efeitos,
		# inimigos) que não são o objeto atingido.
		if n.is_in_group("world") or n == n.get_tree().current_scene or n is Window:
			return null
		if n is Node2D and not _direct_sprites(n).is_empty():
			return n as Node2D
		n = n.get_parent()
	return null


static func _direct_sprites(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Sprite2D or c is AnimatedSprite2D:
			out.append(c)
	return out


func _build(sprites: Array) -> void:
	add_to_group(GROUP)
	_mat = ShaderMaterial.new()
	_mat.shader = _get_shader()
	_mat.set_shader_parameter("impact", impact)
	_mat.set_shader_parameter("radius", RADIUS)
	_configure_material(_mat)
	for src in sprites:
		var copy: Node2D = (src as Node2D).duplicate(0)
		copy.modulate = Color.WHITE
		copy.self_modulate = Color.WHITE
		copy.material = _mat
		copy.light_mask = (src as CanvasItem).light_mask
		for child in copy.get_children():
			child.queue_free()
		add_child(copy)
		_pairs.append([src, copy])
	_sync()


func _process(_delta: float) -> void:
	if not is_instance_valid(_arrow) or _arrow.is_queued_for_deletion():
		queue_free()
		return
	modulate.a = _arrow.modulate.a
	_sync()


func _sync() -> void:
	for pair in _pairs:
		var src: CanvasItem = pair[0]
		var copy: CanvasItem = pair[1]
		if not is_instance_valid(src):
			copy.visible = false
			continue
		copy.visible = src.visible
		(copy as Node2D).transform = (src as Node2D).transform
		copy.self_modulate.a = src.modulate.a * src.self_modulate.a
		if src is AnimatedSprite2D:
			var a := src as AnimatedSprite2D
			var b := copy as AnimatedSprite2D
			if b.animation != a.animation:
				b.animation = a.animation
			b.frame = a.frame
			b.flip_h = a.flip_h
			b.offset = a.offset
			b.pause()
		elif src is Sprite2D:
			var s := src as Sprite2D
			var d := copy as Sprite2D
			if d.texture != s.texture:
				d.texture = s.texture
			d.frame = s.frame
			d.flip_h = s.flip_h
			d.offset = s.offset
			d.region_enabled = s.region_enabled
			d.region_rect = s.region_rect


func _get_shader() -> Shader:
	return SHADER


# Gancho pras variantes mudarem cores/uniforms do material.
func _configure_material(_m: ShaderMaterial) -> void:
	pass


# Cristaizinhos brilhando no ponto de impacto ao cravar.
func _spawn_impact_fx() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = randi_range(3, 5)
	p.lifetime = 0.55
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 12.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var grad := Gradient.new()
	grad.set_color(0, CRYSTAL_A)
	grad.set_color(1, Color(CRYSTAL_B, 0.0))
	p.color_ramp = grad
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(p)
	p.global_position = impact
	p.global_scale = Vector2.ONE
	p.emitting = true
	p.finished.connect(p.queue_free)
