class_name BreakableTree
extends "res://scripts/world/tree_anim.gd"

# Árvore que quebra depois de HITS_TO_BREAK projéteis no tronco (de qualquer
# fonte: player, torre, aliado, inimigo). Cada tiro treme a árvore e solta
# folhas; no último, a copa tomba e some numa explosão de folhas, o tronco vira
# toco (animação "broken" do Trunk, mesmo enquadramento) e desaba como as
# estruturas. Renasce no início do próximo round (wave_manager chama regrow_all).
# Os projéteis avisam via BreakableTree.notify_hit(body, pos) no ramo de "bateu
# em corpo sólido" — o TrunkBody (layer 2) já era parede pra eles.

const GROUP: StringName = &"breakable_tree"
const HITS_TO_BREAK: int = 5
# Duração da sequência de quebra inteira (copa tombando + toco assentando).
const BREAK_ANIM_TIME: float = 0.55
const SQUASH_TIME: float = 0.4
const CANOPY_FALL_TIME: float = 0.5
const REGROW_TIME: float = 0.5
const REGROW_STAGGER: float = 0.4
# Colisão do toco: menor que a do tronco (8x5), só a base quebrada.
const STUMP_BODY_SIZE: Vector2 = Vector2(6, 4)
const STUMP_BODY_POS: Vector2 = Vector2(1, -3)
const KILL_EFFECT: PackedScene = preload("res://scenes/effects/kill_effect.tscn")
const BREAK_SOUND: AudioStream = preload("res://audios/effects/arvore quebrando.mp3")
const BREAK_SOUND_DB: float = -11.0

@export var leaf_color: Color = Color("5c3851")
@export var leaf_color_dark: Color = Color("45283c")

var hits_left: int = HITS_TO_BREAK
var is_broken: bool = false

var _trunk: AnimatedSprite2D
var _canopy: AnimatedSprite2D
var _canopy_base_pos: Vector2
var _hit_tween: Tween
var _anim_tween: Tween
var _shake_tween: Tween
var _fall_tween: Tween
var _regrow_tween: Tween
var _body_shape: Shape2D
var _body_pos: Vector2


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	_trunk = get_node_or_null("Trunk") as AnimatedSprite2D
	_canopy = get_node_or_null("Canopy") as AnimatedSprite2D
	if _canopy != null:
		_canopy_base_pos = _canopy.position
	var cs := get_node_or_null("TrunkBody/CollisionShape2D") as CollisionShape2D
	if cs != null:
		_body_shape = cs.shape
		_body_pos = cs.position


# Chamado pelos projéteis com o corpo que eles acertaram. Sobe alguns pais
# (TrunkBody → árvore); qualquer outra coisa é ignorada.
static func notify_hit(body: Node, at: Vector2) -> void:
	var n: Node = body
	for i in 3:
		if n == null:
			return
		if n is BreakableTree:
			(n as BreakableTree).register_hit(at)
			return
		n = n.get_parent()


func register_hit(_at: Vector2) -> void:
	if is_broken:
		return
	hits_left -= 1
	if hits_left <= 0:
		hits_left = 0
		break_tree()
		return
	_play_hit_feedback()


func break_tree() -> void:
	if is_broken:
		return
	is_broken = true
	hits_left = 0
	_disable_fade()
	_shrink_body()
	_play_sound(BREAK_SOUND, BREAK_SOUND_DB)
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	var shadow := get_node_or_null("Shadow") as Node2D
	if shadow != null:
		create_tween().tween_property(shadow, "scale", Vector2(0.6, 0.6), SQUASH_TIME)
	if _trunk != null:
		_trunk.modulate = Color.WHITE
		_trunk.play(&"broken")
		_play_squash()
	_fell_canopy()


# Início do round: todas as árvores quebradas renascem, cada uma com um
# atrasinho aleatório pra não brotarem todas no mesmo frame.
static func regrow_all(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group(GROUP):
		var bt := n as BreakableTree
		if bt == null or not bt.is_broken:
			continue
		var delay := randf_range(0.0, REGROW_STAGGER)
		if delay <= 0.0:
			bt.regrow()
		else:
			tree.create_timer(delay).timeout.connect(func() -> void:
				if is_instance_valid(bt):
					bt.regrow())


# Volta inteira: copa brota do tronco (achatada → passa do tamanho → normal),
# toco vira tronco, colisão/fade/sombra originais, folhas e poeira no pé.
func regrow() -> void:
	if not is_broken:
		return
	is_broken = false
	hits_left = HITS_TO_BREAK
	for t in [_fall_tween, _anim_tween, _shake_tween, _hit_tween, _regrow_tween]:
		if t != null and (t as Tween).is_valid():
			(t as Tween).kill()
	var cs := get_node_or_null("TrunkBody/CollisionShape2D") as CollisionShape2D
	if cs != null and _body_shape != null:
		cs.set_deferred("shape", _body_shape)
		cs.set_deferred("position", _body_pos)
	var fade := get_node_or_null("FadeArea") as Area2D
	if fade != null:
		if "entities_inside" in fade:
			fade.set("entities_inside", 0)
		fade.set_deferred("monitoring", true)
	modulate.a = 1.0
	var shadow := get_node_or_null("Shadow") as Node2D
	_regrow_tween = create_tween().set_parallel(true)
	if shadow != null:
		_regrow_tween.tween_property(shadow, "scale", Vector2.ONE, REGROW_TIME)
	if _trunk != null:
		_trunk.play(&"idle")
		_trunk.position = Vector2.ZERO
		_trunk.modulate = Color.WHITE
		_trunk.scale = Vector2(1.1, 0.7)
		_regrow_tween.tween_property(_trunk, "scale", Vector2.ONE, REGROW_TIME * 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _canopy != null:
		_canopy.visible = true
		_canopy.rotation = 0.0
		_canopy.position = _canopy_base_pos
		_canopy.modulate = Color(1.5, 1.5, 1.4, 1.0)
		_canopy.scale = Vector2(0.3, 0.1)
		_regrow_tween.tween_property(_canopy, "scale", Vector2.ONE, REGROW_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_regrow_tween.tween_property(_canopy, "modulate", Color.WHITE, REGROW_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_spawn_leaves(8, Vector2(0, -24), Vector2(12, 8), 30.0)
	for i in 2:
		_spawn_dust(Vector2(randf_range(-8.0, 8.0), randf_range(-3.0, 2.0)), randf_range(0.35, 0.45))


# Tiro: tremidinha + algumas folhas caindo da copa.
func _play_hit_feedback() -> void:
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	_hit_tween = create_tween()
	var side: float = 1.0 if randf() < 0.5 else -1.0
	for node in [_canopy, _trunk]:
		if node != null:
			(node as CanvasItem).modulate = Color(1.35, 1.35, 1.35, 1.0)
	_hit_tween.set_parallel(true)
	if _canopy != null:
		_hit_tween.tween_property(_canopy, "modulate", Color.WHITE, 0.15)
		_hit_tween.tween_property(_canopy, "position:x", _canopy_base_pos.x + side * 1.5, 0.04)
		_hit_tween.chain().tween_property(_canopy, "position:x", _canopy_base_pos.x - side, 0.05)
		_hit_tween.chain().tween_property(_canopy, "position:x", _canopy_base_pos.x, 0.05)
	if _trunk != null:
		_hit_tween.parallel().tween_property(_trunk, "modulate", Color.WHITE, 0.15)
	_spawn_leaves(randi_range(3, 5), Vector2(0, -26), Vector2(14, 10), 20.0)


# Toco batendo no chão: achatado, tremendo, assenta (mesma receita das estruturas).
func _play_squash() -> void:
	_trunk.position = Vector2.ZERO
	_trunk.scale = Vector2(1.15, 0.75)
	_anim_tween = create_tween()
	_anim_tween.tween_property(_trunk, "scale", Vector2.ONE, SQUASH_TIME) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_shake_tween = create_tween()
	var step := SQUASH_TIME / 6.0
	for i in 5:
		var s := 1.0 if i % 2 == 0 else -1.0
		_shake_tween.tween_property(_trunk, "position:x", 2.0 * s * (1.0 - i / 5.0), step)
	_shake_tween.tween_property(_trunk, "position:x", 0.0, step)


# Copa tomba pro lado (pivô = base da copa), some e explode em folhas no chão.
func _fell_canopy() -> void:
	_spawn_leaves(10, Vector2(0, -34), Vector2(18, 16), 35.0)
	for i in 3:
		_spawn_dust(Vector2(randf_range(-10.0, 10.0), randf_range(-4.0, 2.0)), randf_range(0.4, 0.55))
	if _canopy == null:
		return
	var side: float = 1.0 if randf() < 0.5 else -1.0
	_fall_tween = create_tween()
	var t := _fall_tween
	t.tween_property(_canopy, "rotation", side * 1.35, CANOPY_FALL_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(_canopy, "modulate:a", 0.0, CANOPY_FALL_TIME * 0.4) \
		.set_delay(CANOPY_FALL_TIME * 0.6)
	t.tween_callback(func() -> void:
		_canopy.visible = false
		var land := Vector2(side * 30.0, -6.0)
		_spawn_leaves(22, land, Vector2(18, 6), 45.0)
		for i in 3:
			_spawn_dust(land + Vector2(randf_range(-14.0, 14.0), randf_range(-4.0, 3.0)), randf_range(0.5, 0.7))
	)


# Folhas: quadradinhos na cor da copa que sobem um pouco e caem girando.
func _spawn_leaves(count: int, center: Vector2, extents: Vector2, speed: float) -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = count
	p.lifetime = 1.1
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
	init.set_color(0, leaf_color_dark)
	init.set_color(1, leaf_color)
	p.color_initial_ramp = init
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.7, Color.WHITE)
	p.color_ramp = fade
	p.position = center
	add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.2).timeout.connect(p.queue_free)


func _spawn_dust(local_pos: Vector2, s: float) -> void:
	if not is_inside_tree():
		return
	var fx := KILL_EFFECT.instantiate()
	_get_world().add_child(fx)
	fx.global_position = to_global(local_pos)
	if fx is Node2D:
		(fx as Node2D).scale = Vector2.ONE * s * absf(global_scale.x)


# Toco não fica transparente quando alguém passa atrás.
func _disable_fade() -> void:
	var fade := get_node_or_null("FadeArea") as Area2D
	if fade != null:
		var tw = fade.get("current_tween")
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
		fade.set_deferred("monitoring", false)
	modulate.a = 1.0


# Shape é sub_resource compartilhado entre as instâncias: troca por uma nova.
func _shrink_body() -> void:
	var cs := get_node_or_null("TrunkBody/CollisionShape2D") as CollisionShape2D
	if cs == null:
		return
	var r := RectangleShape2D.new()
	r.size = STUMP_BODY_SIZE
	cs.set_deferred("shape", r)
	cs.set_deferred("position", STUMP_BODY_POS)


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
