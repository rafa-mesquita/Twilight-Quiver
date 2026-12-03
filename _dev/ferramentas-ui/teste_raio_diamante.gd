extends Node2D

# Prévia do Diamante da Cadeia de Raios: rodar com --write-movie.
#   0-4s   L2: flechas no macaco da frente → estática atordoa (ícone de stun) + cadeia
#   4-6s   L2: faísca automática encadeia em 2 vizinhos
#   6-10s  L3: raio duplo no grupo → faíscas pulam pros macacos em volta
#   10-15s L4: Tempestade, cada golpe encadeia

const MONKEY := "res://scenes/enemies/monkey_enemy.tscn"
const DURATION := 15.0

var _ents: Node2D
var _player: Node2D
var _front: Node2D
var _t := 0.0
var _done := {}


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
	_player.position = Vector2(-110, 20)
	_ents.add_child(_player)
	_player.dev_set_diamond_upgrade("chain_lightning")
	_player.apply_upgrade("chain_lightning")
	_player.apply_upgrade("chain_lightning")
	_player.set_process(false)
	_player.set_physics_process(false)
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.5, 3.5)
	cam.position = Vector2(-10, 0)
	add_child(cam)
	cam.make_current()
	_front = _spawn_monkey(Vector2(-50, 20))
	for p in [Vector2(-30, 0), Vector2(-25, 40), Vector2(40, -20), Vector2(55, -8), Vector2(36, 4), Vector2(90, 30), Vector2(10, -60), Vector2(100, -50)]:
		_spawn_monkey(p)


func _spawn_monkey(pos: Vector2) -> Node2D:
	var m: Node2D = load(MONKEY).instantiate()
	m.position = pos
	_ents.add_child(m)
	m.max_hp = 100000.0
	m.hp = 100000.0
	m.set_physics_process(false)
	return m


func _once(key: String, at: float) -> bool:
	if _t >= at and not _done.has(key):
		_done[key] = true
		return true
	return false


func _shoot() -> void:
	_player.reset_chain_attack_token()
	var dir: Vector2 = (_front.global_position + Vector2(0, -8) - _player.global_position).normalized()
	_player._spawn_arrow(dir, 1.0, false, true, true, false, false, Vector2.INF, "", false, false)


func _process(delta: float) -> void:
	_t += delta
	# Stun dos macacos parados: desconta à mão (physics deles está desligado).
	for m in get_tree().get_nodes_in_group("enemy"):
		if "_stun_remaining" in m and m._stun_remaining > 0.0:
			m._stun_remaining = maxf(m._stun_remaining - delta, 0.0)
	if _once("a1", 0.5):
		_shoot()
	if _once("a2", 1.5):
		_shoot()
	if _once("a3", 2.5):
		_shoot()
	if _once("f1", 4.2):
		_player._try_cast_chain_auto_bolt()
	if _once("l3", 6.0):
		_player.apply_upgrade("chain_lightning")
	if _once("b1", 6.2):
		_player._spawn_chain_bolt(Vector2(45, -8), "chain_lightning_skill")
	if _once("l4", 10.0):
		_player.apply_upgrade("chain_lightning")
	if _once("q", 10.2):
		_player._handle_chain_lightning_skill_press()
	if _t >= DURATION:
		get_tree().quit()
