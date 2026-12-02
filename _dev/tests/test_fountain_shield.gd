extends SceneTree

# Escudo da Fonte (nv2+): anula por inteiro a PRÓXIMA instância de dano (golpe
# direto ou tick de veneno). Um por vez. Gates que já anulam o golpe (i-frames,
# esquiva, Escudo de Água, godmode) vêm antes e não gastam o escudo.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	root.get_node("GameState").dev_godmode = false
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	await process_frame
	p.damage_reduction_pct = 0.0
	p.hp = 100.0

	check(not p.has_fountain_shield, "começa sem escudo")
	check(p.grant_fountain_shield() == true and p.has_fountain_shield, "grant liga o escudo")
	check(p.grant_fountain_shield() == false and p.has_fountain_shield, "2º grant: já tinha, devolve false")

	p.take_damage(50.0, "test")
	check(is_equal_approx(p.hp, 100.0), "golpe com escudo: sem dano (hp %s)" % p.hp)
	check(not p.has_fountain_shield, "golpe gasta o escudo")

	p.take_damage(50.0, "test")
	check(is_equal_approx(p.hp, 50.0), "sem escudo: toma o dano (hp %s)" % p.hp)

	# I-frames anulam o golpe antes: escudo fica.
	p.grant_fountain_shield()
	p._iframes_remaining = 1.0
	p.take_damage(20.0, "test")
	check(is_equal_approx(p.hp, 50.0) and p.has_fountain_shield, "i-frames: sem dano e escudo mantido")
	p._iframes_remaining = 0.0

	# Tick de veneno também é uma instância de dano.
	p._apply_poison_tick(3.0)
	check(is_equal_approx(p.hp, 50.0), "tick de veneno com escudo: sem dano (hp %s)" % p.hp)
	check(not p.has_fountain_shield, "tick de veneno gasta o escudo")
	p._apply_poison_tick(3.0)
	check(is_equal_approx(p.hp, 47.0), "tick sem escudo: toma dano (hp %s)" % p.hp)

	# Bolha visual acompanha o escudo.
	p.grant_fountain_shield()
	await process_frame
	check(p._fountain_shield_bubble != null and is_instance_valid(p._fountain_shield_bubble), "bolha aparece com o escudo")
	p.take_damage(10.0, "test")
	await process_frame
	check(p._fountain_shield_bubble == null, "bolha sai quando o escudo bloqueia")

	# Golpe bloqueado leva junto os efeitos aplicados pelo MESMO golpe (tiro do
	# inseto: take_damage → apply_slow → apply_poison na mesma chamada).
	await process_frame
	p.hp = 100.0
	p.grant_fountain_shield()
	p.take_damage(10.0, "insect")
	p.apply_slow(0.5, 2.0)
	p.apply_poison(30.0, 3.0)
	p.apply_stun(1.0)
	check(is_equal_approx(p.hp, 100.0) and p._poison_remaining <= 0.0, "veneno do golpe bloqueado nao gruda")
	check(p._slow_remaining <= 0.0, "lentidao do golpe bloqueado nao pega")
	check(p._stun_remaining <= 0.0, "stun do golpe bloqueado nao pega")
	# Frame seguinte: efeitos voltam a funcionar normalmente.
	await process_frame
	p.apply_poison(30.0, 3.0)
	p.apply_slow(0.5, 2.0)
	check(p._poison_remaining > 0.0 and p._slow_remaining > 0.0, "proximo golpe (sem escudo) aplica veneno e lentidao")

	quit(1 if failures > 0 else 0)
