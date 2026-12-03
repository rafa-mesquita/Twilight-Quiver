class_name ProjectedShadow
extends Node2D

# Sombra projetada de um prop/estrutura: cópia preta dos sprites diretos do pai,
# desenhada atrás dele (show_behind_parent), achatada (scale.y) e inclinada (skew)
# a partir do pé. O DayCycle chama apply() com o estado do dia. Props espelhados
# (scale.x = -1) têm a inclinação compensada pra todas as sombras irem pro mesmo
# lado. Sprites animados: a cópia segue o quadro/animação do original.

const SHADER: Shader = preload("res://shaders/projected_shadow.gdshader")
const NODE_NAME: StringName = &"ProjectedShadow"
# Cerca vertical (CercaCima/CercaCimaEnd): o sprite é a cerca vista de cima, então
# a altura dele é o COMPRIMENTO do trecho. Copiar o sprite dava um risco "/" por
# peça (e placa escura onde as peças se sobrepõem). Em vez disso o trecho inteiro
# ganha uma faixa: a linha da cerca deslocada pela altura real de uma cerca
# (≈ altura dos postes da cerca horizontal) na direção da luz.
const FENCE_HEIGHT: float = 18.0
const BAND_TIP_ALPHA: float = 0.45
# Recorte da grade (tirado do cerca-export.png / cerca-cima.png): uma estaca de 4px a
# cada 7px ao longo da cerca, com ponta; entre as estacas só as 2 travessas fazem
# sombra, o resto é vão onde a luz passa. Alturas em fração da altura da cerca.
const PICKET_PERIOD: float = 7.0
const PICKET_WIDTH: float = 4.0
const PICKET_TIP_START: float = 0.89
const RAILS: Array = [Vector2(0.21, 0.32), Vector2(0.68, 0.79)]

var length_mult: float = 1.0
var _pairs: Array = []  # [original, cópia]
var _height: float = 40.0
var _mat: ShaderMaterial
# Modo faixa (cerca vertical): linha da cerca de _band_top a _band_bottom (y local).
var _band: Polygon2D = null
var _band_top: float = 0.0
var _band_bottom: float = 0.0
var _band_d: Vector2 = Vector2.ZERO
# Peças da grade em (posição ao longo da cerca, fração da altura): estacas e pedaços
# de travessa nos vãos. Não se sobrepõem, então não escurece em dobro em lugar nenhum.
var _band_shapes: Array = []  # PackedVector2Array


## Sombra de um trecho contínuo de cerca vertical, presa na peça de cima. `top` e
## `bottom` são o começo e o fim da linha da cerca em y LOCAL da peça.
static func attach_band(prop: Node2D, top: float, bottom: float) -> ProjectedShadow:
	var existing := prop.get_node_or_null(NodePath(String(NODE_NAME))) as ProjectedShadow
	if existing != null:
		return existing
	var s := ProjectedShadow.new()
	s.name = NODE_NAME
	s.show_behind_parent = true
	s._band_top = top
	s._band_bottom = bottom
	s._mat = ShaderMaterial.new()
	s._mat.shader = SHADER
	s._band = Polygon2D.new()
	s._band.color = Color(0, 0, 0, 1)
	s._band.material = s._mat
	s._band_shapes = fence_grid_shapes(top, bottom)
	s.add_child(s._band)
	prop.add_child(s)
	prop.move_child(s, 0)
	return s


## Grade da cerca de `top` a `bottom` (ao longo da cerca): estacas inteiras (com
## ponta) e, em cada vão, só os pedaços das travessas. Cada ponto é
## (posição ao longo, fração da altura).
static func fence_grid_shapes(top: float, bottom: float) -> Array:
	var out: Array = []
	var gap_start: float = top
	var y: float = top
	while y < bottom:
		var y1: float = minf(y + PICKET_WIDTH, bottom)
		var mid: float = (y + y1) * 0.5
		out.append(PackedVector2Array([Vector2(y, 0.0), Vector2(y1, 0.0),
			Vector2(y1, PICKET_TIP_START), Vector2(mid, 1.0), Vector2(y, PICKET_TIP_START)]))
		if y > gap_start:
			_add_rails(out, gap_start, y)
		gap_start = y1
		y += PICKET_PERIOD
	if bottom > gap_start:
		_add_rails(out, gap_start, bottom)
	return out


static func _add_rails(out: Array, a: float, b: float) -> void:
	for r in RAILS:
		var rv: Vector2 = r
		out.append(PackedVector2Array([Vector2(a, rv.x), Vector2(b, rv.x),
			Vector2(b, rv.y), Vector2(a, rv.y)]))


## Contorno da faixa inteira (linha da cerca + deslocamento da sombra) em coordenadas
## globais; vazio fora do modo faixa.
func band_polygon_global() -> PackedVector2Array:
	var out := PackedVector2Array()
	if _band == null:
		return out
	var xf: Transform2D = _band.get_global_transform()
	for p in [Vector2(0, _band_top), Vector2(0, _band_bottom),
			Vector2(0, _band_bottom) + _band_d, Vector2(0, _band_top) + _band_d]:
		out.append(xf * p)
	return out


## Peças da grade já projetadas, em coordenadas globais (uma por estaca/travessa).
func band_shapes_global() -> Array:
	var out: Array = []
	if _band == null:
		return out
	var xf: Transform2D = _band.get_global_transform()
	for poly in _band.polygons:
		var g := PackedVector2Array()
		for i in poly:
			g.append(xf * _band.polygon[i])
		out.append(g)
	return out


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
	if _band != null:
		_apply_band(state, lights, length, mirror)
		return
	scale = Vector2(1.0, length)
	skew = float(state["skew"]) * mirror
	modulate = Color(1, 1, 1, float(state["alpha"]))
	_mat.set_shader_parameter("lights", lights)
	_mat.set_shader_parameter("light_count", mini(lights.size(), 16))
	_mat.set_shader_parameter("strength", clampf(float(state["lamp"]) / 1.4, 0.0, 1.0))
	_mat.set_shader_parameter("base_pos", global_position if is_inside_tree() else position)
	_mat.set_shader_parameter("max_len", _height * length / maxf(cos(absf(float(state["skew"]))), 0.2))


# Mesmo deslocamento da ponta que o skew/scale dá nos sprites: o eixo y vira
# (-sin(skew), cos(skew)) × len, então o topo (0, -h) cai em (h·len·sin, -h·len·cos).
func _apply_band(state: Dictionary, lights: PackedVector2Array, length: float, mirror: float) -> void:
	var sk: float = float(state["skew"]) * mirror
	var reach: float = FENCE_HEIGHT * length
	var d := Vector2(reach * sin(sk), -reach * cos(sk))
	_band_d = d
	# Cada ponto (ao longo, fração h) vira (0, ao longo) + d·h. Forte no pé, mais
	# fraco na ponta (o fade por distância do shader fica desligado, porque mede a
	# partir de um ponto só). vertex_colors substitui o `color`, então o preto vai aqui.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var polys: Array = []
	for shape in _band_shapes:
		var idx := PackedInt32Array()
		for q in (shape as PackedVector2Array):
			idx.append(pts.size())
			pts.append(Vector2(0, q.x) + d * q.y)
			cols.append(Color(0, 0, 0, lerpf(1.0, BAND_TIP_ALPHA, q.y)))
		polys.append(idx)
	_band.polygon = pts
	_band.vertex_colors = cols
	_band.polygons = polys
	modulate = Color(1, 1, 1, float(state["alpha"]))
	_mat.set_shader_parameter("lights", lights)
	_mat.set_shader_parameter("light_count", mini(lights.size(), 16))
	_mat.set_shader_parameter("strength", clampf(float(state["lamp"]) / 1.4, 0.0, 1.0))
	_mat.set_shader_parameter("base_pos", global_position if is_inside_tree() else position)
	_mat.set_shader_parameter("max_len", 100000.0)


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
