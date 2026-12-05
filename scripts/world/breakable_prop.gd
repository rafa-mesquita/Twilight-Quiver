class_name BreakableProp
extends Node2D

# Base dos props do cenário que quebram com tiros (árvores, postes). Cada
# projétil que bate no corpo sólido do prop conta 1 tiro, de qualquer fonte
# (player, torre, aliado, inimigo); ao atingir hits_to_break ele quebra: corpo
# encolhe pro tamanho do escombro, sem fade, sombra menor, som. No início do
# próximo round o wave_manager chama regrow_all e ele volta inteiro.
# Os projéteis avisam via BreakableProp.notify_hit(body, pos) no ramo de "bateu
# em corpo sólido" — o corpo (layer 2) já era parede pra eles.
# Subclasses implementam o visual: _play_hit_feedback, _on_break, _on_regrow.

const GROUP: StringName = &"breakable_prop"
const BAT_OBSTACLE_LAYER: int = 5
const HITS_TO_BREAK: int = 5
# Duração da sequência de quebra inteira (parte de cima tombando + base assentando).
const BREAK_ANIM_TIME: float = 0.55
const SQUASH_TIME: float = 0.4
const FALL_TIME: float = 0.5
const REGROW_TIME: float = 0.5
const REGROW_STAGGER: float = 0.4
const KILL_EFFECT: PackedScene = preload("res://scenes/effects/kill_effect.tscn")

@export_range(1, 100) var hits_to_break: int = HITS_TO_BREAK
@export var body_shape_path: NodePath = ^"TrunkBody/CollisionShape2D"
# Colisão do escombro: menor que a do prop inteiro, só a base quebrada.
@export var broken_body_size: Vector2 = Vector2(6, 4)
@export var broken_body_pos: Vector2 = Vector2(1, -3)
@export var break_sound: AudioStream
@export var break_sound_db: float = -11.0

var hits_left: int = HITS_TO_BREAK
var is_broken: bool = false

var _hit_tween: Tween
var _anim_tween: Tween
var _shake_tween: Tween
var _fall_tween: Tween
var _regrow_tween: Tween
var _body_shape: Shape2D
var _body_pos: Vector2


func _ready() -> void:
	add_to_group(GROUP)
	hits_left = hits_to_break
	var cs := get_node_or_null(body_shape_path) as CollisionShape2D
	if cs != null:
		_body_shape = cs.shape
		_body_pos = cs.position
		_set_bat_blocking(cs, true)


# Chamado pelos projéteis com o corpo que eles acertaram. Sobe alguns pais
# (corpo → prop); qualquer outra coisa é ignorada.
static func notify_hit(body: Node, at: Vector2) -> void:
	var n: Node = body
	for i in 3:
		if n == null:
			return
		if n is BreakableProp:
			(n as BreakableProp).register_hit(at)
			return
		n = n.get_parent()


# Início do round: cada prop restaura o estado definido pela sua classe.
static func regrow_all(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group(GROUP):
		var bp := n as BreakableProp
		if bp != null:
			bp._reset_for_round()


func _reset_for_round() -> void:
	if not is_broken:
		return
	var delay := randf_range(0.0, REGROW_STAGGER)
	if delay <= 0.0:
		regrow()
	else:
		get_tree().create_timer(delay).timeout.connect(regrow)


func register_hit(_at: Vector2) -> void:
	if is_broken:
		return
	hits_left -= 1
	if hits_left <= 0:
		hits_left = 0
		break_prop()
		return
	_play_hit_feedback()


func break_prop() -> void:
	if is_broken:
		return
	is_broken = true
	hits_left = 0
	_kill_tweens()
	_set_fade_enabled(false)
	_set_broken_body(true)
	_play_sound(break_sound, break_sound_db)
	var shadow := get_node_or_null("Shadow") as Node2D
	if shadow != null:
		create_tween().tween_property(shadow, "scale", Vector2(0.6, 0.6), SQUASH_TIME)
	_on_break()


func regrow() -> void:
	if not is_broken:
		return
	is_broken = false
	hits_left = hits_to_break
	_kill_tweens()
	_set_broken_body(false)
	_set_fade_enabled(true)
	_regrow_tween = create_tween().set_parallel(true)
	var shadow := get_node_or_null("Shadow") as Node2D
	if shadow != null:
		_regrow_tween.tween_property(shadow, "scale", Vector2.ONE, REGROW_TIME)
	_on_regrow()


# --- ganchos das subclasses -------------------------------------------------

func _play_hit_feedback() -> void:
	pass


func _on_break() -> void:
	pass


func _on_regrow() -> void:
	pass


# --- receitas de animação compartilhadas ------------------------------------

# Tiro: pisca claro e dá uma tremidinha lateral (volta pra base_x).
func _hit_shake(node: Node2D, base_x: float, flash_nodes: Array) -> void:
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	_hit_tween = create_tween()
	var side: float = 1.0 if randf() < 0.5 else -1.0
	for f in flash_nodes:
		if f != null:
			(f as CanvasItem).modulate = Color(1.35, 1.35, 1.35, 1.0)
	_hit_tween.set_parallel(true)
	for f in flash_nodes:
		if f != null:
			_hit_tween.tween_property(f, "modulate", Color.WHITE, 0.15)
	if node != null:
		_hit_tween.tween_property(node, "position:x", base_x + side * 1.5, 0.04)
		_hit_tween.chain().tween_property(node, "position:x", base_x - side, 0.05)
		_hit_tween.chain().tween_property(node, "position:x", base_x, 0.05)


# Base batendo no chão: achatada, tremendo, assenta (mesma receita das estruturas).
func _squash(node: Node2D) -> void:
	node.modulate = Color.WHITE
	node.position = Vector2.ZERO
	node.scale = Vector2(1.15, 0.75)
	_anim_tween = create_tween()
	_anim_tween.tween_property(node, "scale", Vector2.ONE, SQUASH_TIME) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_shake_tween = create_tween()
	var step := SQUASH_TIME / 6.0
	for i in 5:
		var s := 1.0 if i % 2 == 0 else -1.0
		_shake_tween.tween_property(node, "position:x", 2.0 * s * (1.0 - i / 5.0), step)
	_shake_tween.tween_property(node, "position:x", 0.0, step)


# Parte de cima tomba pro lado (pivô = posição do nó), some e chama on_land(side).
func _fall(node: Node2D, on_land: Callable) -> void:
	var side: float = 1.0 if randf() < 0.5 else -1.0
	_fall_tween = create_tween()
	_fall_tween.tween_property(node, "rotation", side * 1.35, FALL_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall_tween.parallel().tween_property(node, "modulate:a", 0.0, FALL_TIME * 0.4) \
		.set_delay(FALL_TIME * 0.6)
	_fall_tween.tween_callback(on_land.bind(side))


# Brotando de volta: começa achatado e brilhando, passa do tamanho, assenta.
func _grow(node: Node2D, from_scale: Vector2, time: float = REGROW_TIME) -> void:
	node.visible = true
	node.rotation = 0.0
	node.scale = from_scale
	node.modulate = Color(1.5, 1.5, 1.4, 1.0)
	_regrow_tween.tween_property(node, "scale", Vector2.ONE, time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_regrow_tween.tween_property(node, "modulate", Color.WHITE, time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# Pedacinhos (folhas, lascas, cacos): quadradinhos que sobem um pouco e caem.
func _spawn_bits(count: int, center: Vector2, extents: Vector2, speed: float,
		color_a: Color, color_b: Color, lifetime: float = 1.1) -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = count
	p.lifetime = lifetime
	p.explosiveness = 0.85
	p.local_coords = false
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.direction = Vector2(0, -1)
	p.spread = 75.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 70)
	p.damping_min = 15.0
	p.damping_max = 30.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var init := Gradient.new()
	init.set_color(0, color_a)
	init.set_color(1, color_b)
	p.color_initial_ramp = init
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.7, Color.WHITE)
	p.color_ramp = fade
	p.position = center
	add_child(p)
	p.emitting = true
	get_tree().create_timer(lifetime + 0.2).timeout.connect(p.queue_free)


func _spawn_dust(local_pos: Vector2, s: float) -> void:
	if not is_inside_tree():
		return
	var fx := KILL_EFFECT.instantiate()
	_get_world().add_child(fx)
	fx.global_position = to_global(local_pos)
	if fx is Node2D:
		(fx as Node2D).scale = Vector2.ONE * s * absf(global_scale.x)


# --- internos ------------------------------------------------------------------

func _kill_tweens() -> void:
	for t in [_hit_tween, _anim_tween, _shake_tween, _fall_tween, _regrow_tween]:
		if t != null and (t as Tween).is_valid():
			(t as Tween).kill()


# Escombro não fica transparente quando alguém passa atrás.
func _set_fade_enabled(on: bool) -> void:
	var fade := get_node_or_null("FadeArea") as Area2D
	if fade != null:
		var tw = fade.get("current_tween")
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
		if "entities_inside" in fade:
			fade.set("entities_inside", 0)
		fade.set_deferred("monitoring", on)
	modulate.a = 1.0


# Shape é sub_resource compartilhado entre as instâncias: o escombro ganha uma
# nova; ao voltar, devolve a original.
func _set_broken_body(broken: bool) -> void:
	var cs := get_node_or_null(body_shape_path) as CollisionShape2D
	if cs == null:
		return
	_set_bat_blocking(cs, not broken)
	if broken:
		var r := RectangleShape2D.new()
		r.size = broken_body_size
		cs.set_deferred("shape", r)
		cs.set_deferred("position", broken_body_pos)
	elif _body_shape != null:
		cs.set_deferred("shape", _body_shape)
		cs.set_deferred("position", _body_pos)


func _set_bat_blocking(shape: CollisionShape2D, blocking: bool) -> void:
	var body := shape.get_parent() as StaticBody2D
	if body != null:
		body.set_collision_layer_value.call_deferred(BAT_OBSTACLE_LAYER, blocking)


func _play_sound(stream: AudioStream, volume_db: float) -> void:
	if stream == null or not is_inside_tree():
		return
	var p := AudioStreamPlayer2D.new()
	p.bus = &"SFX"
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.92, 1.08)
	_get_world().add_child(p)
	p.global_position = global_position + Vector2(0, -20)
	p.finished.connect(p.queue_free)
	p.play()


func _get_world() -> Node:
	var w := get_tree().get_first_node_in_group("world")
	return w if w != null else get_tree().current_scene
