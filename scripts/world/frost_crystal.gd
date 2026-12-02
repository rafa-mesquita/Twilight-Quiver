extends Node2D

# Cristal da Torre Glacial: persegue o alvo e, ao acertar, dá pouco dano (a
# Glacial é utilidade, não dano) + lentidão no alvo + uma área de chão nevado
# que deixa lento quem passar (a mesma IceSlowArea da Flecha de Gelo nível 2,
# com a lentidão do nível da torre). A cada `freeze_hits` acertos no mesmo
# inimigo dentro de `freeze_window` segundos, congela (FreezeDebuff sem DoT).
# cc_immune: só a lentidão (o próprio SlowDebuff/FreezeDebuff se descartam em
# cc_immune).

@export var speed: float = 260.0
@export var damage: float = 3.0
@export var slow_factor: float = 0.6  # 0.6 = 40% de lentidão
@export var slow_duration: float = 2.0
@export var freeze_hits: int = 3
@export var freeze_window: float = 4.0
@export var freeze_duration: float = 1.5
@export var max_lifetime: float = 3.0

const SOURCE_ID: String = "frost_tower"
# Chão nevado no ponto do acerto: mesma cena/duração da Flecha de Gelo nv2.
const SLOW_AREA_SCENE: PackedScene = preload("res://scenes/skills/ice_slow_area.tscn")
const SLOW_AREA_LIFETIME: float = 3.5
const META_HITS: StringName = &"frost_tower_hits"
# Y-sort: a raiz anda no CHÃO (rumo ao chão do alvo); só o sprite sobe. A altura
# do visual desce da ponta da torre até o corpo do alvo ao longo do voo.
const START_HEIGHT: float = -70.0
const END_HEIGHT: float = -10.0

var target: Node2D = null
var _life: float = 0.0
var _initial_dist: float = -1.0
var _anim: AnimatedSprite2D = null


func _ready() -> void:
	_anim = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if _anim != null:
		_anim.position = Vector2(0, START_HEIGHT)
		_anim.play(&"default")


func _physics_process(delta: float) -> void:
	_life += delta
	if _life > max_lifetime:
		queue_free()
		return
	if target == null or not is_instance_valid(target) or ("hp" in target and float(target.hp) <= 0.0):
		queue_free()
		return
	var to: Vector2 = target.global_position - global_position
	if _initial_dist < 0.0:
		_initial_dist = maxf(to.length(), 1.0)
	if to.length() <= speed * delta + 4.0:
		_hit()
		return
	global_position += to.normalized() * speed * delta
	if _anim != null:
		var progress: float = clampf(1.0 - to.length() / _initial_dist, 0.0, 1.0)
		_anim.position = Vector2(0, lerpf(START_HEIGHT, END_HEIGHT, progress))
		# Gira só o sprite, na direção visual (chão + queda de altura).
		var visual_to: Vector2 = to + Vector2(0, END_HEIGHT) - _anim.position
		_anim.rotation = visual_to.angle()


func _hit() -> void:
	if target != null and is_instance_valid(target) and target.has_method("take_damage"):
		var p := get_tree().get_first_node_in_group("player")
		var was_alive: bool = (not ("hp" in target)) or float(target.hp) > 0.0
		target.take_damage(damage)
		if p != null and p.has_method("notify_damage_dealt_by_source"):
			p.notify_damage_dealt_by_source(damage, SOURCE_ID)
		if was_alive and p != null and is_instance_valid(target) and ("hp" in target) and float(target.hp) <= 0.0 and p.has_method("notify_kill_by_source"):
			p.notify_kill_by_source(SOURCE_ID)
		if is_instance_valid(target):
			_apply_slow(target)
			_register_hit(target)
		_spawn_slow_area()
	queue_free()


func _spawn_slow_area() -> void:
	var area: Node = SLOW_AREA_SCENE.instantiate()
	area.is_enemy_source = false  # lentidão pega inimigos, não o player
	area.slow_multiplier = slow_factor
	area.lifetime = SLOW_AREA_LIFETIME
	var world: Node = get_tree().get_first_node_in_group("world")
	(world if world != null else get_parent()).add_child(area)
	(area as Node2D).global_position = global_position


func _apply_slow(t: Node) -> void:
	# Mesmo padrão do frostwisp: congelado/amaldiçoado já tem o próprio controle.
	for c in t.get_children():
		if c is FreezeDebuff or c is CurseDebuff:
			return
	if not ("speed" in t):
		return
	for c in t.get_children():
		if c is SlowDebuff:
			(c as SlowDebuff).refresh(slow_duration, slow_factor)
			return
	var deb := SlowDebuff.new()
	deb.duration = slow_duration
	deb.slow_factor = slow_factor
	t.add_child(deb)


func _register_hit(t: Node) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var data: Array = t.get_meta(META_HITS, [0, 0.0])
	var count: int = int(data[0])
	if now - float(data[1]) > freeze_window:
		count = 0
	count += 1
	if count >= freeze_hits:
		count = 0
		_freeze(t)
	t.set_meta(META_HITS, [count, now])


func _freeze(t: Node) -> void:
	if t.is_in_group("cc_immune"):
		return
	# O FreezeDebuff guarda a velocidade já lenta como "original". A lentidão
	# precisa durar mais que o congelamento, senão ela restaura a velocidade base
	# no meio do freeze e o inimigo fica preso em 0.6x depois.
	for c in t.get_children():
		if c is SlowDebuff:
			(c as SlowDebuff).refresh(freeze_duration + 0.5, slow_factor)
	# Já congelado: não renova (senão estenderia o congelamento do gelo do player).
	for c in t.get_children():
		if c is FreezeDebuff:
			return
	var fd := FreezeDebuff.new()
	fd.duration = freeze_duration
	fd.dps = 0.0
	t.add_child(fd)
