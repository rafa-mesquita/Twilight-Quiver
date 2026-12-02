extends Area2D

# Pickup de gold dropado por inimigo. Player anda por cima e coleta.
# Origem do node fica no chão (pra Y-sort com player/inimigos), visual fica acima.
# Dura `lifetime` segundos; nos últimos `blink_warn_duration` segundos pisca pra avisar.

@export var value: int = 1
@export var bob_amplitude: float = 1.5
@export var bob_speed: float = 4.0
@export var pickup_sound: AudioStream
@export var lifetime: float = 9.5
@export var blink_warn_duration: float = 2.5

const VISUAL_OFFSET_Y: float = -6.0
# Hop inicial: parábola que decai durante HOP_DURATION segundos.
const HOP_HEIGHT: float = 8.0
const HOP_DURATION: float = 0.4
# Imã de Gold (upgrade): velocidade da perseguição contínua durante a wave.
# Diferente do magnet de fim-de-wave que usa tween fixo de 0.55s.
const MAGNET_PULL_SPEED: float = 130.0
# Raio do magnet — só puxa moedas dentro deste range. Antes puxava do mapa
# inteiro, o que removia decisão tática de "andar até a moeda".
const MAGNET_RADIUS: float = 110.0
# Shader que substitui RGB por branco preservando alpha — usado pro blink final.
const SILHOUETTE_SHADER: Shader = preload("res://shaders/silhouette.gdshader")

@onready var visual: Node2D = $Visual
@onready var sprite: AnimatedSprite2D = $Visual/Sprite

var _elapsed: float = 0.0
var _bob_phase: float = 0.0
var _picked: bool = false
# Travada (wave 21 boss duplo): não expira nem é coletável até o magnet de fim
# de wave liberar. magnet_to_player ignora isso — é a liberação intencional.
var _locked: bool = false
var _silhouette_mat: ShaderMaterial
# Cache lazy do player pra checar `has_gold_magnet` sem buscar no group todo frame.
var _player_ref: Node2D = null
# Indicador de oclusão (bolinha em z_index 100) — guardado pra trocar cor/pulse
# durante o blink de aviso (sem ele, o aviso ficaria escondido pelo dourado).
var _indicator: Polygon2D = null
var _indicator_pulse_tween: Tween = null
var _warn_active: bool = false
const INDICATOR_BASE_COLOR: Color = Color(1.0, 0.85, 0.35, 1.0)
const INDICATOR_WARN_COLOR: Color = Color(1.0, 0.25, 0.2, 1.0)
# Chuva de Coins L3: pulso amarelo ao coletar moeda aplica slow nos inimigos
# numa área. Duração e slow_factor seguem spec do excalidraw (~3s, slow forte).
const SLOW_PULSE_RADIUS: float = 90.0
const SLOW_PULSE_DURATION: float = 1.0
const SLOW_PULSE_FACTOR: float = 0.4  # 0.4 = 60% slow
# Tempo que o ring leva pra expandir até o raio máximo. Slow é aplicado
# progressivamente conforme o pulso alcança cada inimigo (não tudo de uma vez).
const SLOW_PULSE_EXPAND_DURATION: float = 1.2
const SLOW_PULSE_VISUAL_COLOR: Color = Color(1.0, 0.92, 0.35, 0.35)
const SLOW_PULSE_LINE_WIDTH: float = 1.0
const SLOW_PULSE_SEGMENTS: int = 32


func _ready() -> void:
	add_to_group("gold")
	# freeze_immune: durante o Time Freeze (Q do Gelo L4) a moeda continua ativa —
	# magnet + body_entered seguem funcionando, então dá pra pegar coins no congelado.
	add_to_group("freeze_immune")
	body_entered.connect(_on_body_entered)
	# Phase inicial random pra moedas dropadas no mesmo instante não pulsarem em sync.
	_bob_phase = randf() * TAU
	visual.position.y = VISUAL_OFFSET_Y
	_silhouette_mat = ShaderMaterial.new()
	_silhouette_mat.shader = SILHOUETTE_SHADER
	_create_occlusion_indicator()
	# Chuva de Coins: L1 dá +25% lifetime, L2+ dobra. Stacks multiplicativamente
	# (L2 = 1.25 × 2 = 2.5x). Lido no spawn — player garantido pronto antes das
	# moedas dropáveis.
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		var lvl: int = int(player.get("gold_magnet_level"))
		if lvl >= 1:
			lifetime *= 1.25
		if lvl >= 2:
			lifetime *= 2.0
	# Wave 21 (boss duplo): as moedas dos bosses ficam TRAVADAS — não expiram e
	# não são coletáveis durante a luta. Só o magnet de fim de wave (quando o
	# último boss morre) as libera, voando todas pro player (chuva de moedas).
	var wm := get_tree().get_first_node_in_group("wave_manager")
	if wm != null and wm.has_method("boss_coins_locked") and wm.boss_coins_locked():
		_locked = true


# Pequena bolinha dourada pulsante ACIMA da moeda, com z_index alto pra
# renderizar sempre por cima de árvores/props/player. Solução pro problema
# da moeda sumir atrás de objetos sem ter que jogar a moeda inteira pra cima
# (o que ficaria estranho com o y-sort).
func _create_occlusion_indicator() -> void:
	var ind := Polygon2D.new()
	ind.z_as_relative = false
	ind.z_index = 100
	ind.position = Vector2(0, VISUAL_OFFSET_Y - 12.0)
	var pts := PackedVector2Array()
	var radius: float = 1.5
	var segments: int = 10
	for i in segments:
		var ang: float = TAU * float(i) / float(segments)
		pts.append(Vector2(cos(ang) * radius, sin(ang) * radius))
	ind.polygon = pts
	ind.color = INDICATOR_BASE_COLOR  # dourado igual à moeda
	add_child(ind)
	_indicator = ind
	# Pulse de alpha — swing menor pra indicador ficar mais consistente/opaco
	# (antes ia até 0.25 = quase sumia; agora mínimo 0.6 = sempre visível).
	# Fase random pra moedas próximas não piscarem em sync.
	ind.modulate.a = randf_range(0.7, 1.0)
	_indicator_pulse_tween = ind.create_tween().set_loops()
	_indicator_pulse_tween.tween_property(ind, "modulate:a", 0.6, 0.55).set_trans(Tween.TRANS_SINE)
	_indicator_pulse_tween.tween_property(ind, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)


func magnet_to_player(target_pos_callable: Callable) -> void:
	# Modo magnet: invocado no fim do round pra sugar todas as moedas restantes.
	# `target_pos_callable` retorna a posição atual do player (Callable pra atualizar
	# ao longo do tween — moeda persegue mesmo se player anda).
	if _picked:
		return
	_picked = true
	# Para o blink/processamento normal — vamos animar manualmente.
	set_process(false)
	# Tween que atualiza a posição em tempo real seguindo o player.
	var tween: Tween = create_tween()
	tween.tween_method(_magnet_step.bind(target_pos_callable), 0.0, 1.0, 0.55)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_magnet_finalize)


func _magnet_step(t: float, target_callable: Callable) -> void:
	var target: Vector2 = global_position
	if target_callable.is_valid():
		var got: Variant = target_callable.call()
		if got is Vector2:
			target = got
	global_position = global_position.lerp(target, t * 0.4 + 0.05)


func _magnet_finalize() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("add_gold"):
		player.add_gold(value)
		# Esquivando lv2+: cada moeda coletada também conta como hit pra stack.
		if player.has_method("notify_esquivando_coin_pickup"):
			player.notify_esquivando_coin_pickup()
	_play_pickup_sound()
	queue_free()


func _process(delta: float) -> void:
	if _picked:
		return
	# Travada: só faz o bobbing parada — sem expirar, sem magnet-upgrade, sem
	# coleta. Fica no chão até o magnet de fim de wave liberar (chuva de moedas).
	if _locked:
		_bob_phase += delta * bob_speed
		visual.position.y = VISUAL_OFFSET_Y + sin(_bob_phase) * bob_amplitude
		return
	_elapsed += delta

	# Imã de Gold (upgrade): se player tem, persegue ele a velocidade fixa.
	# Skip lifetime/hop/bob/blink — gold magnetado não expira (sempre vai chegar).
	# A coleta acontece via body_entered quando os shapes overlap.
	if _is_player_magnet_active():
		_magnet_chase_player(delta)
		return

	# Tempo acabou — sai.
	if _elapsed >= lifetime:
		queue_free()
		return

	# Hop inicial: parábola invertida (peak em t=0.5).
	var hop_offset: float = 0.0
	if _elapsed < HOP_DURATION:
		var t: float = _elapsed / HOP_DURATION
		# Equação parabólica: 4*t*(1-t) vai de 0→1→0 com peak em t=0.5
		hop_offset = -HOP_HEIGHT * 4.0 * t * (1.0 - t)

	# Bobbing contínuo.
	_bob_phase += delta * bob_speed
	var bob_offset: float = sin(_bob_phase) * bob_amplitude

	visual.position.y = VISUAL_OFFSET_Y + bob_offset + hop_offset

	# Blink warning: filtro branco pisca, frequência E proporção branca aumentam
	# conforme o tempo acaba. Quando tempo zera, queue_free.
	var time_left: float = lifetime - _elapsed
	if time_left <= blink_warn_duration:
		# Primeira vez que entra no aviso: para o pulse normal pra indicador
		# acompanhar o blink (senão fica em sync com o dourado e esconde o sinal).
		if not _warn_active:
			_warn_active = true
			if _indicator_pulse_tween != null and _indicator_pulse_tween.is_valid():
				_indicator_pulse_tween.kill()
			if _indicator != null:
				_indicator.modulate.a = 1.0
		var ratio: float = 1.0 - time_left / blink_warn_duration  # 0 → 1
		var freq: float = lerp(4.0, 14.0, ratio)
		# Proporção do ciclo em branco: 40% no início → 80% no fim (cada vez mais "branco")
		var white_threshold: float = lerp(0.4, 0.8, ratio)
		var phase: float = fmod(_elapsed * freq, 1.0)
		var on_flash: bool = phase < white_threshold
		sprite.material = _silhouette_mat if on_flash else null
		# Indicador também pisca: vermelho quando o sprite tá branco, dourado caso
		# contrário — fica claro que a moeda tá pra sumir.
		if _indicator != null:
			_indicator.color = INDICATOR_WARN_COLOR if on_flash else INDICATOR_BASE_COLOR
	else:
		sprite.material = null


func _is_player_magnet_active() -> bool:
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	if _player_ref == null:
		return false
	if _player_ref.get("has_gold_magnet") != true:
		return false
	# Só puxa se a moeda estiver dentro do raio do magnet — fora disso
	# o player ainda precisa andar até a moeda (decisão tática preservada).
	return global_position.distance_squared_to(_player_ref.global_position) <= MAGNET_RADIUS * MAGNET_RADIUS


func _magnet_chase_player(delta: float) -> void:
	var dir: Vector2 = _player_ref.global_position - global_position
	var dist: float = dir.length()
	if dist < 0.5:
		return
	global_position += (dir / dist) * MAGNET_PULL_SPEED * delta


func _on_body_entered(body: Node) -> void:
	if _picked:
		return
	if not body.is_in_group("player"):
		return
	if not body.has_method("add_gold"):
		return
	# Fenda Crepuscular: agora COLETA as moedas no caminho do blink também (pedido
	# do user — a fenda voltou a pegar coins). O sweep do destino segue como
	# backstop pro ponto de chegada.
	collect(body)


# Coleta efetiva da moeda (gold + som + efeitos + anim). Chamada pelo overlap
# normal (_on_body_entered) e pelo sweep de destino da Fenda Crepuscular.
func collect(body: Node) -> void:
	if _picked:
		return
	# Travada (wave 21): não coleta por contato/fenda — só o magnet de fim de wave.
	if _locked:
		return
	if not body.has_method("add_gold"):
		return
	_picked = true
	body.add_gold(value)
	# Esquivando lv2+: cada moeda coletada também conta como hit pra stack.
	if body.has_method("notify_esquivando_coin_pickup"):
		body.notify_esquivando_coin_pickup()
	_play_pickup_sound()
	# Chuva de Coins L3: emite pulso amarelo de slow.
	if int(body.get("gold_magnet_level")) >= 3:
		_emit_slow_pulse()
	# Anim de coleta: sobe e some.
	var t := create_tween().set_parallel(true)
	t.tween_property(visual, "position:y", VISUAL_OFFSET_Y - 12.0, 0.2)
	t.tween_property(visual, "modulate:a", 0.0, 0.2)
	t.chain().tween_callback(queue_free)


func _emit_slow_pulse() -> void:
	# Pulso amarelo que expande aos poucos e aplica slow conforme alcança cada
	# inimigo (não instantâneo). Spawnado no world pra continuar mesmo após a
	# moeda ser freed (moeda fade 0.2s, pulse expande SLOW_PULSE_EXPAND_DURATION).
	var world: Node = get_tree().get_first_node_in_group("world")
	if world == null:
		world = get_tree().current_scene
	# Visual: só o contorno do anel, translúcido, expandindo e sumindo (antes era
	# um disco amarelo cheio — com muitas moedas virava poluição visual). O raio
	# é redesenhado a cada passo (escalar o Line2D engrossaria a linha).
	var ring := Line2D.new()
	ring.closed = true
	ring.width = SLOW_PULSE_LINE_WIDTH
	ring.default_color = SLOW_PULSE_VISUAL_COLOR
	ring.antialiased = false
	_set_ring_radius(ring, 4.0)
	ring.global_position = global_position
	ring.z_as_relative = false
	ring.z_index = 2
	world.add_child(ring)
	# Tracking dos inimigos já alcançados (não re-aplica slow a cada frame).
	# Lambda captura `ring` em vez de `self` — gold.queue_free não derruba o pulso.
	var slowed_set: Dictionary = {}
	var pulse_pos: Vector2 = global_position
	var apply_at_radius := func(current_radius: float) -> void:
		if not is_instance_valid(ring):
			return
		_set_ring_radius(ring, maxf(current_radius, 4.0))
		var sq: float = current_radius * current_radius
		for e in ring.get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e) or not (e is Node2D):
				continue
			if e in slowed_set:
				continue
			if (e as Node2D).global_position.distance_squared_to(pulse_pos) > sq:
				continue
			slowed_set[e] = true
			_apply_slow_static(e)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_method(apply_at_radius, 0.0, SLOW_PULSE_RADIUS, SLOW_PULSE_EXPAND_DURATION)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, SLOW_PULSE_EXPAND_DURATION)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(ring.queue_free)


# Redesenha o contorno do pulso no raio pedido (estático: roda pela lambda do
# tween mesmo depois da moeda ser liberada).
static func _set_ring_radius(ring: Line2D, radius: float) -> void:
	var pts := PackedVector2Array()
	for i in SLOW_PULSE_SEGMENTS:
		var ang: float = TAU * float(i) / float(SLOW_PULSE_SEGMENTS)
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	ring.points = pts


static func _apply_slow_static(target: Node) -> void:
	# Versão static — sobrevive à liberação da moeda (a lambda do tween chama
	# isso, e a moeda já pode ter sido queue_free'd nesse momento).
	# Skip se inimigo tem CurseDebuff (slow da maldição é mais forte e conflita).
	for child in target.get_children():
		if child is SlowDebuff:
			(child as SlowDebuff).refresh(SLOW_PULSE_DURATION, SLOW_PULSE_FACTOR)
			return
		if child is CurseDebuff:
			return
	var deb := SlowDebuff.new()
	deb.duration = SLOW_PULSE_DURATION
	deb.slow_factor = SLOW_PULSE_FACTOR
	target.add_child(deb)


func _play_pickup_sound() -> void:
	if pickup_sound == null:
		return
	var p := AudioStreamPlayer2D.new()
	p.bus = &"SFX"
	p.stream = pickup_sound
	p.volume_db = -16.0
	p.pitch_scale = randf_range(0.95, 1.1)
	get_tree().current_scene.add_child(p)
	p.global_position = global_position
	p.play()
	var ref: AudioStreamPlayer2D = p
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if is_instance_valid(ref):
			ref.queue_free()
	)
