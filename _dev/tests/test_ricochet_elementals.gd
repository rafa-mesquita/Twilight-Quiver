extends SceneTree

# Flecha Ricochete + elementais: TODO quique conta como uma flecha nova.
# - Quique da flecha principal (redirecionada): o alvo do quique ganha o efeito
#   do raio do 1º alvo (estática amarela + 5 de dano), igual aos clones.
# - Clone do split herda o elemental inteiro: visual amarelo do raio (is_chain),
#   gelo, fogo completo (stacks/bônus final/rastro), maré (velocidade/alcance/
#   splash) e tamanho da pedra.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_enemy(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 1000.0\nvar taken: float = 0.0\nfunc take_damage(a: float) -> void:\n\thp -= a\n\ttaken += a\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	return e

# Inimigo com corpo de física (pra colisão real com a flecha). Posição ANTES do
# add_child: senão o corpo nasce na origem no servidor de física por 1 frame.
func make_body_enemy(world: Node, pos: Vector2) -> CharacterBody2D:
	var s := GDScript.new()
	s.source_code = "extends CharacterBody2D\nvar hp: float = 1000.0\nvar hits: int = 0\nfunc take_damage(a: float) -> void:\n\thp -= a\n\thits += 1\n"
	s.reload()
	var e := CharacterBody2D.new()
	e.set_script(s)
	e.collision_layer = 4
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 8.0
	cs.shape = sh
	e.add_child(cs)
	e.add_to_group("enemy")
	e.position = pos
	world.add_child(e)
	return e

func new_arrow() -> Node:
	return load("res://scenes/skills/arrow.tscn").instantiate()

func arrows_in(world: Node) -> Array:
	var out: Array = []
	for c in world.get_children():
		if c is Area2D and "is_ricochet" in c:
			out.append(c)
	return out

func clear_world(world: Node) -> void:
	for c in world.get_children():
		world.remove_child(c)
		c.free()

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	await process_frame

	# --- 1) Quique da flecha principal mantém o efeito do raio no novo alvo ---
	var e1 := make_enemy(world, Vector2(0, 0))
	var e2 := make_enemy(world, Vector2(100, 0))  # fora do CHAIN_RADIUS (85) de e1
	var a := new_arrow()
	a.chain_count = 1
	a.chain_dmg_pct = 0.3
	a.is_chain = true
	a.is_ricochet = true
	a.ricochet_hops_remaining = 2
	a.ricochet_splits_remaining = 0
	a.damage = 10.0
	world.add_child(a)
	a.global_position = Vector2(0, 0)
	a._on_hit(e1)
	check(e1.get_node_or_null("ChainStatic") != null, "1º alvo: estática do raio")
	check(is_equal_approx(e1.taken, 15.0), "1º alvo: 10 da flecha + 5 do raio (veio %s)" % e1.taken)
	check(int(a.ricochet_hops_remaining) == 1, "flecha quicou (hops 2 -> 1)")
	a._on_hit(e2)
	check(e2.get_node_or_null("ChainStatic") != null, "alvo do QUIQUE: estática do raio")
	check(is_equal_approx(e2.taken, 8.0 + 5.0), "alvo do QUIQUE: 8 (falloff) + 5 do raio (veio %s)" % e2.taken)
	clear_world(world)
	await process_frame

	# --- 2) Clone do split herda o elemental inteiro ---
	var t1 := make_enemy(world, Vector2(0, 0))
	make_enemy(world, Vector2(60, 0))
	make_enemy(world, Vector2(-60, 0))
	var b := new_arrow()
	b.is_chain = true
	b.chain_count = 2
	b.chain_dmg_pct = 0.5
	b.is_ice = true
	b.freeze_duration = 3.3
	b.freeze_dps = 8.0
	b.ice_area_enabled = true
	b.ice_area_slow_factor = 0.5
	b.ice_area_lifetime = 4.2
	b.is_fire = true
	b.burn_dps = 7.0
	b.burn_duration = 3.5
	b.burn_final_bonus = 5.0
	b.burn_max_stacks = 3
	b.fire_trail_enabled = true
	b.fire_trail_dps = 6.0
	b.fire_trail_scale = 1.25
	b.is_ricochet = true
	b.ricochet_hops_remaining = 2
	b.ricochet_splits_remaining = 1
	b.damage = 10.0
	world.add_child(b)
	b.global_position = Vector2(0, 0)
	b._on_hit(t1)
	await process_frame
	var clones: Array = arrows_in(world).filter(func(x): return x != b)
	check(clones.size() == 1, "split gerou 1 clone (veio %d)" % clones.size())
	if clones.size() == 1:
		var c: Node = clones[0]
		check(bool(c.is_chain), "clone: visual amarelo do raio (is_chain)")
		check(c.get_node_or_null("ElementGlow") != null, "clone: brilho elemental")
		check(bool(c.is_ice), "clone: gelo (is_ice)")
		check(is_equal_approx(c.freeze_duration, 3.3) and is_equal_approx(c.freeze_dps, 8.0), "clone: params do congelamento")
		check(bool(c.ice_area_enabled) and is_equal_approx(c.ice_area_slow_factor, 0.5) and is_equal_approx(c.ice_area_lifetime, 4.2), "clone: área de gelo do L2")
		check(int(c.burn_max_stacks) == 3, "clone: stacks do fogo (veio %d)" % int(c.burn_max_stacks))
		check(is_equal_approx(c.burn_final_bonus, 5.0), "clone: bônus final do fogo")
		check(bool(c.fire_trail_enabled) and is_equal_approx(c.fire_trail_dps, 6.0) and is_equal_approx(c.fire_trail_scale, 1.25), "clone: rastro de fogo da flecha")
	clear_world(world)
	await process_frame

	# --- 3) Clone de Maré: lento, alcance e splash iguais à bolha original ---
	var u1 := make_enemy(world, Vector2(0, 0))
	make_enemy(world, Vector2(60, 0))
	make_enemy(world, Vector2(-60, 0))
	var w := new_arrow()
	w.is_tide = true
	w.speed = 120.0
	w.lifetime = 2.2
	w.tide_splash_damage = 3.0
	w.is_ricochet = true
	w.ricochet_hops_remaining = 2
	w.ricochet_splits_remaining = 1
	w.damage = 10.0
	world.add_child(w)
	w.global_position = Vector2(0, 0)
	w._perform_ricochet(u1)
	await process_frame
	var wc: Array = arrows_in(world).filter(func(x): return x != w)
	check(wc.size() == 1, "maré: split gerou 1 clone")
	if wc.size() == 1:
		check(is_equal_approx(wc[0].speed, 120.0), "clone maré: velocidade lenta (veio %s)" % wc[0].speed)
		check(is_equal_approx(wc[0].lifetime, 2.2), "clone maré: alcance (veio %s)" % wc[0].lifetime)
		check(is_equal_approx(wc[0].tide_splash_damage, 3.0), "clone maré: splash do debuff")
	clear_world(world)
	await process_frame

	# --- 4) Clone de Pedra: mesmo tamanho da pedra (L2+) ---
	var s1 := make_enemy(world, Vector2(0, 0))
	make_enemy(world, Vector2(60, 0))
	make_enemy(world, Vector2(-60, 0))
	var st := new_arrow()
	st.is_stone = true
	st.stone_size_scale = 1.4
	st.is_ricochet = true
	st.ricochet_hops_remaining = 2
	st.ricochet_splits_remaining = 1
	st.damage = 10.0
	world.add_child(st)
	st.global_position = Vector2(0, 0)
	st._perform_ricochet(s1)
	await process_frame
	var sc: Array = arrows_in(world).filter(func(x): return x != st)
	check(sc.size() == 1, "pedra: split gerou 1 clone")
	if sc.size() == 1:
		check(is_equal_approx(sc[0].stone_size_scale, 1.4), "clone pedra: tamanho da pedra (veio %s)" % sc[0].stone_size_scale)
		check(is_equal_approx(sc[0].lifetime, st.STONE_RICOCHET_LIFETIME), "clone pedra: quique curto")
	clear_world(world)
	await process_frame

	# --- 5) Física real: o clone do split NÃO re-acerta o alvo do quique ---
	# (ele nasce em cima desse inimigo). Os dois galhos do split têm que chegar
	# nos outros dois inimigos.
	var p1 := make_body_enemy(world, Vector2(40, 0))
	var p2 := make_body_enemy(world, Vector2(40, 100))
	var p3 := make_body_enemy(world, Vector2(40, -100))
	await physics_frame
	await physics_frame
	var r := new_arrow()
	r.is_ricochet = true
	r.ricochet_hops_remaining = 1
	r.ricochet_splits_remaining = 1
	r.damage = 10.0
	r.position = Vector2(0, 0)
	world.add_child(r)
	r.set_direction(Vector2.RIGHT)
	for i in 90:
		await physics_frame
	check(int(p1.hits) == 1, "alvo do quique leva 1 hit só (veio %d)" % int(p1.hits))
	check(int(p2.hits) == 1 and int(p3.hits) == 1, "split chega nos 2 outros inimigos (veio %d/%d)" % [int(p2.hits), int(p3.hits)])

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
