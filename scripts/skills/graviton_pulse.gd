extends Node2D

# Pulso gravitacional do Graviton (upgrade do ramo Arco/Ataque):
# - Aplica SlowDebuff em todos os inimigos na área
# - Puxa levemente os inimigos pro centro (gravidade leve)
# - Após `lifetime`, se `explosion_damage > 0` (lv3+), causa dano AoE no fim
# - Visual: contorno do alcance, ondas convergentes e flash branco
#   pulsante nos inimigos sendo puxados

@export var radius: float = 60.0
@export var lifetime: float = 3.0
@export var slow_factor: float = 0.7  # 0.7 = 30% slow
@export var pull_strength: float = 30.0  # px/s puxados pro centro
@export var explosion_damage: float = 0.0  # 0 = sem explosão (lv1/lv2)
@export var source: Node = null  # quem criou o pulso (player) — pra notify_damage_dealt

const FIELD_MASK_SHADER: Shader = preload("res://shaders/graviton_fields.gdshader")
const FIELD_COMPOSITOR: NodePath = ^"GravitonFields"
const FIELD_SEGMENTS: int = 48
# Canais da máscara aditiva: vermelho = preenchimento, verde = contorno, azul = ondas.
const FIELD_FILL: Color = Color(1, 0, 0, 0.05)
const RIM_GLOW: Color = Color(0, 1, 0, 0.065)
const RIM_COLOR: Color = Color(0, 1, 0, 0.22)
const WAVE_COLOR: Color = Color(0, 0, 1, 0.10)
const EXPLOSION_COLOR: Color = Color(0, 1, 0, 0.26)
const SILHOUETTE_SHADER: Shader = preload("res://shaders/silhouette.gdshader")
# Ondas: novo ring expandido a cada WAVE_SPAWN_INTERVAL, dura WAVE_EXPAND_DURATION.
const WAVE_SPAWN_INTERVAL: float = 0.55
const WAVE_EXPAND_DURATION: float = 1.10
# Flash branco nos inimigos: silhueta nova spawnada periodicamente, faz pulse.
const WHITE_FLASH_INTERVAL: float = 0.35
const WHITE_FLASH_FADE: float = 0.30
const WHITE_FLASH_COLOR: Color = Color(1.0, 1.0, 1.0, 0.35)
# Throttle global por inimigo: cada enemy só pode levar dano de explosão
# graviton uma vez a cada DAMAGE_THROTTLE_SECONDS, independente de quantos
# pulsos sobrepostos terminem em cima dele (volley/ataques em sequência).
const DAMAGE_THROTTLE_META: StringName = &"graviton_dmg_cd_until"
const DAMAGE_THROTTLE_SECONDS: float = 3.0

static var _mask_material := CanvasItemMaterial.new()

var _elapsed: float = 0.0
var _affected: Dictionary = {}  # enemy → SlowDebuff (pra refresh)
var _flash_timers: Dictionary = {}  # enemy → segundos restantes até próximo flash
var _wave_accum: float = 0.0
var _field_visual: Polygon2D


func _ready() -> void:
	set_notify_transform(true)
	visibility_changed.connect(_sync_visual_visibility)
	# O mundo ainda pode estar adicionando este pulso à árvore.
	_create_visuals.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_instance_valid(_field_visual):
		_field_visual.global_transform = global_transform


func _exit_tree() -> void:
	if is_instance_valid(_field_visual):
		_field_visual.queue_free()


func _sync_visual_visibility() -> void:
	if is_instance_valid(_field_visual):
		_field_visual.visible = is_visible_in_tree()


func _create_visuals() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var world := get_parent()
	var compositor := world.get_node_or_null(FIELD_COMPOSITOR) as CanvasGroup
	if compositor == null:
		_mask_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_mask_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		compositor = CanvasGroup.new()
		compositor.name = FIELD_COMPOSITOR.get_concatenated_names()
		compositor.z_as_relative = false
		compositor.z_index = 1
		var mask_material := ShaderMaterial.new()
		mask_material.shader = FIELD_MASK_SHADER
		compositor.material = mask_material
		world.add_child(compositor)

	var pts := PackedVector2Array()
	for i in FIELD_SEGMENTS:
		var ang: float = TAU * float(i) / float(FIELD_SEGMENTS)
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	_field_visual = Polygon2D.new()
	_field_visual.color = FIELD_FILL
	_field_visual.polygon = pts
	_field_visual.material = _mask_material
	compositor.add_child(_field_visual)
	_field_visual.global_transform = global_transform
	_sync_visual_visibility()
	_field_visual.add_child(_make_ring(4.8, RIM_GLOW))
	_field_visual.add_child(_make_ring(1.8, RIM_COLOR))
	_spawn_wave()


func _process(delta: float) -> void:
	if _field_visual == null:
		return
	_elapsed += delta
	if _elapsed >= lifetime:
		_finish()
		return
	# Spawna ondas concêntricas em intervalos pra simular propagação.
	_wave_accum += delta
	if _wave_accum >= WAVE_SPAWN_INTERVAL:
		_wave_accum -= WAVE_SPAWN_INTERVAL
		_spawn_wave()
	_apply_field(delta)


func _make_ring(width: float, color: Color) -> Line2D:
	var ring := Line2D.new()
	ring.width = width
	ring.default_color = color
	ring.closed = true
	ring.antialiased = true
	ring.points = _field_visual.polygon
	ring.material = _mask_material
	return ring


func _spawn_wave() -> void:
	# A onda converge da borda para o centro, seguindo a direção do puxão.
	var ring := _make_ring(1.8, WAVE_COLOR)
	_field_visual.add_child(ring)
	# Começa no raio cheio (scale 1) e encolhe quase ao centro (scale ~0.05).
	var target_scale := Vector2(0.05, 0.05)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", target_scale, WAVE_EXPAND_DURATION)\
		.set_trans(Tween.TRANS_LINEAR)
	tw.tween_property(ring, "modulate:a", 0.0, WAVE_EXPAND_DURATION)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(ring.queue_free)


func _apply_field(delta: float) -> void:
	# Itera inimigos no raio. Aplica/refresca slow + puxa pro centro + flash branco.
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.is_queued_for_deletion():
			continue
		var e2d: Node2D = e
		var to_center: Vector2 = global_position - e2d.global_position
		var dist: float = to_center.length()
		if dist > radius:
			# Saiu da área: limpa tracking (flashes existentes auto-fadem).
			if _affected.has(e):
				_affected.erase(e)
			if _flash_timers.has(e):
				_flash_timers.erase(e)
			continue
		# CC immune: skip slow + pull (mas continua sofrendo dano da explosão final).
		if e.is_in_group("cc_immune"):
			continue
		# Garante slow ativo no inimigo dentro do campo.
		if not _affected.has(e):
			_apply_slow_to(e)
		# Pull leve pro centro (skip se já no centro pra evitar jitter).
		if dist > 4.0:
			var dir: Vector2 = to_center / dist
			e2d.global_position += dir * pull_strength * delta
		# Flash branco pulsante: spawna silhueta nova a cada WHITE_FLASH_INTERVAL,
		# e cada uma fade rapidinho — dá efeito "respirando" branco.
		var t: float = _flash_timers.get(e, 0.0)
		t -= delta
		if t <= 0.0:
			_spawn_white_flash(e2d)
			t = WHITE_FLASH_INTERVAL
		_flash_timers[e] = t


func _apply_slow_to(target: Node) -> void:
	for child in target.get_children():
		if child is CurseDebuff:
			_affected[target] = child
			return
		if child is SlowDebuff:
			(child as SlowDebuff).refresh(lifetime, slow_factor)
			_affected[target] = child
			return
	var deb := SlowDebuff.new()
	deb.duration = lifetime
	deb.slow_factor = slow_factor
	target.add_child(deb)
	_affected[target] = deb


func _spawn_white_flash(target: Node2D) -> void:
	# Campos sobrepostos compartilham o mesmo flash em cada inimigo.
	if target.has_node(^"GravitonFlash"):
		return
	var src_sprite: Node2D = _find_sprite_in(target)
	if src_sprite == null:
		return
	var sil := Sprite2D.new()
	sil.name = &"GravitonFlash"
	if src_sprite is AnimatedSprite2D:
		var anim_sp: AnimatedSprite2D = src_sprite
		if anim_sp.sprite_frames == null:
			return
		var tex := anim_sp.sprite_frames.get_frame_texture(anim_sp.animation, anim_sp.frame)
		if tex == null:
			return
		sil.texture = tex
		sil.flip_h = anim_sp.flip_h
		sil.offset = anim_sp.offset
		sil.scale = anim_sp.scale
	elif src_sprite is Sprite2D:
		var st: Sprite2D = src_sprite
		sil.texture = st.texture
		sil.flip_h = st.flip_h
		sil.offset = st.offset
		sil.scale = st.scale
	else:
		return
	sil.position = src_sprite.position
	var mat := ShaderMaterial.new()
	mat.shader = SILHOUETTE_SHADER
	sil.material = mat
	sil.modulate = WHITE_FLASH_COLOR
	sil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sil.z_index = 4
	target.add_child(sil)
	var tw := sil.create_tween()
	tw.tween_property(sil, "modulate:a", 0.0, WHITE_FLASH_FADE)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(sil.queue_free)


func _find_sprite_in(node: Node) -> Node2D:
	for child in node.get_children():
		if child is AnimatedSprite2D or child is Sprite2D:
			return child as Node2D
	return null


func _finish() -> void:
	if explosion_damage > 0.0:
		_explode()
	var tw := create_tween()
	tw.tween_property(_field_visual, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)
	set_process(false)


func _explode() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.is_queued_for_deletion():
			continue
		if not e.has_method("take_damage"):
			continue
		if (e as Node2D).global_position.distance_to(global_position) > radius:
			continue
		# Throttle por inimigo: skip se ainda em cooldown da última explosão.
		var cd_until: float = float(e.get_meta(DAMAGE_THROTTLE_META, 0.0))
		if now < cd_until:
			continue
		e.set_meta(DAMAGE_THROTTLE_META, now + DAMAGE_THROTTLE_SECONDS)
		var dmg_gv: float = explosion_damage
		# Crit roll por inimigo da explosão.
		if source != null and source.has_method("roll_crit"):
			var crit_gv: Dictionary = source.roll_crit()
			if bool(crit_gv.get("crit", false)):
				dmg_gv *= float(crit_gv.get("mult", 1.0))
				CritFeedback.mark_next_hit_crit(e)
		var was_alive_gv: bool = (not ("hp" in e)) or float(e.hp) > 0.0
		e.take_damage(dmg_gv)
		if source != null and source.has_method("notify_damage_dealt"):
			source.notify_damage_dealt(dmg_gv)
		if source != null and source.has_method("notify_damage_dealt_by_source"):
			source.notify_damage_dealt_by_source(dmg_gv, "graviton")
		if was_alive_gv and source != null and source.has_method("notify_kill_by_source"):
			var killed_gv: bool = ("hp" in e) and float(e.hp) <= 0.0
			if killed_gv:
				source.notify_kill_by_source("graviton")
	# O anel de explosão usa o mesmo limite de opacidade dos campos.
	var burst := _make_ring(3.6, EXPLOSION_COLOR)
	_field_visual.get_parent().add_child(burst)
	burst.global_transform = _field_visual.global_transform
	var tw := burst.create_tween().set_parallel(true)
	tw.tween_property(burst, "scale", Vector2(1.5, 1.5), 0.30)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(burst, "modulate:a", 0.0, 0.30)
	tw.chain().tween_callback(burst.queue_free)
