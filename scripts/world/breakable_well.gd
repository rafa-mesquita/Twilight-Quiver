class_name BreakableWell
extends BreakableProp

const BAT_SCENE: PackedScene = preload("res://scenes/enemies/bat_enemy.tscn")
const BatEnemy = preload("res://scripts/enemies/bat_enemy.gd")
const GOLD_PICKUP: PackedScene = preload("res://scenes/pickups/gold.tscn")
const PETAL_PICKUP: PackedScene = preload("res://scenes/pickups/petal.tscn")
const BAT_RELEASE_GROUP: StringName = &"well_bat_release"
const BAT_RELEASE_INTERVAL: float = 0.22
const BATS_ON_FIRST_WAVE: int = 2
const FRAGILE_WAVE_CHANCE: float = 0.15
const NORMAL_HITS_MIN: int = 5
const NORMAL_HITS_MAX: int = 15
const CRACKED_HITS_LEFT: int = 4
const REWARD_SLOT_CHANCE: float = 0.02
const REWARD_GOLD_MIN_WAVE: int = 6
const REWARD_GOLD_CHANCE: float = 0.015
const REWARD_GOLD := Vector2i(2, 5)
const REWARD_PETALS := Vector2i(1, 3)
const REWARD_DAMAGE: float = 25.0
const REWARD_RADIUS: float = 80.0
const STONE_AOE_SCRIPT: GDScript = preload("res://scripts/skills/stone_aoe.gd")
const BURST_SOUND: AudioStream = preload("res://assets/effects/Rock Arrow/terremoto sismico.mp3")
const BURST_SOUND_VOLUME_DB: float = -14.0
const BAT_SOUND_VOLUME_DB: float = -5.0
const BAT_SOUND_FADE: float = 0.14
const STONE_DARK := Color("493c54")
const STONE_LIGHT := Color("81758b")
const WOOD := Color("54291c")

var _break_serial: int = 0
var _bats_pending: int = 0
var _bats_emerging: int = 0
var _bat_release: Tween
var _bat_sound_tween: Tween
var _reward_rng := RandomNumberGenerator.new()

@onready var _sprite: AnimatedSprite2D = $WellSprite
@onready var _bat_sound: AudioStreamPlayer2D = $BatReleaseAudio


func _ready() -> void:
	super._ready()
	_apply_round_durability()
	_sprite.animation_finished.connect(_on_animation_finished)
	(_bat_sound.stream as AudioStreamOggVorbis).loop = true
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_cancel_bat_release()
	)


func register_hit(at: Vector2) -> void:
	var wave := get_tree().get_first_node_in_group("wave_manager")
	# Projéteis que restam após a vitória não devem iniciar outro enxame.
	if wave != null and "wave_active" in wave and not wave.wave_active:
		return
	super.register_hit(at)


func _play_hit_feedback() -> void:
	if hits_left <= CRACKED_HITS_LEFT:
		_sprite.play(&"cracked")
	_hit_shake(_sprite, 0.0, [_sprite])
	_spawn_bits(4, Vector2(0, -13), Vector2(8, 3), 24.0, STONE_DARK, STONE_LIGHT, 0.52)


func _on_break() -> void:
	_break_serial += 1
	_sprite.position = Vector2.ZERO
	_sprite.scale = Vector2.ONE
	_sprite.modulate = Color.WHITE
	_sprite.play(&"break")
	_spawn_bits(12, Vector2(0, -14), Vector2(8, 6), 34.0, WOOD, STONE_LIGHT, 0.72)
	_spawn_dust(Vector2(-5, -4), 0.35)
	_spawn_dust(Vector2(6, -4), 0.28)
	if is_visible_in_tree():
		var wave := get_tree().get_first_node_in_group("wave_manager")
		var wave_number: int = maxi(1, wave.wave_number) if wave != null and "wave_number" in wave else 1
		_bats_pending = BATS_ON_FIRST_WAVE + wave_number - 1
		add_to_group(BAT_RELEASE_GROUP)
		_roll_break_reward(wave_number)
		_schedule_bats.call_deferred(_break_serial)


func _roll_break_reward(wave_number: int) -> void:
	var roll := _reward_rng.randf()
	# A parte não usada da faixa de moedas fica sem recompensa.
	if roll < REWARD_SLOT_CHANCE:
		if wave_number >= REWARD_GOLD_MIN_WAVE and roll < REWARD_GOLD_CHANCE:
			var amount := _drop_amount(REWARD_GOLD, roll / REWARD_GOLD_CHANCE)
			_drop_pickups.call_deferred(GOLD_PICKUP, amount, global_position)
		return
	if roll >= REWARD_SLOT_CHANCE * 4.0:
		return
	# A parte inteira escolhe o prêmio e a fração escolhe a quantidade.
	var reward_roll := roll / REWARD_SLOT_CHANCE
	var reward := floori(reward_roll)
	var amount_roll := reward_roll - reward
	var player := get_tree().get_first_node_in_group("player")
	match reward:
		1 when player != null and player.has_method("heal_to_full"):
			player.heal_to_full()
		2:
			_drop_pickups.call_deferred(PETAL_PICKUP, _drop_amount(REWARD_PETALS, amount_roll), global_position)
		3:
			# As mortes podem criar drops e alterar colisões após o impacto.
			_explode.call_deferred(global_position)


func _drop_amount(amount_range: Vector2i, roll: float) -> int:
	return amount_range.x + floori(roll * (amount_range.y - amount_range.x + 1))


func _drop_pickups(pickup_scene: PackedScene, amount: int, origin: Vector2) -> void:
	var world := _get_world()
	if world == null:
		return
	# Espalha os itens em frente ao poço, fora da colisão do escombro.
	var center := (amount - 1) * 0.5
	for i in amount:
		var x := (i - center) * 14.0
		var pickup := pickup_scene.instantiate() as Node2D
		world.add_child(pickup)
		pickup.global_position = origin + Vector2(x, 20.0 - absf(x) * 0.27)


func _explode(origin: Vector2) -> void:
	_play_reward_burst(origin)
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
			continue
		if enemy.global_position.distance_squared_to(origin) <= REWARD_RADIUS * REWARD_RADIUS \
				and enemy.has_method("take_damage"):
			enemy.take_damage(REWARD_DAMAGE)


func _play_reward_burst(origin: Vector2) -> void:
	var world := _get_world()
	if world == null:
		return
	var burst: Node2D = STONE_AOE_SCRIPT.new()
	burst.name = &"WellBurst"
	burst.origin = origin
	burst.radius = REWARD_RADIUS
	burst.visual_only = true
	world.add_child(burst)
	_play_sound(BURST_SOUND, BURST_SOUND_VOLUME_DB)


func _on_animation_finished() -> void:
	if is_broken and _sprite.animation == &"break":
		_sprite.play(&"broken")


func _on_regrow() -> void:
	_cancel_bat_release()
	_sprite.position = Vector2.ZERO
	_apply_round_durability()
	_grow(_sprite, Vector2(1.08, 0.12))


func _reset_for_round() -> void:
	if is_broken:
		regrow()
		return
	_kill_tweens()
	_sprite.position = Vector2.ZERO
	_sprite.scale = Vector2.ONE
	_sprite.modulate = Color.WHITE
	_apply_round_durability()


func _apply_round_durability() -> void:
	var wave := get_tree().get_first_node_in_group("wave_manager")
	var fragile: bool = wave != null and "well_is_fragile_this_wave" in wave and wave.well_is_fragile_this_wave
	hits_left = hits_to_break
	if fragile:
		hits_left = 1
	elif wave != null and "well_hits_this_wave" in wave and wave.well_hits_this_wave > 0:
		hits_left = wave.well_hits_this_wave
	_sprite.play(&"cracked" if fragile else &"idle")


static func pending_bat_count(tree: SceneTree) -> int:
	var count := 0
	for well: BreakableWell in tree.get_nodes_in_group(BAT_RELEASE_GROUP):
		count += well._bats_pending
	return count


static func cancel_pending_bat_releases(tree: SceneTree) -> void:
	for well: BreakableWell in tree.get_nodes_in_group(BAT_RELEASE_GROUP):
		well._cancel_bat_release()


func _cancel_bat_release() -> void:
	if _bat_release != null and _bat_release.is_valid():
		_bat_release.kill()
	_bat_release = null
	if _bat_sound_tween != null and _bat_sound_tween.is_valid():
		_bat_sound_tween.kill()
	_bat_sound_tween = null
	_bat_sound.stop()
	_bats_pending = 0
	_bats_emerging = 0
	if is_in_group(BAT_RELEASE_GROUP):
		remove_from_group(BAT_RELEASE_GROUP)


func _schedule_bats(serial: int) -> void:
	if serial != _break_serial or _bats_pending == 0:
		return
	_bat_release = create_tween()
	for slot in _bats_pending:
		if slot > 0:
			_bat_release.tween_interval(BAT_RELEASE_INTERVAL)
		_bat_release.tween_callback(_spawn_bat.bind(slot))


func _start_bat_release_sound(serial: int) -> void:
	if serial != _break_serial or _bats_emerging == 0 or _bat_sound.playing:
		return
	_bat_sound.volume_db = BAT_SOUND_VOLUME_DB
	_bat_sound.play()


func _on_bat_emergence_finished(serial: int) -> void:
	if serial != _break_serial or _bats_emerging == 0 or not is_inside_tree():
		return
	_bats_emerging -= 1
	if _bats_pending > 0 or _bats_emerging > 0:
		return
	remove_from_group(BAT_RELEASE_GROUP)
	if not _bat_sound.playing:
		return
	_bat_sound_tween = create_tween()
	_bat_sound_tween.tween_property(_bat_sound, "volume_db", -42.0, BAT_SOUND_FADE)
	_bat_sound_tween.tween_callback(_bat_sound.stop)


func _spawn_bat(slot: int) -> void:
	var world := _get_world() as Node2D
	if world == null or not is_broken or not is_visible_in_tree():
		_cancel_bat_release()
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	var direction := Vector2.UP
	if player != null and not global_position.is_equal_approx(player.global_position):
		direction = global_position.direction_to(player.global_position)
	var bat := BAT_SCENE.instantiate() as BatEnemy
	bat.configure_well_flight(slot, direction)
	bat.position = world.to_local(global_position)
	world.add_child(bat)
	_bats_pending -= 1
	_bats_emerging += 1
	bat.emergence_started.connect(_start_bat_release_sound.bind(_break_serial), CONNECT_ONE_SHOT)
	bat.emergence_finished.connect(_on_bat_emergence_finished.bind(_break_serial), CONNECT_ONE_SHOT)
	bat.emerge_from_well()
	if player != null and player.has_method("apply_freeze_pause_if_active"):
		player.apply_freeze_pause_if_active(bat)
