class_name FrostFloorFx
extends Node2D

# Visual da geada no chão (área nevada do gelo). Só visual — quem cria (IceSlowArea,
# FrostwispField) continua dono da colisão, do slow e do tempo de vida.
#
#   Nascimento: espalha do centro pra fora por anéis; cada tile cresce de 0 com
#               um clarão branco e assenta no alpha normal. Lufada de cristais.
#   Enquanto dura: brilho frio pulsando leve + poucos cintilantes subindo.
#   Fim: derrete das pontas pro centro dentro de `fade_duration`.
#
# Tudo fica no z −1 absoluto (mesmo bucket do Ground): por cima do chão, sempre
# atrás de props, inimigos e player.

const TILE_TEXTURE: Texture2D = preload("res://assets/enemies/mage/ice mage slow area.png")
const RING_STEP_PX: float = 16.0
const SPREAD_STEP: float = 0.07   # atraso por anel no nascimento
const GROW_TIME: float = 0.18     # quanto cada tile leva pra crescer
const OVERSHOOT: float = 1.15
const FLASH: Color = Color(1.9, 2.0, 2.1, 1.0)
const FLOOR_Z: int = -1
const SHIMMER_TINT: Color = Color(1.12, 1.18, 1.3, 1.0)
const SHIMMER_PERIOD: float = 0.9

var offsets: Array[Vector2] = []
var lifetime: float = 5.0
var fade_duration: float = 0.5
var base_alpha: float = 0.6

const FRINGE_SCALE: float = 0.6   # franja nos degraus: menor...
const FRINGE_ALPHA: float = 0.45  # ...e mais transparente (× base_alpha)
const FRINGE_NUDGE_PX: float = 3.0  # puxada pro centro, pra encostar na geada

var _tiles: Array[Sprite2D] = []   # geada principal (casa com a colisão)
var _fringe: Array[Sprite2D] = []  # franja dos degraus (só visual)
var _all: Array[Sprite2D] = []     # tudo, na ordem de _rings
var _rings: Array[int] = []
var _max_ring: int = 0
var _burst: CPUParticles2D = null
var _sparkles: CPUParticles2D = null


static func create(tile_offsets: Array[Vector2], life: float, fade: float, alpha: float = 0.6) -> FrostFloorFx:
	var fx := FrostFloorFx.new()
	fx.name = "FrostFloorFx"
	fx.offsets = tile_offsets
	fx.lifetime = life
	fx.fade_duration = fade
	fx.base_alpha = alpha
	return fx


func tiles() -> Array[Sprite2D]:
	return _tiles


func fringe() -> Array[Sprite2D]:
	return _fringe


func burst_particles() -> CPUParticles2D:
	return _burst


func sparkle_particles() -> CPUParticles2D:
	return _sparkles


func _ready() -> void:
	_build_tiles()
	_spawn_burst()
	_spawn_sparkles()
	_start_shimmer()
	_schedule_melt()


func _ring_of(off: Vector2) -> int:
	return int(floor(off.length() / RING_STEP_PX + 0.5))


func _build_tiles() -> void:
	for off in offsets:
		var s := _add_tile(off, _ring_of(off), 1.0, base_alpha)
		_tiles.append(s)
	# Franja: os "degraus" da borda ficam com uma geada mais fraca e menor, pra
	# o losango não ficar chapado. Só visual (sem colisão). Entra depois do
	# anel de fora e derrete antes de tudo.
	var fringe_ring: int = _max_ring + 1
	for off in _fringe_offsets():
		var pos: Vector2 = off - off.normalized() * FRINGE_NUDGE_PX
		_fringe.append(_add_tile(pos, fringe_ring, FRINGE_SCALE, base_alpha * FRINGE_ALPHA))


func _add_tile(pos: Vector2, ring: int, target_scale: float, alpha: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = TILE_TEXTURE
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos
	s.z_index = FLOOR_Z
	s.z_as_relative = false
	s.scale = Vector2.ZERO
	s.modulate = Color(FLASH.r, FLASH.g, FLASH.b, 0.0)
	add_child(s)
	_all.append(s)
	_rings.append(ring)
	_max_ring = maxi(_max_ring, ring)
	var delay: float = ring * SPREAD_STEP
	var tw := s.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(s, "scale", Vector2.ONE * target_scale * OVERSHOOT, GROW_TIME * 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "scale", Vector2.ONE * target_scale, GROW_TIME * 0.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var tc := s.create_tween()
	tc.tween_interval(delay)
	tc.tween_property(s, "modulate", Color(FLASH.r, FLASH.g, FLASH.b, alpha), GROW_TIME * 0.35)
	tc.tween_property(s, "modulate", Color(1, 1, 1, alpha), GROW_TIME * 0.9)
	return s


func _fringe_offsets() -> Array[Vector2]:
	# Degrau = ponto vizinho (16px) de um tile que está vazio mas encosta em
	# pelo menos 2 tiles (canto côncavo da escada do losango).
	var out: Array[Vector2] = []
	var steps: Array[Vector2] = [Vector2(16, 0), Vector2(-16, 0), Vector2(0, 16), Vector2(0, -16)]
	for off in offsets:
		for st in steps:
			var cand: Vector2 = off + st
			var occupied: bool = false
			var touching: int = 0
			for o in offsets:
				var d: float = o.distance_to(cand)
				if d < 10.0:
					occupied = true
					break
				if d <= 18.0:
					touching += 1
			if occupied or touching < 2:
				continue
			var dup: bool = false
			for e in out:
				if e.distance_to(cand) < 1.0:
					dup = true
					break
			if not dup:
				out.append(cand)
	return out


func _extent() -> float:
	var r: float = 0.0
	for off in offsets:
		r = maxf(r, off.length())
	return r


func _color_ramp(points: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for p in points:
		offs.append(float(p[0]))
		cols.append(p[1])
	g.offsets = offs
	g.colors = cols
	return g


func _spawn_burst() -> void:
	# Lufada de cristaizinhos no impacto: quadradinhos brancos/azulados que
	# saltam pra fora e caem de volta no chão.
	var p := CPUParticles2D.new()
	p.z_index = FLOOR_Z
	p.z_as_relative = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 14
	p.lifetime = 0.55
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 70.0
	p.gravity = Vector2(0, 140)
	p.damping_min = 20.0
	p.damping_max = 40.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color_ramp = _color_ramp([
		[0.0, Color(1, 1, 1, 1)],
		[0.6, Color(0.75, 0.9, 1.0, 0.9)],
		[1.0, Color(0.6, 0.85, 1.0, 0.0)],
	])
	add_child(p)
	p.emitting = true
	_burst = p


func _spawn_sparkles() -> void:
	# Poucos cintilantes subindo devagar da geada enquanto ela dura. Começam
	# quando o espalhamento termina.
	var p := CPUParticles2D.new()
	p.z_index = FLOOR_Z
	p.z_as_relative = false
	p.amount = 5
	p.lifetime = 0.9
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = _extent() * 0.7
	p.direction = Vector2(0, -1)
	p.spread = 15.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 14.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.0
	p.color_ramp = _color_ramp([
		[0.0, Color(1, 1, 1, 0.0)],
		[0.3, Color(1, 1, 1, 0.95)],
		[1.0, Color(0.7, 0.9, 1.0, 0.0)],
	])
	p.emitting = false
	add_child(p)
	_sparkles = p
	var spread_end: float = _max_ring * SPREAD_STEP + GROW_TIME
	if lifetime - fade_duration > spread_end:
		get_tree().create_timer(spread_end, false).timeout.connect(func() -> void:
			if is_instance_valid(p) and not _melting:
				p.emitting = true)


func _start_shimmer() -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(self, "modulate", SHIMMER_TINT, SHIMMER_PERIOD) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "modulate", Color.WHITE, SHIMMER_PERIOD) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


var _melting: bool = false


func _schedule_melt() -> void:
	var start: float = maxf(lifetime - fade_duration, 0.0)
	get_tree().create_timer(start, false).timeout.connect(_melt)


func _melt() -> void:
	if not is_inside_tree():
		return
	_melting = true
	if _sparkles != null:
		_sparkles.emitting = false
	# Pontas primeiro: metade do fade é o escalonamento entre anéis, a outra
	# metade é o tile sumindo.
	var each: float = fade_duration * 0.5
	var step: float = (fade_duration - each) / float(maxi(_max_ring, 1))
	for i in _all.size():
		var s: Sprite2D = _all[i]
		if not is_instance_valid(s):
			continue
		var delay: float = (_max_ring - _rings[i]) * step
		# Atraso por tweener (set_delay): set_parallel depois de um tween_interval
		# rodaria o intervalo JUNTO com as propriedades e anularia o escalonamento.
		var tw := s.create_tween().set_parallel(true)
		tw.tween_property(s, "scale", Vector2.ONE * 0.5, each).set_delay(delay) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(s, "modulate:a", 0.0, each).set_delay(delay)
