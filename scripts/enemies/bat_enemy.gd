extends "res://scripts/enemies/monkey_enemy.gd"

signal emergence_started
signal emergence_finished

const BITE_SOUND: AudioStream = preload("res://audios/effects/mordida-do-morcego.ogg")
const EMERGE_DELAY: float = 0.13
const LIFT_TIME: float = 0.18
const SETTLE_TIME: float = 0.17
# O ângulo áureo espaça as rotas em volta do alvo conforme o bando cresce.
const GOLDEN_ANGLE: float = 2.399963
const FLANKER_INTERVAL: int = 4
const ATTACK_CYCLE: float = 2.70
const ATTACK_WINDOW: float = 0.86
const ATTACK_SLOT_OFFSET: float = 0.69

var _emerging: bool = false
var _well_flight_slot: int = 0
var _approach_dir: Vector2 = Vector2.RIGHT
var _flight_time: float = 0.0


func _ready() -> void:
	super._ready()
	remove_from_group("monkey")
	add_to_group("bat")


func configure_well_flight(slot: int, heading: Vector2) -> void:
	_well_flight_slot = slot
	_approach_dir = heading.rotated(fposmod(slot * GOLDEN_ANGLE, TAU))


func _roll_behavior() -> void:
	# Um em cada quatro flanqueia. Os flanqueadores alternam de lado.
	if _well_flight_slot % FLANKER_INTERVAL == 1:
		_behavior = Behavior.FLANKER
		_flank_side = -1.0 if _well_flight_slot % (FLANKER_INTERVAL * 2) == 1 else 1.0
		_flank_distance = 55.0


func _chase_position(aim: Vector2, to_target: Vector2, dist: float) -> Vector2:
	if _behavior == Behavior.FLANKER and dist > 55.0:
		return super._chase_position(aim, to_target, dist)
	if not _can_approach_to_attack():
		var hold_radius := 35.0 if _well_flight_slot % 2 == 0 else 46.0
		var hold_position := aim + _approach_dir * hold_radius
		return global_position if global_position.distance_squared_to(hold_position) <= 9.0 else hold_position
	if dist <= attack_range:
		return aim
	if _behavior == Behavior.FLANKER and dist > OFFSET_BLEND_DIST:
		return super._chase_position(aim, to_target, dist)
	var approach_radius := lerpf(11.0, 34.0, smoothstep(attack_range, 70.0, dist))
	return aim + _approach_dir * approach_radius


func _can_approach_to_attack() -> bool:
	var phase := fposmod(_flight_time + _well_flight_slot * ATTACK_SLOT_OFFSET, ATTACK_CYCLE)
	return can_hit and phase < ATTACK_WINDOW


func emerge_from_well() -> void:
	_emerging = true
	var active_layer := collision_layer
	collision_layer = 0
	hp_bar.hide()

	var sprite_y := sprite.position.y
	var sprite_scale := sprite.scale
	sprite.position.y = sprite_y + 2.0
	sprite.scale = sprite_scale * 0.42
	sprite.modulate.a = 0.0
	sprite.play(&"idle")

	var emergence := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	emergence.tween_interval(EMERGE_DELAY)
	emergence.tween_callback(emergence_started.emit)
	emergence.tween_property(sprite, "position:y", sprite_y - 12.0, LIFT_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	emergence.parallel().tween_property(sprite, "modulate:a", 1.0, 0.09)
	emergence.parallel().tween_property(sprite, "scale", sprite_scale, LIFT_TIME)
	emergence.parallel().tween_method(_move_during_emergence, global_position, global_position + _approach_dir * 16.0, LIFT_TIME + SETTLE_TIME)
	emergence.tween_property(sprite, "position:y", sprite_y, SETTLE_TIME)
	emergence.tween_callback(func() -> void:
		collision_layer = active_layer
		hp_bar.show()
		_emerging = false
		emergence_finished.emit()
	)


func _move_during_emergence(next_position: Vector2) -> void:
	move_and_collide(next_position - global_position)


func _exit_tree() -> void:
	if _emerging:
		_emerging = false
		emergence_finished.emit()


func _physics_process(delta: float) -> void:
	if _emerging:
		return
	_flight_time += delta
	super._physics_process(delta)


func _on_frame_changed() -> void:
	if is_attacking and sprite.animation == &"attack" and sprite.frame == HIT_FRAME and not hit_applied:
		_play_bite_sound()
	super._on_frame_changed()


func _play_bite_sound() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var sound := AudioStreamPlayer2D.new()
	sound.name = &"BatBiteAudio"
	sound.bus = &"SFX"
	sound.stream = BITE_SOUND
	sound.volume_db = -9.0
	sound.max_distance = 240.0
	# Fora do grupo world para o som acabar de tocar mesmo numa mordida fatal.
	scene.add_child(sound)
	sound.global_position = global_position + BODY_CENTER_OFFSET
	sound.finished.connect(sound.queue_free, CONNECT_ONE_SHOT)
	sound.play()


func take_damage(amount: float) -> void:
	if not _emerging and not is_queued_for_deletion():
		super.take_damage(amount)
