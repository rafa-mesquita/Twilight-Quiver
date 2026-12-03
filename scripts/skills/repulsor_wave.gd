class_name RepulsorWave
extends Node2D

# Onda do Repulsor (upgrade do ramo Arco/Ataque, irmão do Graviton):
# - One-shot: aplica o efeito inteiro em _ready() e depois só visual + queue_free
# - Empurra inimigos no raio pra LONGE do push_origin (posição do player no
#   disparo), não do centro da onda
# - cc_immune e inimigos mirando um tank_ally não são empurrados, mas tomam dano
# - Dano (se > 0) com trava por inimigo (DAMAGE_THROTTLE_SECONDS)

const WAVE_COLOR: Color = Color(0.78, 0.78, 0.82, 0.55)
const SILHOUETTE_SHADER: Shader = preload("res://shaders/silhouette.gdshader")
const DAMAGE_THROTTLE_META: StringName = &"repulsor_dmg_cd_until"
const DAMAGE_THROTTLE_SECONDS: float = 1.5
const DAMAGE_SOURCE_ID: String = "repulsor"
const WAVE_DURATION: float = 0.35
const WAVE_START_SCALE: float = 0.15
const WHITE_FLASH_FADE: float = 0.30
const WHITE_FLASH_COLOR: Color = Color(1.0, 1.0, 1.0, 0.45)

var radius: float = 45.0
var strength: float = 190.0
var damage: float = 0.0
var push_origin: Vector2 = Vector2.ZERO
var source: Node = null


func _ready() -> void:
	var pushed: Array[Node2D] = _apply_effect()
	_create_visuals(pushed)


func _apply_effect() -> Array[Node2D]:
	var pushed: Array[Node2D] = []
	var now: float = Time.get_ticks_msec() / 1000.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.is_queued_for_deletion():
			continue
		var e2d: Node2D = e
		if e2d.global_position.distance_to(global_position) > radius:
			continue
		# Empurrão: a partir do player. Perto demais do origin → cai pra direção
		# centro da onda → inimigo; se também ~0, não empurra.
		if _can_push(e2d) and e2d.has_method("apply_knockback"):
			var dir: Vector2 = Vector2.ZERO
			var from_origin: Vector2 = e2d.global_position - push_origin
			if from_origin.length() > 1.0:
				dir = from_origin.normalized()
			else:
				var from_center: Vector2 = e2d.global_position - global_position
				if from_center.length() > 0.001:
					dir = from_center.normalized()
			if dir != Vector2.ZERO:
				e2d.apply_knockback(dir, strength)
				pushed.append(e2d)
		if damage > 0.0 and e2d.has_method("take_damage"):
			_damage_enemy(e2d, now)
	return pushed


func _can_push(e: Node2D) -> bool:
	if e.is_in_group("cc_immune"):
		return false
	# Mago mira no tank_ally a qualquer distância (prioridade incondicional), então
	# empurrar não tira a atenção do tanque. Sem isso, com Claudio/Verde vivos
	# nenhum mago era empurrado.
	if e is MageEnemy:
		return true
	if "current_target" in e:
		var t = e.current_target
		if t != null and is_instance_valid(t) and (t is Node) and (t as Node).is_in_group("tank_ally"):
			return false
	return true


func _damage_enemy(e: Node2D, now: float) -> void:
	# Trava por inimigo: ondas sobrepostas não acumulam dano.
	var cd_until: float = float(e.get_meta(DAMAGE_THROTTLE_META, 0.0))
	if now < cd_until:
		return
	e.set_meta(DAMAGE_THROTTLE_META, now + DAMAGE_THROTTLE_SECONDS)
	# Source pode ter sido liberado (player morto): normaliza uma vez.
	var src: Node = source if is_instance_valid(source) else null
	var dmg: float = damage
	if src != null and src.has_method("roll_crit"):
		var crit: Dictionary = src.roll_crit()
		if bool(crit.get("crit", false)):
			dmg *= float(crit.get("mult", 1.0))
			CritFeedback.mark_next_hit_crit(e)
	var was_alive: bool = (not ("hp" in e)) or float(e.hp) > 0.0
	e.take_damage(dmg)
	if src != null and src.has_method("notify_damage_dealt"):
		src.notify_damage_dealt(dmg)
	if src != null and src.has_method("notify_damage_dealt_by_source"):
		src.notify_damage_dealt_by_source(dmg, DAMAGE_SOURCE_ID)
	if was_alive and src != null and src.has_method("notify_kill_by_source"):
		if ("hp" in e) and float(e.hp) <= 0.0:
			src.notify_kill_by_source(DAMAGE_SOURCE_ID)


func _create_visuals(pushed: Array[Node2D]) -> void:
	# Anel cinza que EXPANDE do centro até o raio e some.
	var ring := Line2D.new()
	ring.width = 1.8
	ring.default_color = WAVE_COLOR
	ring.closed = true
	var segs: int = 28
	for i in segs:
		var ang: float = TAU * float(i) / float(segs)
		ring.add_point(Vector2(cos(ang), sin(ang)) * radius)
	ring.z_as_relative = false
	ring.z_index = 0
	ring.scale = Vector2(WAVE_START_SCALE, WAVE_START_SCALE)
	add_child(ring)
	for e in pushed:
		_spawn_white_flash(e)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2.ONE, WAVE_DURATION)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, WAVE_DURATION)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)


func _spawn_white_flash(target: Node2D) -> void:
	# Silhueta branca curta via shader silhouette (mesma técnica do Graviton).
	var src_sprite: Node2D = _find_sprite_in(target)
	if src_sprite == null:
		return
	var sil := Sprite2D.new()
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
