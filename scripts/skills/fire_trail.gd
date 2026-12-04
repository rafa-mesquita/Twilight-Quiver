extends Area2D

# Cada segmento liga dois pontos do caminho da flecha. A área de dano fica
# centrada no ponto de chegada, enquanto as brasas se apagam ao longo do trajeto.

const LIFETIME: float = 2.0
const FADE_DURATION: float = 1.4
const TICK_INTERVAL: float = 0.5
const EMBER_WIDTH: float = 1.2
const GLOW_OUTER := Color(0.98, 0.39, 0.16, 0.12)
const GLOW_INNER := Color(1.0, 0.49, 0.23, 0.26)
const EMBER_COLOR := Color("eb8947")
const HOT_COLOR := Color("ffc47e")
const SMOKE_COLOR := Color("bbb0b1")
const SMOKE_DURATION := 1.1

@export var damage_per_second: float = 4.0
var start_offset: Vector2 = Vector2.ZERO:
	set(value):
		start_offset = value
		_variation = hash(global_position.floor())
		if not start_offset.is_zero_approx() and posmod(_variation >> 8, 5) == 0:
			var smoke := create_tween()
			smoke.tween_interval(0.08 + float(posmod(_variation, 4)) * 0.04)
			smoke.tween_property(self, "_smoke_progress", 1.0, SMOKE_DURATION)
		queue_redraw()

var _variation: int = 0
var _smoke_progress: float = 0.0:
	set(value):
		_smoke_progress = value
		queue_redraw()
var _enemies_inside: Array[Node] = []
var _life_remaining: float = LIFETIME
var _tick_accum: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	var tw := create_tween()
	tw.tween_interval(LIFETIME - FADE_DURATION)
	tw.tween_property(self, "modulate:a", 0.0, FADE_DURATION)


func _draw() -> void:
	var ember := start_offset * (0.23 + float(posmod(_variation, 6)) * 0.095)
	if _smoke_progress > 0.0 and _smoke_progress < 1.0:
		_draw_smoke(ember)
	_draw_stroke(5.6, GLOW_OUTER)
	_draw_stroke(3.1, GLOW_INNER)
	_draw_stroke(EMBER_WIDTH, EMBER_COLOR)
	if start_offset.is_zero_approx():
		return
	# Desloca as brasas em cada trecho para variar a borda e os pontos de brilho.
	var axis := start_offset.normalized()
	var side := axis.orthogonal()
	if _variation % 2 == 0:
		side = -side
	var ember_glow := ember + side * 1.6
	draw_line(ember_glow - axis * 1.5, ember_glow + axis * 2.0, GLOW_INNER, 2.0)
	draw_line(ember - axis, ember + axis * 1.5 + side, EMBER_COLOR, 1.5)
	draw_rect(Rect2((ember + side).floor(), Vector2.ONE), HOT_COLOR)
	draw_rect(Rect2((start_offset * 0.76 - side * 1.3).floor(), Vector2.ONE), EMBER_COLOR)


func _draw_smoke(origin: Vector2) -> void:
	var progress := _smoke_progress
	var opacity := smoothstep(0.0, 0.2, progress) * (1.0 - progress) * 0.43
	var drift := float(posmod(_variation >> 4, 7) - 3)
	var center := (origin + Vector2(drift * progress, -1.6 - progress * 12.0)).round()
	var radius := 1.3 + progress * 2.5
	draw_circle(center + Vector2(-0.8, -0.8), radius, Color(SMOKE_COLOR, opacity * 0.5))
	draw_circle(center + Vector2(0.9, -0.1), radius * 0.74, Color(SMOKE_COLOR, opacity * 0.45))
	draw_circle(center, radius * 0.7, Color(SMOKE_COLOR, opacity))


func _draw_stroke(width: float, color: Color) -> void:
	if not start_offset.is_zero_approx():
		draw_line(start_offset, Vector2.ZERO, color, width)
	# A ponta redonda cobre a junção quando a flecha muda de direção.
	draw_circle(Vector2.ZERO, width * 0.5, color)


func _process(delta: float) -> void:
	_life_remaining -= delta
	if _life_remaining <= 0.0:
		queue_free()
		return
	_tick_accum += delta
	while _tick_accum >= TICK_INTERVAL:
		_tick_accum -= TICK_INTERVAL
		_apply_tick()


func _apply_tick() -> void:
	var amount: float = damage_per_second * TICK_INTERVAL
	var p_for_crit := get_tree().get_first_node_in_group("player")
	for enemy in _enemies_inside.duplicate():
		if not is_instance_valid(enemy):
			_enemies_inside.erase(enemy)
			continue
		if enemy.has_method("take_damage"):
			var was_alive_ft: bool = (not ("hp" in enemy)) or float(enemy.hp) > 0.0
			var dmg_ft: float = amount
			# Crit roll por tick (DoT, mín +1 bônus).
			if p_for_crit != null and p_for_crit.has_method("roll_crit_dot"):
				var crit_ft: Dictionary = p_for_crit.roll_crit_dot(dmg_ft)
				dmg_ft = float(crit_ft.get("dmg", dmg_ft))
				if bool(crit_ft.get("crit", false)):
					CritFeedback.mark_next_hit_crit(enemy)
			enemy.take_damage(dmg_ft)
			_notify_player_dmg_kill(dmg_ft, "fire_arrow", was_alive_ft, enemy)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("enemy") and not body in _enemies_inside:
		_enemies_inside.append(body)


func _on_body_exited(body: Node) -> void:
	_enemies_inside.erase(body)


func _notify_player_dmg_kill(amount: float, source_id: String, was_alive: bool, target: Node) -> void:
	if not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return
	if p.has_method("notify_damage_dealt_by_source"):
		p.notify_damage_dealt_by_source(amount, source_id)
	if was_alive and p.has_method("notify_kill_by_source"):
		var killed: bool = ("hp" in target) and float(target.hp) <= 0.0
		if killed:
			p.notify_kill_by_source(source_id)
