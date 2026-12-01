extends Node2D

# Cristal da Torre Glacial: persegue o alvo e, ao acertar, dá dano + lentidão.
# A cada `freeze_hits` acertos no mesmo inimigo dentro de `freeze_window`
# segundos, congela (FreezeDebuff sem DoT). cc_immune: só a lentidão (o próprio
# SlowDebuff/FreezeDebuff se descartam em cc_immune).

@export var speed: float = 260.0
@export var damage: float = 10.0
@export var slow_factor: float = 0.6  # 0.6 = 40% de lentidão
@export var slow_duration: float = 2.0
@export var freeze_hits: int = 3
@export var freeze_window: float = 4.0
@export var freeze_duration: float = 1.5

const SOURCE_ID: String = "frost_tower"
const META_HITS: StringName = &"frost_tower_hits"
const AIM_OFFSET: Vector2 = Vector2(0, -10)

var target: Node2D = null


func _ready() -> void:
	var anim := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim != null:
		anim.play(&"default")


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or ("hp" in target and float(target.hp) <= 0.0):
		queue_free()
		return
	var to: Vector2 = target.global_position + AIM_OFFSET - global_position
	if to.length() <= speed * delta + 4.0:
		_hit()
		return
	global_position += to.normalized() * speed * delta
	rotation = to.angle()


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
	queue_free()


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
	for c in t.get_children():
		if c is FreezeDebuff:
			(c as FreezeDebuff).refresh(freeze_duration)
			return
	var fd := FreezeDebuff.new()
	fd.duration = freeze_duration
	fd.dps = 0.0
	t.add_child(fd)
