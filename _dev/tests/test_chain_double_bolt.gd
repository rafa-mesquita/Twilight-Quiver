extends SceneTree

# Cadeia de Raios (rework):
# - 1º alvo da flecha ganha estática amarela + som mesmo sozinho;
# - L3: raio duplo automático a cada 5,5s numa zona com inimigo DENTRO da tela,
#   com peso maior pra zonas com mais inimigos; sem Q no L3;
# - L4: Q "Tempestade" (recarga 13s) solta 7 nuvens espaçadas sobre zonas de
#   inimigos da tela, completando com pontos aleatórios da tela;
# - Relógio de Reset só conta a Cadeia como skill ativável no L4.

class FakeWM extends Node:
	var wave_number: int = 4
	var wave_active: bool = true

const ENEMY_SRC := "extends Node2D\nvar hp: float = 1000.0\nvar taken: float = 0.0\nvar hits: int = 0\nvar big_hits: int = 0\nfunc take_damage(a: float, _s = null) -> void:\n\thp -= a\n\ttaken += a\n\thits += 1\n\tif a >= 50.0:\n\t\tbig_hits += 1\n"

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


func bolts() -> Array:
	var out: Array = []
	for c in world.get_children():
		if c.scene_file_path.ends_with("player_lightning_bolt.tscn") and not c.is_queued_for_deletion():
			out.append(c)
	return out


func clear_bolts() -> void:
	for b in bolts():
		b.queue_free()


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
	p.global_position = Vector2.ZERO
	var cam := Camera2D.new()
	world.add_child(cam)
	cam.global_position = Vector2.ZERO
	cam.make_current()
	await process_frame
	await process_frame

	var view: Rect2 = p.chain_view_rect()
	check(view.has_point(Vector2.ZERO) and view.size.x > 100.0, "campo de visão = retângulo da câmera em volta do player (%s)" % view)

	# --- escolha de zona ---
	check(p.chain_pick_zones(1, 0.0, false).is_empty(), "sem inimigo: nenhuma zona (raio não cai)")
	var far := make_enemy(view.end + Vector2(400, 400))
	check(p.chain_pick_zones(1, 0.0, false).is_empty(), "inimigo fora da tela não conta")
	var lone := make_enemy(Vector2(-200, 0))
	var z: Array = p.chain_pick_zones(1, 0.0, false)
	check(z.size() == 1 and (z[0] as Vector2).distance_to(lone.global_position) < 1.0, "1 inimigo na tela: o raio cai nele")
	for i in 3:
		make_enemy(Vector2(200 + i * 6, 0))
	var hits_cluster: int = 0
	var hits_lone: int = 0
	for i in 3000:
		var pick: Vector2 = p.chain_pick_zones(1, 0.0, false)[0]
		if pick.x > 100.0:
			hits_cluster += 1
		elif pick.distance_to(lone.global_position) < 1.0:
			hits_lone += 1
	# Pesos: 3 zonas de 1.5 (grupo) vs 1 zona de 1.0 (sozinho) → ~82% no grupo.
	var frac: float = float(hits_cluster) / 3000.0
	check(frac > 0.76 and frac < 0.88, "grupo de 3 tem chance um pouco maior (%.2f, esperado ~0.82)" % frac)
	check(hits_lone > 300, "o inimigo sozinho ainda é sorteado às vezes (%d/3000)" % hits_lone)

	# --- Tempestade: 7 pontos espaçados, dentro da tela ---
	var storm: Array = p.chain_pick_zones(7, 60.0, true)
	check(storm.size() == 7, "Tempestade: 7 nuvens mesmo com só 2 áreas de inimigos (%d)" % storm.size())
	var all_in_view := true
	var min_d: float = 1e9
	for i in storm.size():
		if not view.has_point(storm[i]):
			all_in_view = false
		for j in range(i + 1, storm.size()):
			min_d = minf(min_d, (storm[i] as Vector2).distance_to(storm[j]))
	check(all_in_view, "Tempestade: todas as nuvens dentro da tela")
	check(min_d >= 59.9, "Tempestade: distância mínima entre nuvens (%.1f)" % min_d)
	var on_lone := false
	var on_cluster := false
	for s in storm:
		if (s as Vector2).distance_to(lone.global_position) < 1.0:
			on_lone = true
		if (s as Vector2).distance_to(Vector2(206, 0)) < 12.0:
			on_cluster = true
	check(on_lone and on_cluster, "Tempestade: as áreas com inimigo têm prioridade")
	far.queue_free()

	# --- raio duplo automático: só do L3 em diante, a cada 5,5s ---
	clear_enemies()
	await process_frame
	var target := make_enemy(Vector2(150, 40))
	p.apply_upgrade("chain_lightning")
	p.apply_upgrade("chain_lightning")
	p._update_chain_double_bolt(0.016)
	check(bolts().is_empty(), "L2: sem raio duplo")
	p.apply_upgrade("chain_lightning")
	p._update_chain_double_bolt(0.016)
	check(bolts().size() == 1, "L3: raio duplo cai sozinho")
	check(is_equal_approx(p._chain_double_bolt_cd_remaining, 5.5), "L3: próximo raio em 5,5s (%.2f)" % p._chain_double_bolt_cd_remaining)
	p._update_chain_double_bolt(0.016)
	check(bolts().size() == 1, "L3: não repete antes do intervalo")
	p._handle_chain_lightning_skill_press()
	check(bolts().size() == 1 and p._chain_lightning_skill_cd_remaining == 0.0, "L3: Q não faz nada (raio virou automático)")
	var b: Node = bolts()[0]
	check(b.get_node_or_null("Glow") != null and is_equal_approx(float(b.idle_between_strikes), 0.25), "raio do player: nuvem própria com brilho e golpes rápidos")
	check(not b.is_enemy_source and (b as Node2D).global_position.distance_to(target.global_position) < 1.0, "raio do player cai no inimigo e não fere o player")
	await create_timer(2.4).timeout
	check(target.big_hits == 2, "raio duplo: 2 golpes no mesmo ponto (%d)" % target.big_hits)
	clear_bolts()

	# --- L4: Q Tempestade ---
	p.apply_upgrade("chain_lightning")
	check(p.chain_lightning_level == 4, "L4")
	p._handle_chain_lightning_skill_press()
	check(bolts().size() == 1, "Tempestade: 1ª nuvem na hora (as outras em cascata)")
	check(is_equal_approx(p._chain_lightning_skill_cd_remaining, 13.0), "Tempestade: recarga 13s")
	await create_timer(0.6).timeout
	check(bolts().size() == 7, "Tempestade: 7 nuvens (%d)" % bolts().size())
	var n_before: int = bolts().size()
	p._handle_chain_lightning_skill_press()
	check(bolts().size() == n_before, "Tempestade: não recasta em recarga")
	clear_bolts()

	# --- Relógio de Reset ---
	check(int(load("res://scripts/pickups/clock_drop.gd").ACTIVE_SKILL_REQS.get("chain_lightning", 0)) == 4, "Relógio: Cadeia só conta como ativável no L4")

	# --- estática + som no 1º alvo, mesmo sozinho ---
	clear_enemies()
	await process_frame
	var solo := make_enemy(Vector2(500, 500))
	ChainVfx._last_chain_sound_msec = -100000
	var arrow: Node = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow.chain_count = 1
	arrow.chain_dmg_pct = 0.3
	world.add_child(arrow)
	arrow._proc_chain_lightning(solo)
	check(solo.get_node_or_null("ChainStatic") != null, "1º alvo sozinho: estática amarela no corpo")
	check(ChainVfx._last_chain_sound_msec > 0, "1º alvo sozinho: som do raio toca")
	check(is_equal_approx(solo.taken, 5.0), "1º alvo sozinho: +5 de raio continua")
	var solo2 := make_enemy(Vector2(900, 900))
	arrow._proc_chain_lightning(solo2)
	check(solo2.get_node_or_null("ChainStatic") == null, "só o 1º alvo da flecha ganha a estática")
	await create_timer(0.6).timeout
	check(solo.get_node_or_null("ChainStatic") == null, "estática some sozinha")

	quit(1 if failures > 0 else 0)
