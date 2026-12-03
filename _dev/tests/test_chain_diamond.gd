extends SceneTree

# Diamante da Cadeia de Raios (L2+):
# - estática do 1º alvo da flecha atordoa 0.4s, com trava de 1.5s por alvo;
# - todo raio (faísca L2, raio duplo L3/Tempestade L4) encadeia em 2 inimigos
#   próximos com 50% do dano do acerto, sem reencadear;
# - sem Diamante, ou no L1, nada disso acontece.

class FakeWM extends Node:
	var wave_number: int = 4
	var wave_active: bool = true

const ENEMY_SRC := "extends Node2D\nvar hp: float = 1000.0\nvar taken: float = 0.0\nvar stuns: int = 0\nvar _stun_remaining: float = 0.0\nfunc take_damage(a: float, _s = null) -> void:\n\thp -= a\n\ttaken += a\nfunc apply_stun(d: float) -> void:\n\tstuns += 1\n\t_stun_remaining = d\n"

var failures: int = 0
var world: Node2D
var p: Node2D
var _enemy_script: GDScript


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func make_enemy(pos: Vector2) -> Node2D:
	var e := Node2D.new()
	e.set_script(_enemy_script)
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	return e


func clear_enemies() -> void:
	for e in get_nodes_in_group("enemy"):
		e.remove_from_group("enemy")
		e.queue_free()


func shoot_first_hit(target: Node) -> void:
	var arrow: Node = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow.chain_count = 1
	arrow.chain_dmg_pct = 0.3
	world.add_child(arrow)
	arrow._apply_chain_first_target_bonus(target)
	arrow.queue_free()


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	_enemy_script = GDScript.new()
	_enemy_script.source_code = ENEMY_SRC
	_enemy_script.reload()
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var wm := FakeWM.new()
	wm.add_to_group("wave_manager")
	world.add_child(wm)
	p = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	var cam := Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	await process_frame

	# --- sem Diamante: nada ---
	p.apply_upgrade("chain_lightning")
	p.apply_upgrade("chain_lightning")
	var e0 := make_enemy(Vector2(100, 0))
	var n0 := make_enemy(Vector2(140, 0))
	shoot_first_hit(e0)
	check(e0.stuns == 0, "sem Diamante: estática não atordoa")
	p.chain_diamond_arc(e0, e0.global_position, 40.0, "chain_auto_bolt")
	check(n0.taken == 0.0, "sem Diamante: raio não encadeia")
	clear_enemies()
	await process_frame

	# --- Diamante no L1: ainda nada ---
	p.dev_set_diamond_upgrade("chain_lightning")
	p.chain_lightning_level = 1
	var e1 := make_enemy(Vector2(100, 0))
	var n1 := make_enemy(Vector2(140, 0))
	shoot_first_hit(e1)
	check(e1.stuns == 0, "Diamante L1: estática ainda não atordoa")
	p.chain_diamond_arc(e1, e1.global_position, 40.0, "chain_auto_bolt")
	check(n1.taken == 0.0, "Diamante L1: raio ainda não encadeia")
	clear_enemies()
	await process_frame

	# --- Diamante L2: estática atordoa, com trava por alvo ---
	p.chain_lightning_level = 2
	var e2 := make_enemy(Vector2(100, 0))
	shoot_first_hit(e2)
	check(e2.stuns == 1 and is_equal_approx(e2._stun_remaining, 0.4), "Diamante L2: estática atordoa 0.4s")
	shoot_first_hit(e2)
	check(e2.stuns == 1, "trava: mesmo alvo não é atordoado de novo antes de 1.5s")
	e2.set_meta(&"chain_stun_until", Time.get_ticks_msec() - 1)
	shoot_first_hit(e2)
	check(e2.stuns == 2, "depois da trava, atordoa de novo")
	clear_enemies()
	await process_frame

	# --- Diamante L2: encadeia em 2 mais próximos, 50% do dano, sem reencadear ---
	var o := make_enemy(Vector2(0, 0))
	var a := make_enemy(Vector2(30, 0))
	var b := make_enemy(Vector2(-50, 0))
	var c := make_enemy(Vector2(0, 100))
	var far := make_enemy(Vector2(500, 0))
	p.chain_diamond_arc(o, o.global_position, 40.0, "chain_auto_bolt")
	check(is_equal_approx(a.taken, 20.0) and is_equal_approx(b.taken, 20.0), "encadeia nos 2 mais próximos com 50%% (a=%s b=%s)" % [a.taken, b.taken])
	check(c.taken == 0.0 and o.taken == 0.0, "só 2 alvos e não volta no de origem")
	check(far.taken == 0.0, "fora do alcance (130px) não pega")
	check(a.get_node_or_null("ChainStatic") != null, "alvo encadeado ganha a estática")
	check(a.stuns == 0, "estática da faísca encadeada não atordoa (só a do 1º alvo da flecha)")
	clear_enemies()
	await process_frame

	# --- faísca automática do L2 encadeia ---
	var t := make_enemy(Vector2(60, 0))
	var nb := make_enemy(Vector2(90, 0))
	p._try_cast_chain_auto_bolt()
	check(t.taken > 0.0 and nb.taken > 0.0, "faísca automática L2 encadeia (alvo=%s vizinho=%s)" % [t.taken, nb.taken])
	clear_enemies()
	await process_frame

	# --- raio duplo L3 encadeia nos vizinhos fora da área do golpe ---
	p.chain_lightning_level = 3
	var hit := make_enemy(Vector2(0, 0))
	var side := make_enemy(Vector2(80, 0))
	# Player parado: sem faísca/raio automáticos atrapalhando a conta.
	p._chain_auto_bolt_cd_remaining = 999.0
	p._chain_double_bolt_cd_remaining = 999.0
	var bolt: Node = p._spawn_chain_bolt(hit.global_position, "chain_lightning_skill")
	check(bolt.chain_diamond_arcs, "raio da Cadeia marcado pra encadear")
	await create_timer(1.6).timeout
	check(side.taken > 0.0, "raio duplo: vizinho fora da área leva a faísca (%s)" % side.taken)
	check(is_equal_approx(side.taken, hit.taken * 0.5), "faísca = 50%% de cada golpe (vizinho %s, alvo %s)" % [side.taken, hit.taken])
	clear_enemies()
	await process_frame

	# --- raio do mago elétrico (Maldição) não encadeia ---
	var mage_bolt: Node = load("res://scenes/skills/lightning_bolt.tscn").instantiate()
	check(not mage_bolt.chain_diamond_arcs, "raio do mago não encadeia")
	mage_bolt.free()

	quit(1 if failures > 0 else 0)
