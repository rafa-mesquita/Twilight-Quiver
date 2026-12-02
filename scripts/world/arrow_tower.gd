extends Structure

# Torre de flechas: 2 muzzles independentes (esq + dir) atirando em inimigos
# próximos. Cada muzzle tem cooldown próprio. Flecha = arrow do player com
# 80% do dano. Vida/escombro/revive vêm da base Structure.

@export var arrow_scene: PackedScene
@export var detection_range: float = 180.0
@export var muzzle_cooldown: float = 3.0
@export var damage_multiplier: float = 0.8

const SILHOUETTE_SHADER: Shader = preload("res://shaders/silhouette.gdshader")

@onready var muzzle_left: Marker2D = $MuzzleLeft
@onready var muzzle_right: Marker2D = $MuzzleRight
@onready var timer_left: Timer = $TimerLeft
@onready var timer_right: Timer = $TimerRight


var two_muzzles: bool = false
# Só vira true depois do _ready terminar: _apply_level roda dentro do super._ready
# (timers ainda sem configurar), então só mexe nos timers depois disso.
var _armed: bool = false


func _level_table() -> Array:
	return [
		{"max_hp": 200.0, "muzzle_cooldown": 3.0, "damage_multiplier": 0.7, "detection_range": 180.0, "two_muzzles": false},
		{"max_hp": 300.0, "muzzle_cooldown": 3.0, "damage_multiplier": 0.8, "detection_range": 180.0, "two_muzzles": true},
		{"max_hp": 400.0, "muzzle_cooldown": 2.2, "damage_multiplier": 0.9, "detection_range": 220.0, "two_muzzles": true},
	]


func _apply_level(stats: Dictionary) -> void:
	muzzle_cooldown = float(stats["muzzle_cooldown"])
	damage_multiplier = float(stats["damage_multiplier"])
	detection_range = float(stats["detection_range"])
	two_muzzles = bool(stats["two_muzzles"])
	if not _armed or is_dead:
		return
	# L1 só atira pelo muzzle esquerdo; ao virar L2+ o direito entra no ritmo.
	if two_muzzles:
		if timer_right.is_stopped():
			timer_right.start(randf_range(0.5, 1.0))
	else:
		timer_right.stop()


func _ready() -> void:
	super._ready()
	timer_left.wait_time = muzzle_cooldown
	timer_right.wait_time = muzzle_cooldown
	timer_left.one_shot = true
	timer_right.one_shot = true
	timer_left.timeout.connect(_try_shoot.bind(muzzle_left, timer_left))
	timer_right.timeout.connect(_try_shoot.bind(muzzle_right, timer_right))
	_armed = true
	_start_timers()


func _on_destroyed() -> void:
	timer_left.stop()
	timer_right.stop()


func _on_revived() -> void:
	_start_timers()


func _start_timers() -> void:
	timer_left.start(randf_range(0.0, 0.5))
	if two_muzzles:
		timer_right.start(randf_range(0.5, 1.0))
	else:
		timer_right.stop()


func _try_shoot(muzzle: Marker2D, timer: Timer) -> void:
	var target: Node2D = _find_nearest_enemy()
	if target != null and arrow_scene != null:
		_fire_arrow(muzzle, target)
	timer.start(muzzle_cooldown)


func _find_nearest_enemy() -> Node2D:
	# Prioriza magos / summoner_mages dentro do range. Se não houver, cai no
	# inimigo mais próximo de qualquer tipo.
	var priority: Node2D = null
	var priority_dist: float = detection_range
	var fallback: Node2D = null
	var fallback_dist: float = detection_range
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e):
			continue
		# Pula bosses com shield ativo — flecha não dá dano e desperdiça munição.
		if (e as Node).is_in_group("boss_shielded"):
			continue
		var enemy: Node2D = e as Node2D
		var dist: float = global_position.distance_to(enemy.global_position)
		if dist >= fallback_dist:
			continue
		if enemy.is_in_group("mage") or enemy.is_in_group("summoner_mage"):
			if dist < priority_dist:
				priority = enemy
				priority_dist = dist
		if dist < fallback_dist:
			fallback = enemy
			fallback_dist = dist
	return priority if priority != null else fallback


func _fire_arrow(muzzle: Marker2D, target: Node2D) -> void:
	var arrow := arrow_scene.instantiate()
	# Source ANTES de add_child pra arrow ignorar colisão com a própria torre.
	if "source" in arrow:
		arrow.source = self
	if "telemetry_source_id" in arrow:
		arrow.telemetry_source_id = "arrow_tower"
	_get_world().add_child(arrow)
	arrow.global_position = muzzle.global_position
	if "damage" in arrow:
		# % do dano base da flecha × atributo Dano do player (como a flecha dele).
		arrow.damage = arrow.damage * damage_multiplier * _player_damage_mult()
	# Torre NÃO propaga curse on-hit — flecha da torre é dano puro, não pode
	# converter inimigos em aliados (evita escalada de conversões via torre).
	var target_pos: Vector2 = target.global_position + Vector2(0, -12)
	var dir: Vector2 = (target_pos - muzzle.global_position).normalized()
	if arrow.has_method("set_direction"):
		arrow.set_direction(dir)
