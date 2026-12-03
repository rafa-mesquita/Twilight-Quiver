extends Area2D

# Cogumelo dropado pela Capivara Joe.
# Duas variantes:
#   BUFF (default): pickup pelo player. Se HP<50% cura 100%, senão move
#   speed buff. L3+: dá AMBOS efeitos + atk speed +50% por 3s.
#   DAMAGE (is_damage_variant=true, tint roxo): trigger por inimigo passando
#   por cima — explode AoE roxa que dá 40 dano em 5s.

@export var is_damage_variant: bool = false
@export var aoe_scene: PackedScene
# Buff de speed (variante buff): adiciona +X ao move_speed_multiplier do player
# por buff_duration segundos. (X é grande pra ser "forte" como pediu o design.)
@export var buff_speed_amount: float = 0.70  # +70% durante o buff (-10pp do antigo 0.80)
@export var buff_duration: float = 1.3
# L3+: atk speed também (mesma duração).
@export var l3_atk_speed_amount: float = 0.50  # +50%
# Threshold de HP pra escolher cura vs speed.
@export var heal_threshold_pct: float = 0.50
# Cura fixa do cogumelo (HP) — usada quando o player está abaixo do threshold.
@export var heal_amount: float = 29.0
# Som tocado quando o player coleta (mesmo do coração do Life Steal).
@export var pickup_sound: AudioStream
# Som tocado quando o inimigo pisa no cogumelo de dano.
@export var explode_sound: AudioStream
@export var explode_sound_volume_db: float = -10.0
# Desenho próprio da variante de dano (roxo com anéis lilás), gerado por
# _dev/ferramentas-ui/desenhar_cogumelo_venenoso.gd. Sem ele, cai no filtro roxo.
@export var poison_frames: SpriteFrames

const PURPLE_TINT: Color = Color(0.78, 0.45, 0.95, 1.0)
# L1/L2: chance de o cogumelo dar os dois buffs (cura + speed) num único pickup.
const BLESSED_MUSHROOM_CHANCE: float = 0.05
const PICKUP_ANIM_DURATION: float = 0.22
const EXPLODE_ANIM_DURATION: float = 0.28
const EXPLODE_SCALE_TARGET: float = 2.6

# --- Animações (idle, esporos, pickup). Nascimento fica sem anim: coincide com a Capivara dropando. ---
const BREATHE_AMOUNT: float = 0.02
const BREATHE_PERIOD: float = 1.4
const IDLE_SPORE_MIN: float = 1.5
const IDLE_SPORE_MAX: float = 3.0
const SPORE_PINK := Color("f4b6c2")
const SPORE_CREAM := Color("fde9d9")
const SPORE_LILAC := Color("c9a0f0")
const SPORE_LILAC_DARK := Color("9a6cc8")
const FLASH_HEAL := Color(0.6, 1.6, 0.7, 1.0)
const FLASH_SPEED := Color(0.6, 1.4, 1.6, 1.0)
const SPEED_ARROW_COLOR := Color("7fe8f0")

@onready var sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var collision: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var shadow: Node2D = get_node_or_null("Shadow")

var _spent: bool = false
var _base_scale: Vector2 = Vector2.ONE
var _breathe_tween: Tween
var _idle_spore_t: float = 0.0


func _ready() -> void:
	add_to_group("capivara_mushroom")
	body_entered.connect(_on_body_entered)
	_idle_spore_t = randf_range(IDLE_SPORE_MIN, IDLE_SPORE_MAX)
	if sprite != null:
		if is_damage_variant:
			if poison_frames != null:
				sprite.sprite_frames = poison_frames
			else:
				sprite.modulate = PURPLE_TINT
		sprite.play("idle")
		_base_scale = sprite.scale
		_start_breathe()


func _process(delta: float) -> void:
	if _spent:
		return
	_idle_spore_t -= delta
	if _idle_spore_t <= 0.0:
		_idle_spore_t = randf_range(IDLE_SPORE_MIN, IDLE_SPORE_MAX)
		var a: Color = SPORE_LILAC if is_damage_variant else SPORE_PINK
		var b: Color = SPORE_LILAC_DARK if is_damage_variant else SPORE_CREAM
		var p := _spawn_spores(1, Vector2(randf_range(-4.0, 4.0), -14.0), Vector2(2, 1), 6.0, a, b, 1.2)
		if p != null:
			p.gravity = Vector2(0, -10)


# Respira de leve (±2% de altura) enquanto está no chão.
func _start_breathe() -> void:
	if _spent or sprite == null:
		return
	_breathe_tween = create_tween().set_loops()
	var up := Vector2(_base_scale.x * (1.0 - BREATHE_AMOUNT * 0.5), _base_scale.y * (1.0 + BREATHE_AMOUNT))
	_breathe_tween.tween_property(sprite, "scale", up, BREATHE_PERIOD * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breathe_tween.tween_property(sprite, "scale", _base_scale, BREATHE_PERIOD * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _kill_anim_tweens() -> void:
	if _breathe_tween != null and _breathe_tween.is_valid():
		_breathe_tween.kill()


# Partículas one-shot no MESMO pai do cogumelo (ex: wave14_map, pra cerca/poste
# esconderem igual escondem o cogumelo), sobrevivendo ao queue_free dele.
# Y-sort: o wrapper fica no chão do cogumelo; as partículas saem em `center`.
func _spawn_spores(count: int, center: Vector2, spread: Vector2, speed: float,
		color_a: Color, color_b: Color, lifetime: float = 0.7) -> CPUParticles2D:
	var parent: Node = get_parent()
	if parent == null:
		return null
	var holder := Node2D.new()
	holder.add_to_group(&"mushroom_spores")
	parent.add_child(holder)
	holder.global_position = global_position
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(count, 1)
	p.lifetime = lifetime
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = spread
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 40)
	p.damping_min = 10.0
	p.damping_max = 20.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	var grad := Gradient.new()
	grad.set_color(0, color_a)
	grad.set_color(1, Color(color_b, 0.0))
	p.color_ramp = grad
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.position = center
	holder.add_child(p)
	p.emitting = true
	p.finished.connect(holder.queue_free)
	return p


func _on_body_entered(body: Node) -> void:
	if _spent:
		return
	if is_damage_variant:
		# Cogumelo de dano: só dispara em inimigo. Player não interage.
		if not body.is_in_group("enemy"):
			return
		_trigger_damage_explosion()
	else:
		# Cogumelo de buff: só player coleta.
		if not body.is_in_group("player"):
			return
		# Player morto (sequência de morte) não consome o cogumelo.
		if bool(body.get("is_dead")):
			return
		_apply_buff_to_player(body)


func _apply_buff_to_player(player: Node) -> void:
	_spent = true
	# Desativa colisão pra não disparar de novo durante a anim.
	if collision != null:
		collision.set_deferred("disabled", true)
	var lvl: int = _capivara_level(player)
	var hp_ratio: float = _player_hp_ratio(player)
	var should_heal: bool = hp_ratio < heal_threshold_pct
	var should_speed: bool = not should_heal
	# L1/L2: 5% de chance de dropar um cogumelo "abençoado" que dá os DOIS efeitos
	# (sem o atk speed, que continua exclusivo do L3+).
	if lvl < 3 and randf() < BLESSED_MUSHROOM_CHANCE:
		should_heal = true
		should_speed = true
	# L3+: dá os DOIS efeitos sempre + atk speed buff.
	if lvl >= 3:
		should_heal = true
		should_speed = true
	# Boss waves (7 e 14): a cura VOLTA a funcionar, mas com 50% a menos que nos
	# rounds normais. O resto da lógica (heal/speed por HP, L3+ dá os dois,
	# atk speed) continua igual.
	var heal_mult: float = 0.5 if _is_boss_wave() else 1.0
	if should_heal and player.has_method("heal"):
		player.heal(heal_amount * heal_mult, true)
	if should_speed and player.has_method("apply_capivara_speed_buff"):
		player.apply_capivara_speed_buff(buff_speed_amount, buff_duration)
	if lvl >= 3 and player.has_method("apply_capivara_atk_speed_buff"):
		player.apply_capivara_atk_speed_buff(l3_atk_speed_amount, buff_duration)
	# Feedback: player pisca na cor do efeito; velocidade ganha seta subindo
	# (a cura já mostra o "+N" verde do heal()).
	var flash: Array[Color] = []
	if should_heal:
		flash.append(FLASH_HEAL)
	if should_speed:
		flash.append(FLASH_SPEED)
	if player.has_method("flash_pickup"):
		player.flash_pickup(flash)
	if should_speed and player is Node2D:
		_spawn_speed_arrow(player as Node2D)
	_play_pickup_sound()
	_play_pickup_anim(player as Node2D)


func _trigger_damage_explosion() -> void:
	_spent = true
	if collision != null:
		collision.set_deferred("disabled", true)
	if aoe_scene != null:
		var aoe: Node2D = aoe_scene.instantiate()
		var world: Node = get_tree().get_first_node_in_group("world")
		if world == null:
			world = get_tree().current_scene
		# Posição ANTES do add_child: a área solta as nuvens no _ready.
		aoe.position = (world as Node2D).to_local(global_position) if world is Node2D else global_position
		world.add_child(aoe)
	_play_explode_sound()
	_play_explode_anim()


func _play_pickup_anim(player: Node2D = null) -> void:
	# Achata (squash) → estica e voa um pouco na direção do player sumindo,
	# soltando esporos rosa/creme.
	_kill_anim_tweens()
	_spawn_spores(14, Vector2(0, -10), Vector2(5, 3), 48.0, SPORE_PINK, SPORE_CREAM, 0.65)
	if sprite == null:
		queue_free()
		return
	var drift := Vector2(0, -8)
	if player != null and is_instance_valid(player):
		drift += (player.global_position - global_position).limit_length(10.0)
	var t := create_tween()
	t.tween_property(sprite, "scale", Vector2(_base_scale.x * 1.3, _base_scale.y * 0.6), 0.08) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(sprite, "scale", Vector2(_base_scale.x * 0.7, _base_scale.y * 1.3), PICKUP_ANIM_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(sprite, "position", drift, PICKUP_ANIM_DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(self, "modulate:a", 0.0, PICKUP_ANIM_DURATION)
	if shadow != null:
		t.parallel().tween_property(shadow, "scale", Vector2.ZERO, PICKUP_ANIM_DURATION)
	t.tween_callback(queue_free)


# Seta ciano em pixel subindo acima do player (efeito de velocidade).
# Filha do player: acompanha ele correndo (o buff é justamente de velocidade).
func _spawn_speed_arrow(player: Node2D) -> void:
	# Pegou outro cogumelo com a seta ainda subindo: troca pela nova.
	var old: Node = player.get_node_or_null("SpeedArrow")
	if old != null:
		old.name = "SpeedArrowOld"
		old.queue_free()
	var arrow := Node2D.new()
	arrow.name = "SpeedArrow"
	var head := Polygon2D.new()
	head.polygon = PackedVector2Array([Vector2(0, -4), Vector2(4, 0), Vector2(1, 0),
		Vector2(1, 4), Vector2(-1, 4), Vector2(-1, 0), Vector2(-4, 0)])
	head.color = SPEED_ARROW_COLOR
	arrow.add_child(head)
	player.add_child(arrow)
	arrow.position = Vector2(13, -20)
	arrow.scale = Vector2(0.4, 0.4)
	var t := arrow.create_tween()
	t.tween_property(arrow, "scale", Vector2(1.2, 1.2), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(arrow, "position:y", arrow.position.y - 14.0, 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(arrow, "modulate:a", 0.0, 0.25).set_delay(0.35)
	t.tween_callback(arrow.queue_free)


func _play_explode_anim() -> void:
	# Cogumelo "explode": o sprite escala pra fora e desbota rápido + esporos lilás.
	_kill_anim_tweens()
	_spawn_spores(16, Vector2(0, -8), Vector2(5, 3), 52.0, SPORE_LILAC, SPORE_LILAC_DARK, 0.75)
	if sprite == null:
		queue_free()
		return
	var target_scale: Vector2 = sprite.scale * EXPLODE_SCALE_TARGET
	var t := create_tween().set_parallel(true)
	t.tween_property(sprite, "scale", target_scale, EXPLODE_ANIM_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 0.0, EXPLODE_ANIM_DURATION)
	t.chain().tween_callback(queue_free)


func _play_pickup_sound() -> void:
	if pickup_sound == null:
		return
	var p := AudioStreamPlayer2D.new()
	p.bus = &"SFX"
	p.stream = pickup_sound
	p.volume_db = -14.0
	p.pitch_scale = randf_range(0.95, 1.1)
	get_tree().current_scene.add_child(p)
	p.global_position = global_position
	p.play()
	var ref: AudioStreamPlayer2D = p
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if is_instance_valid(ref):
			ref.queue_free()
	)


func _play_explode_sound() -> void:
	if explode_sound == null:
		return
	var p := AudioStreamPlayer2D.new()
	p.bus = &"SFX"
	p.stream = explode_sound
	p.volume_db = explode_sound_volume_db
	p.pitch_scale = randf_range(0.95, 1.05)
	get_tree().current_scene.add_child(p)
	p.global_position = global_position
	p.play()
	var ref: AudioStreamPlayer2D = p
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(ref):
			ref.queue_free()
	)


func _capivara_level(player: Node) -> int:
	if player != null and player.has_method("get_upgrade_count"):
		return int(player.get_upgrade_count("capivara_joe"))
	return 1


func _player_hp_ratio(player: Node) -> float:
	if "max_hp" in player and "hp" in player and float(player.max_hp) > 0.0:
		return float(player.hp) / float(player.max_hp)
	return 1.0


func _is_boss_wave() -> bool:
	var wm := get_tree().get_first_node_in_group("wave_manager")
	if wm == null:
		return false
	var w: int = int(wm.get("wave_number"))
	return w == 7 or w == 14
