class_name Structure
extends Node2D

# Base das estruturas compráveis (torre, obelisco, barricada, estandarte, glacial,
# fonte). Cuida do que é igual em todas: vida, flash/número/efeito de dano, barra
# de vida, aviso de "sob ataque" no HUD, virar escombro e revive(). Cada estrutura
# implementa só o comportamento, pelos ganchos _structure_process / _on_destroyed /
# _on_revived / _extra_target_groups.
# Subclasses que sobrescrevem _ready DEVEM chamar super._ready().

signal tower_attacked(tower: Node2D)
signal tower_destroyed(tower: Node2D)

@export var max_hp: float = 300.0
@export var damage_effect_scene: PackedScene
@export var damage_number_scene: PackedScene
@export var kill_effect_scene: PackedScene
# Sons opcionais (null = mudo): ao levar dano e ao virar escombro.
@export var hit_sound: AudioStream
@export var hit_sound_volume_db: float = -18.0
@export_range(0, 1000, 1) var hit_sound_interval_msec: int = 250
@export var hit_sound_bus: StringName = &"SFX"
@export var hit_sound_on_destroy: bool = false
@export var destroy_sound: AudioStream
@export var destroy_sound_volume_db: float = -10.0

const BODY_CENTER_OFFSET: Vector2 = Vector2(0, -38)
const SPRITE_SCALE: Vector2 = Vector2(1.15, 1.15)
const BAT_OBSTACLE_LAYER: int = 5

# Contrato da cena: toda estrutura precisa de um filho AnimatedSprite2D com as
# animações `idle` e `broken` (HpBar é opcional).
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hp_bar: Node2D = get_node_or_null("HpBar")

var hp: float
var _flash_tween: Tween
# Animações de desabar (_destroy) e de ressurgir (revive).
const DESTROY_ANIM_TIME: float = 0.4
const REVIVE_ANIM_TIME: float = 0.5
var _anim_tween: Tween
var _shake_tween: Tween
# Estado "quebrada": ao morrer, a estrutura NÃO some — vira escombro (sprite
# quebrado) até o wave_manager chamar revive() após o delay.
var is_dead: bool = false
var _last_hit_sound_msec: int = -100000
# Nível 1..MAX_LEVEL. Pode ser setado antes do add_child (o _ready aplica a tabela).
const MAX_LEVEL: int = 3
var level: int = 1
# Escala do sprite definida na cena (padrão SPRITE_SCALE). Guardada no _ready pra
# escombro/revive voltarem pro tamanho da cena (o Estandarte é menor que as outras).
var _sprite_scale: Vector2 = SPRITE_SCALE


func _ready() -> void:
	_join_target_groups()
	_set_bat_blocking(true)
	if sprite != null:
		_sprite_scale = sprite.scale
	level = clampi(level, 1, MAX_LEVEL)
	_apply_level_table()
	hp = max_hp
	if hp_bar != null:
		hp_bar.set_ratio(1.0)
		hp_bar.visible = true
	# Conecta no HUD pra notificar quando levar hit (indicator off-screen).
	tower_attacked.connect(_notify_hud_attacked)
	# Crepúsculo: sombra projetada que segue o sol (se o DayCycle existir).
	DayCycle.register_structure(self)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_structure_process(delta)


# ---------- Ganchos das estruturas ----------

# Comportamento por frame enquanto de pé (não roda no escombro nem no fantasma
# da colocação, que fica com process_mode DISABLED).
func _structure_process(_delta: float) -> void:
	pass


func _on_destroyed() -> void:
	pass


# Pode rodar mais de uma vez (o wave_manager revive no início do round), então
# deve ser idempotente: não criar nós nem conectar sinais aqui.
func _on_revived() -> void:
	pass


# Grupos de alvo além de "structure"/"ally" (ex: barricada entra em "taunt").
# Todos saem no escombro e voltam no revive.
func _extra_target_groups() -> Array[String]:
	return []


# Tabela de stats por nível: Array de Dictionary (índice 0 = nível 1). A chave
# "max_hp" é aplicada aqui; o resto o gancho _apply_level lê. [] = sem mudança.
func _level_table() -> Array:
	return []


func _apply_level(_stats: Dictionary) -> void:
	pass


func _apply_level_table() -> void:
	var table: Array = _level_table()
	if table.is_empty():
		return
	var stats: Dictionary = table[clampi(level, 1, table.size()) - 1]
	if stats.has("max_hp"):
		max_hp = float(stats["max_hp"])
	_apply_level(stats)


# Sobe/define o nível: aplica a tabela e cura cheio. No escombro, reconstrói.
func set_level(n: int) -> void:
	level = clampi(n, 1, MAX_LEVEL)
	# Antes do _ready os @onready das subclasses ainda são null: só guarda o nível,
	# o _ready aplica a tabela.
	if not is_node_ready():
		return
	_apply_level_table()
	if is_dead:
		revive()
		return
	hp = max_hp
	if hp_bar != null:
		hp_bar.set_ratio(1.0)


func heal(amount: float) -> void:
	if is_dead or hp <= 0.0:
		return
	hp = minf(hp + amount, max_hp)
	if hp_bar != null:
		hp_bar.set_ratio(hp / max_hp)


# ---------- Vida / escombro ----------

func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	if hp_bar != null:
		hp_bar.set_ratio(hp / max_hp)
		hp_bar.visible = true
	_flash_damage()
	_spawn_damage_effect()
	_spawn_damage_number(amount)
	var now: int = Time.get_ticks_msec()
	if (hp > 0.0 or hit_sound_on_destroy) and now - _last_hit_sound_msec >= hit_sound_interval_msec:
		_last_hit_sound_msec = now
		_play_sound(hit_sound, hit_sound_volume_db, 0.08, null, hit_sound_bus)
	tower_attacked.emit(self)
	if hp <= 0.0:
		_destroy()


func _destroy() -> void:
	if is_dead:
		return
	is_dead = true
	tower_destroyed.emit(self)
	_play_sound(destroy_sound, destroy_sound_volume_db)
	# Mantém a colisão terrestre do escombro; morcegos passam por cima.
	_set_bat_blocking(false)
	if hp_bar != null:
		hp_bar.visible = false
	_leave_target_groups()
	_on_destroyed()
	# Múltiplas explosões espalhadas pra um efeito mais dramático.
	if kill_effect_scene != null:
		for i in 6:
			var fx := kill_effect_scene.instantiate()
			_get_world().add_child(fx)
			var off := Vector2(randf_range(-22.0, 22.0), randf_range(-65.0, -8.0))
			fx.global_position = global_position + off
			if fx is Node2D:
				(fx as Node2D).scale = Vector2.ONE * randf_range(0.7, 1.3)
	# Troca o sprite pra arte quebrada (mesmo offset/scale → alinha com a base).
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if sprite != null:
		sprite.modulate = Color.WHITE
		sprite.play(&"broken")
		_play_destroy_anim()


# Desabando: o escombro bate no chão achatado e tremendo, e assenta.
func _play_destroy_anim() -> void:
	_kill_anim_tween()
	sprite.position = Vector2.ZERO
	sprite.scale = Vector2(_sprite_scale.x * 1.15, _sprite_scale.y * 0.75)
	_anim_tween = create_tween()
	_anim_tween.tween_property(sprite, "scale", _sprite_scale, DESTROY_ANIM_TIME) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# Tremida lateral que vai morrendo (tween separado, roda junto com o de escala).
	_shake_tween = create_tween()
	var step := DESTROY_ANIM_TIME / 6.0
	for i in 5:
		var side := 1.0 if i % 2 == 0 else -1.0
		_shake_tween.tween_property(sprite, "position:x", 2.0 * side * (1.0 - i / 5.0), step)
	_shake_tween.tween_property(sprite, "position:x", 0.0, step)


# Ressurgindo: brota do chão (achatado → esticado → normal) brilhando, com poeira.
func _play_revive_anim() -> void:
	_kill_anim_tween()
	sprite.position = Vector2.ZERO
	sprite.scale = Vector2(_sprite_scale.x * 1.3, _sprite_scale.y * 0.1)
	sprite.modulate = Color(1.8, 1.8, 1.6, 1.0)
	_anim_tween = create_tween()
	_anim_tween.tween_property(sprite, "scale", _sprite_scale, REVIVE_ANIM_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.parallel().tween_property(sprite, "modulate", Color.WHITE, REVIVE_ANIM_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Poeira no pé (fumaça da explosão em tamanho pequeno).
	if kill_effect_scene != null:
		for i in 4:
			var fx := kill_effect_scene.instantiate()
			_get_world().add_child(fx)
			fx.global_position = global_position + Vector2(-21.0 + 14.0 * i + randf_range(-3.0, 3.0), randf_range(-6.0, 2.0))
			if fx is Node2D:
				(fx as Node2D).scale = Vector2.ONE * randf_range(0.4, 0.55)


func _kill_anim_tween() -> void:
	for t in [_anim_tween, _shake_tween]:
		if t != null and (t as Tween).is_valid():
			(t as Tween).kill()


# Reconstrói no lugar (chamado pelo wave_manager após o delay de respawn, ou no
# início do round). Volta a agir e a ser alvo, HP cheio.
func revive() -> void:
	is_dead = false
	hp = max_hp
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if sprite != null:
		sprite.play(&"idle")
		_play_revive_anim()
	if hp_bar != null:
		hp_bar.set_ratio(1.0)
		hp_bar.visible = true
	_join_target_groups()
	_set_bat_blocking(true)
	_on_revived()


func _set_bat_blocking(blocking: bool) -> void:
	var body := get_node_or_null("Body") as StaticBody2D
	if body != null:
		body.set_collision_layer_value.call_deferred(BAT_OBSTACLE_LAYER, blocking)


func _join_target_groups() -> void:
	for g in _target_groups():
		if not is_in_group(g):
			add_to_group(g)


func _leave_target_groups() -> void:
	for g in _target_groups():
		remove_from_group(g)


func _target_groups() -> Array[String]:
	var groups: Array[String] = ["structure", "ally"]
	groups.append_array(_extra_target_groups())
	return groups


# ---------- Helpers pras estruturas que atacam ----------

# Inimigo vivo mais próximo de `origin` dentro de `max_range`, ignorando os de
# `exclude`, aliados (tank/decoy no grupo enemy) e bosses com escudo.
func _nearest_enemy(origin: Vector2, max_range: float, exclude: Array = []) -> Node2D:
	var best: Node2D = null
	var best_dist: float = max_range
	for e in get_tree().get_nodes_in_group("enemy"):
		if not _is_valid_enemy(e) or exclude.has(e):
			continue
		var d: float = (e as Node2D).global_position.distance_to(origin)
		if d <= best_dist:
			best = e
			best_dist = d
	return best


# Todos os inimigos vivos a até `radius` de `origin`.
func _enemies_within(origin: Vector2, radius: float) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if _is_valid_enemy(e) and (e as Node2D).global_position.distance_to(origin) <= radius:
			out.append(e)
	return out


func _is_valid_enemy(e: Node) -> bool:
	if not is_instance_valid(e) or not (e is Node2D):
		return false
	if e.is_queued_for_deletion() or e.is_in_group("ally") or e.is_in_group("boss_shielded"):
		return false
	if not e.has_method("take_damage"):
		return false
	return not ("hp" in e and float(e.hp) <= 0.0)


# Dano direto creditado no painel de dano (TAB) sob `source_id`.
func _deal_damage(target: Node, amount: float, source_id: String) -> void:
	var p := get_tree().get_first_node_in_group("player")
	# Atributo Dano do player vale pras estruturas (igual aos pets).
	amount *= _player_damage_mult()
	var was_alive: bool = (not ("hp" in target)) or float(target.hp) > 0.0
	target.take_damage(amount)
	if p == null:
		return
	if p.has_method("notify_damage_dealt_by_source"):
		p.notify_damage_dealt_by_source(amount, source_id)
	if was_alive and is_instance_valid(target) and ("hp" in target) and float(target.hp) <= 0.0 and p.has_method("notify_kill_by_source"):
		p.notify_kill_by_source(source_id)


# Multiplicador do atributo Dano do player (arrow_damage_multiplier, o mesmo
# que os pets usam). Lido na hora de cada golpe/disparo. Sem player → 1.0.
func _player_damage_mult() -> float:
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if p != null and "arrow_damage_multiplier" in p:
		return float(p.arrow_damage_multiplier)
	return 1.0


# ---------- Feedback de dano ----------

func _notify_hud_attacked(_tower: Node2D) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("notify_tower_attacked"):
		hud.notify_tower_attacked(self)


func _flash_damage() -> void:
	if sprite == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = Color(1.5, 0.3, 0.3, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)


func _spawn_damage_effect() -> void:
	if damage_effect_scene == null:
		return
	var fx := damage_effect_scene.instantiate()
	_get_world().add_child(fx)
	fx.global_position = global_position + BODY_CENTER_OFFSET


func _spawn_damage_number(amount: float) -> void:
	if damage_number_scene == null:
		return
	var num := damage_number_scene.instantiate()
	num.amount = int(round(amount))
	num.position = global_position + Vector2(0, -90)
	get_tree().current_scene.add_child(num)


# Se houver alvo, o som acompanha o nó e sai junto com ele.
func _play_sound(stream: AudioStream, volume_db: float, pitch_jitter: float = 0.08, target: Node2D = null, bus: StringName = &"SFX") -> void:
	if stream == null or not is_inside_tree():
		return
	var p := AudioStreamPlayer2D.new()
	p.bus = bus
	if bus != &"SFX":
		# O modo Sample dos exports Web não passa pelos efeitos do canal.
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	if target != null:
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		target.add_child(p)
	else:
		_get_world().add_child(p)
		p.global_position = global_position + BODY_CENTER_OFFSET
	p.finished.connect(p.queue_free)
	p.play()


func _get_world() -> Node:
	var w := get_tree().get_first_node_in_group("world")
	return w if w != null else get_tree().current_scene
