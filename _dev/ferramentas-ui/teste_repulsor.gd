extends Node2D

# Prévia do Repulsor L4: player atira a cada 0.4s numa única fila de 6 macacos; a
# cada 2 tiros a flecha libera a onda que empurra a fila junta. Dois macacos
# atacando o Claudio (tank_ally) estão na linha de tiro (os primeiros tiros miram num deles), dentro do raio da onda, e não são empurrados,
# só tomam dano. Rodar com --write-movie.

const MONKEY := "res://scenes/enemies/monkey_enemy.tscn"
const CLAUDIO := "res://scenes/enemies/claudio_druida.tscn"
const DURATION := 10.0
const SHOT_INTERVAL := 0.4
const COLUMN_SIZE := 6
const AIM_CLAUDIO_UNTIL := 3.0
const Y_OFFSETS := [-3.0, 2.0, 0.0, 3.0, -2.0, 1.0]

var _ents: Node2D
var _player: Node2D
var _t := 0.0
var _next_shot := 0.9
var _column: Array = []
var _claudio_monkeys: Array = []
var _seen_waves := {}


func _ready() -> void:
	GameState.dev_godmode = true
	var bg := ColorRect.new()
	bg.color = Color("3b4a3a")
	bg.position = Vector2(-600, -400)
	bg.size = Vector2(1200, 800)
	bg.z_index = -10
	add_child(bg)
	_ents = Node2D.new()
	_ents.y_sort_enabled = true
	_ents.add_to_group("world")
	add_child(_ents)
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.position = Vector2(-70, 0)
	_ents.add_child(_player)
	for i in 4:
		_player.apply_upgrade("repulsor")
	_player.set_process(false)
	_player.set_physics_process(false)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4.0, 4.0)
	cam.position = Vector2(-30, -10)
	add_child(cam)
	# Claudio parado ao lado do player (a fila fica mais perto do player, então não
	# mira nele), com 2 macacos nele. Os primeiros tiros miram num desses macacos:
	# a onda nasce em cima deles (dentro do raio), e eles não são empurrados.
	var c: Node2D = load(CLAUDIO).instantiate()
	c.position = Vector2(-65, -35)
	_ents.add_child(c)
	c.set_physics_process(false)
	for p in [Vector2(-58, -40), Vector2(-72, -42)]:
		_claudio_monkeys.append(_spawn_monkey(p))
	# Uma única fila de 6, sem respawn.
	for i in COLUMN_SIZE:
		_column.append(_spawn_monkey(Vector2(-30 + i * 14, Y_OFFSETS[i])))


func _spawn_monkey(pos: Vector2) -> Node2D:
	var m: Node2D = load(MONKEY).instantiate()
	m.position = pos
	_ents.add_child(m)
	m.max_hp = 100000.0
	m.hp = 100000.0
	return m


func _aim_dir() -> Vector2:
	if _t < AIM_CLAUDIO_UNTIL:
		return (_claudio_monkeys[0].position - _player.position).normalized()
	# Mira no macaco da fila mais perto do player.
	var best: Node2D = null
	for m in _column:
		if is_instance_valid(m) and (best == null or m.position.distance_to(_player.position) < best.position.distance_to(_player.position)):
			best = m
	if best == null:
		return Vector2.RIGHT
	return (best.position - _player.position).normalized()


func _process(delta: float) -> void:
	_t += delta
	if _t >= _next_shot:
		_next_shot += SHOT_INTERVAL
		var rep: bool = _player._consume_repulsor_shot()
		_player._spawn_arrow(_aim_dir(), 1.0, false, true, true, false, false, Vector2.INF, "", false, rep)
	if _t >= DURATION:
		get_tree().quit()
	_log_waves()


func _log_waves() -> void:
	# Debug: distância do centro de cada onda aos 2 macacos do Claudio.
	for n in get_tree().get_nodes_in_group("world")[0].get_parent().find_children("*", "RepulsorWave", true, false):
		if _seen_waves.has(n.get_instance_id()):
			continue
		_seen_waves[n.get_instance_id()] = true
		var d: Array = []
		for m in _claudio_monkeys:
			var tgt = m.current_target
			d.append("%.1f(target=%s)" % [m.global_position.distance_to(n.global_position), tgt.name if tgt != null else "null"])
		print("[REPULSOR] t=%.2f centro=%s raio=%.0f dist_macacos_claudio=%s" % [_t, n.global_position, n.radius, d])
