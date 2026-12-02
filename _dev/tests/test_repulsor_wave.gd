extends SceneTree

# Onda do Repulsor: empurra a partir do push_origin (player), dano com trava
# de 1.5s por inimigo, cc_immune/tank_ally não são empurrados mas tomam dano.

var failures: int = 0
var world: Node2D


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _make_enemy(pos: Vector2, hp: float = 100.0) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 100.0\nvar current_target = null\nvar taken: float = 0.0\nvar last_kb_dir = null\nvar last_kb_strength: float = 0.0\nfunc apply_knockback(dir, s):\n\tlast_kb_dir = dir\n\tlast_kb_strength = s\nfunc take_damage(d):\n\ttaken += d\n\thp = 0.0\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.hp = hp
	e.position = pos
	e.add_to_group("enemy")
	world.add_child(e)
	return e


func _make_source() -> Node:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar dmg_calls: Array = []\nvar kills: Array = []\nfunc notify_damage_dealt_by_source(d, id):\n\tdmg_calls.append([d, id])\nfunc notify_kill_by_source(id):\n\tkills.append(id)\n"
	s.reload()
	var n := Node.new()
	n.set_script(s)
	world.add_child(n)
	return n


func _wave(pos: Vector2, origin: Vector2, dmg: float, src, free_src: bool = false) -> Node2D:
	var w: Node2D = load("res://scenes/skills/repulsor_wave.tscn").instantiate()
	w.position = pos
	w.push_origin = origin
	w.damage = dmg
	w.source = src
	if free_src:
		src.free()
	world.add_child(w)
	return w


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	var src := _make_source()

	var e1 := _make_enemy(Vector2(110, 0))
	_wave(Vector2(100, 0), Vector2.ZERO, 0.0, src)
	check(e1.last_kb_dir != null and e1.last_kb_dir.distance_to(Vector2(1, 0)) < 0.01, "empurra para longe do push_origin")
	check(e1.last_kb_strength == 190.0, "força 190")
	check(e1.taken == 0.0 and src.dmg_calls.is_empty(), "damage 0: sem dano nem notify")
	e1.queue_free()

	var e2 := _make_enemy(Vector2(100, 10))
	_wave(Vector2(100, 0), Vector2(100, -50), 0.0, src)
	check(e2.last_kb_dir != null and e2.last_kb_dir.distance_to(Vector2(0, 1)) < 0.01, "direção vem do player, não da onda")
	e2.queue_free()

	var e3 := _make_enemy(Vector2(146, 0))
	_wave(Vector2(100, 0), Vector2.ZERO, 0.0, src)
	check(e3.last_kb_dir == null, "fora do raio: não empurra")
	e3.queue_free()

	var e4 := _make_enemy(Vector2(110, 0))
	e4.add_to_group("cc_immune")
	_wave(Vector2(100, 0), Vector2.ZERO, 10.0, src)
	check(e4.last_kb_dir == null and e4.taken == 10.0, "cc_immune: sem empurrão, toma dano")
	e4.queue_free()

	var tank := Node2D.new()
	tank.add_to_group("tank_ally")
	world.add_child(tank)
	var e5 := _make_enemy(Vector2(110, 0))
	e5.current_target = tank
	_wave(Vector2(100, 0), Vector2.ZERO, 10.0, src)
	check(e5.last_kb_dir == null and e5.taken == 10.0, "alvo tank_ally: sem empurrão, toma dano")
	e5.queue_free()

	var e6 := _make_enemy(Vector2(110, 0))
	_wave(Vector2(100, 0), Vector2.ZERO, 10.0, src)
	_wave(Vector2(100, 0), Vector2.ZERO, 10.0, src)
	check(e6.taken == 10.0, "trava: 2 ondas no mesmo frame = 1 dano (%s)" % e6.taken)
	e6.queue_free()

	var src2 := _make_source()
	var e7 := _make_enemy(Vector2(110, 0), 5.0)
	_wave(Vector2(100, 0), Vector2.ZERO, 10.0, src2)
	check(src2.kills == ["repulsor"], "kill notificado 1x com id repulsor")
	check(src2.dmg_calls.size() == 1 and src2.dmg_calls[0][0] == 10.0 and src2.dmg_calls[0][1] == "repulsor", "notify_damage_dealt_by_source(10, repulsor)")
	e7.queue_free()

	var e8 := _make_enemy(Vector2(100, 0))
	_wave(Vector2(100, 0), Vector2(100, 0), 10.0, src)
	check(e8.last_kb_dir == null and e8.taken == 10.0, "em cima do origin e do centro: sem empurrão, sem erro, toma dano")
	e8.queue_free()

	var dead_src := _make_source()
	var e9 := _make_enemy(Vector2(110, 0))
	_wave(Vector2(100, 0), Vector2.ZERO, 10.0, dead_src, true)
	check(e9.taken == 10.0, "source liberado: dano ainda acerta")
	check(e9.last_kb_dir != null and e9.last_kb_dir.distance_to(Vector2(1, 0)) < 0.01, "source liberado: empurrão ainda acontece")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
