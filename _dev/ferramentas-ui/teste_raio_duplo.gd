extends Node2D

# Prévia da Cadeia de Raios (rework): rodar com --write-movie.
#   0-3s   L1: 3 flechas num macaco sozinho → estática amarela + som no 1º alvo
#   3-8s   L3: raio duplo automático (nuvem nova + brilho sutil) em 2 ciclos
#   8-13s  L4: Q Tempestade, 7 nuvens espaçadas sobre os inimigos da tela

const MONKEY := "res://scenes/enemies/monkey_enemy.tscn"
const DURATION := 13.0

var _ents: Node2D
var _player: Node2D
var _lone: Node2D
var _t := 0.0
var _done := {}


func _ready() -> void:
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
	_player.apply_upgrade("chain_lightning")
	_player.set_process(false)
	_player.set_physics_process(false)
	var cam := Camera2D.new()
	cam.zoom = Vector2(3.0, 3.0)
	cam.position = Vector2(0, 0)
	add_child(cam)
	cam.make_current()
	_lone = _spawn_monkey(Vector2(-40, 20))
	for p in [Vector2(70, -30), Vector2(80, -24), Vector2(64, -20), Vector2(140, 50), Vector2(-150, -70), Vector2(20, 80)]:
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
	var dir: Vector2 = (_lone.global_position + Vector2(0, -8) - _player.global_position).normalized()
	_player._spawn_arrow(dir, 1.0, false, true, true, false, false, Vector2.INF, "", false, false)


func _process(delta: float) -> void:
	_t += delta
	if _once("a1", 0.5):
		_shoot()
	if _once("a2", 1.4):
		_shoot()
	if _once("a3", 2.3):
		_shoot()
	if _once("l3", 3.0):
		_player.apply_upgrade("chain_lightning")
		_player.apply_upgrade("chain_lightning")
	if _once("b1", 3.3):
		_player._spawn_chain_bolt(_player.chain_pick_zones(1, 0.0, false)[0], "chain_lightning_skill")
	if _once("b2", 5.6):
		_player._spawn_chain_bolt(_player.chain_pick_zones(1, 0.0, false)[0], "chain_lightning_skill")
	if _once("l4", 8.0):
		_player.apply_upgrade("chain_lightning")
	if _once("q", 8.3):
		_player._handle_chain_lightning_skill_press()
	if _t >= DURATION:
		get_tree().quit()
