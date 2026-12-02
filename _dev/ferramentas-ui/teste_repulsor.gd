extends Node2D

# Prévia do Repulsor L4: player atira a cada 0.4s numa fila de macacos; a cada 2
# tiros a flecha libera a onda que empurra a fila junta. Dois macacos atacando o
# Claudio (tank_ally) não são empurrados, só tomam dano. Rodar com --write-movie.

const MONKEY := "res://scenes/enemies/monkey_enemy.tscn"
const CLAUDIO := "res://scenes/enemies/claudio_druida.tscn"
const DURATION := 10.0
const SHOT_INTERVAL := 0.4
const COLUMN_SIZE := 6
const WAVE_INTERVAL := 3.2

var _ents: Node2D
var _player: Node2D
var _t := 0.0
var _next_shot := 0.8
var _next_wave := 0.0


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
	_player.position = Vector2(-90, 0)
	_ents.add_child(_player)
	for i in 4:
		_player.apply_upgrade("repulsor")
	_player.set_process(false)
	_player.set_physics_process(false)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4.0, 4.0)
	cam.position = Vector2(-30, 10)
	add_child(cam)
	# Claudio parado atrás do player, com 2 macacos nele (dentro do raio da onda).
	var c: Node2D = load(CLAUDIO).instantiate()
	c.position = Vector2(-85, 48)
	_ents.add_child(c)
	c.set_physics_process(false)
	for p in [Vector2(-65, 38), Vector2(-60, 52)]:
		_spawn_monkey(p)


func _spawn_monkey(pos: Vector2) -> Node2D:
	var m: Node2D = load(MONKEY).instantiate()
	m.position = pos
	_ents.add_child(m)
	m.max_hp = 100000.0
	m.hp = 100000.0
	return m


func _spawn_column() -> void:
	for i in COLUMN_SIZE:
		_spawn_monkey(Vector2(20 + i * 17, randf_range(-3.0, 3.0)))


func _process(delta: float) -> void:
	_t += delta
	if _t >= _next_wave:
		_next_wave += WAVE_INTERVAL
		_spawn_column()
	if _t >= _next_shot:
		_next_shot += SHOT_INTERVAL
		var rep: bool = _player._consume_repulsor_shot()
		_player._spawn_arrow(Vector2.RIGHT, 1.0, false, true, true, false, false, Vector2.INF, "", false, rep)
	if _t >= DURATION:
		get_tree().quit()
