extends SceneTree

# Chuva de Flechas — a flecha da chuva (modo `is_rain` da arrow.gd):
# nasce no ponto de impacto, o desenho cai de cima, sem colisão na queda; ao tocar
# o chão acerta no máx. 1 inimigo (raio 12) com dano + elemental em força de flecha
# extra, SEM os efeitos de outros upgrades (perfuração, gráviton, ricochete,
# espectral, Arbusto, Esquivando, Adrenalina, knockback). Crítico SIM, igual a flecha
# extra normal (Rafa, 2026-12-03): acerto, queima, cadeia, gelo, maldição, Pedra.
# Cadeia e stun da Pedra: no máx. 1 por chuva (ArrowRainCtx), sem tocar os tokens
# do ataque normal.

const STONE_AOE_PATH: String = "res://scripts/skills/stone_aoe.gd"
const ICE_SLOW_AREA_PATH: String = "res://scripts/skills/ice_slow_area.gd"
const LAND_WAIT: float = 0.4

var failures: int = 0
var world: Node2D
var p: Node2D
var base_arrow_dmg: float = 0.0
# Nós adicionados ao mundo (pra pegar StoneAoE / IceSlowArea, que se auto-destroem).
var added: Array = []


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _on_world_child(n: Node) -> void:
	var sc: Script = n.get_script()
	var path: String = sc.resource_path if sc != null else ""
	var rec := {"node": n, "path": path}
	if path == STONE_AOE_PATH:
		rec["radius"] = float(n.radius)
		rec["stun"] = float(n.stun_duration)
	added.append(rec)


func _added_with(path: String) -> Array:
	return added.filter(func(r): return r["path"] == path)


func mk_enemy(pos: Vector2, groups: Array = ["enemy"], hp: float = 1000.0) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\n" \
		+ "var hp: float = 1000.0\n" \
		+ "var speed: float = 40.0\n" \
		+ "var taken: float = 0.0\n" \
		+ "var hits: int = 0\n" \
		+ "var knocked: bool = false\n" \
		+ "var stunned: int = 0\n" \
		+ "var max_stun: float = 0.0\n" \
		+ "var _stun_remaining: float = 0.0\n" \
		+ "var _crit_pending: bool = false\n" \
		+ "var crit_hits: int = 0\n" \
		+ "func take_damage(a: float, _b = null, _c = null, _d = null) -> void:\n" \
		+ "\thp -= a\n\ttaken += a\n\thits += 1\n" \
		+ "\tif _crit_pending:\n\t\tcrit_hits += 1\n\t\t_crit_pending = false\n" \
		+ "func apply_knockback(_dir, _s) -> void:\n\tknocked = true\n" \
		+ "func apply_stun(t: float) -> void:\n\tstunned += 1\n\tmax_stun = maxf(max_stun, t)\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.hp = hp
	for g in groups:
		e.add_to_group(g)
	world.add_child(e)
	e.global_position = pos
	return e


func clear_world() -> void:
	for c in world.get_children():
		# Sons têm timer próprio de limpeza (lambda que os captura): deixa eles.
		if c == p or c is AudioStreamPlayer or c is AudioStreamPlayer2D:
			continue
		c.free()
	added.clear()


func reset_player() -> void:
	p._diamond_upgrade_id = ""
	p.perfuracao_level = 0
	p.graviton_level = 0
	p.repulsor_level = 0
	p.ricochet_arrow_level = 0
	p.spectral_arrow_level = 0
	p.critical_chance_level = 0
	p.chain_lightning_level = 0
	p.fire_arrow_level = 0
	p.curse_arrow_level = 0
	p.ice_arrow_level = 0
	p.stone_arrow_level = 0
	p.tide_arrow_level = 0
	p.esquivando_level = 0
	p.adrenalina_level = 0
	p.arbusto_hide_active = false
	p.arbusto_hide_arrow_bonus_damage = 0.0
	p.arbusto_hide_heal_per_hit = 0.0


# Dano esperado da flecha de chuva (sem elemental que mexa no dano).
func rain_dmg(mult: float) -> float:
	return base_arrow_dmg * p.arrow_damage_multiplier * mult * p._mare_damage_factor() * p._cajado_arrow_factor()


# Crítico com critical_chance_level 4 (chance 100%): mult do acerto direto/cadeia/
# Pedra e o tick de DoT critado (roll_crit_dot: +bônus%, mínimo +1).
func crit_mult() -> float:
	return 1.0 + p._crit_damage_bonus(mini(p.critical_chance_level - 1, 3))


func crit_tick(base: float) -> float:
	return base + maxf(base * (crit_mult() - 1.0), 1.0)


# A diferença de dano é um múltiplo inteiro (>= 1) do tick critado?
func is_crit_ticks(diff: float, base_tick: float) -> bool:
	var ct: float = crit_tick(base_tick)
	var n: int = roundi(diff / ct)
	return n >= 1 and is_equal_approx(diff, n * ct)


func wait_land() -> void:
	await create_timer(LAND_WAIT).timeout
	await process_frame
	await process_frame


func _initialize() -> void:
	world = Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	p = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	await process_frame
	p._diamond_upgrade_id = ""
	p.global_position = Vector2.ZERO
	world.child_entered_tree.connect(_on_world_child)
	var probe: Node = p.arrow_scene.instantiate()
	base_arrow_dmg = float(probe.damage)
	probe.free()

	await t_ctx()
	await t_basic()
	await t_exclusions()
	await t_arbusto()
	await t_esquivando_adrenalina()
	await t_fire()
	await t_ice()
	await t_curse()
	await t_chain()
	await t_chain_diamond_static()
	await t_chain_shielded()
	await t_stone()
	await t_tide()
	await t_allies()
	await t_normal_shot_intact()

	print("RESULT failures=", failures)
	quit(1 if failures > 0 else 0)


func t_ctx() -> void:
	var ctx := ArrowRainCtx.new()
	check(ctx.try_chain() and not ctx.try_chain(), "ctx: try_chain só true na 1ª")
	check(ctx.try_stun() and not ctx.try_stun(), "ctx: try_stun só true na 1ª")
	check(ctx.chain_used and ctx.stun_used, "ctx: flags marcadas")
	check(not ctx.static_stun_used, "ctx: estática separada do stun da Pedra")
	check(ctx.try_static_stun() and not ctx.try_static_stun(), "ctx: try_static_stun só true na 1ª")


func t_basic() -> void:
	reset_player()
	clear_world()
	var enemy := mk_enemy(Vector2(200, 150))
	var near := mk_enemy(Vector2(208, 150))   # dentro de 12px, mas mais longe que `enemy`
	var other := mk_enemy(Vector2(220, 150))  # 20px: fora do raio de impacto
	var before_src: float = float(p.stats_damage_dealt_by_source.get("arrow_rain", 0.0))
	var ctx := ArrowRainCtx.new()
	var a: Node = p._spawn_rain_arrow(enemy.global_position, 0.5, ctx)
	check(a != null and a.is_rain, "spawn_rain_arrow devolve flecha em modo chuva")
	check(a.rain_ctx == ctx, "ctx carimbado na flecha")
	check(not a.body_entered.is_connected(a._on_hit), "sem colisão na queda")
	check(a.global_position.is_equal_approx(enemy.global_position), "origem no ponto de impacto")
	check(is_equal_approx(a.rotation, PI / 2.0), "aponta pra baixo")
	var spr := a.get_node("Sprite2D") as Node2D
	check(spr.position.x < -40.0, "desenho começa deslocado pra cima (x local=%s)" % spr.position.x)
	check(a.trail == null or not a.trail.visible, "rastro escondido")
	check(a.telemetry_source_id == "arrow_rain" and a.telemetry_source_id_extra == "", "telemetria arrow_rain")
	check(a.volley_id == -1, "volley_id -1 (fora do Esquivando/Adrenalina)")
	check(a.RAIN_FALL_HEIGHT == 90.0 and a.RAIN_FALL_TIME == 0.25 and a.RAIN_IMPACT_RADIUS == 12.0 \
		and a.RAIN_STONE_SPLASH_RADIUS == 20.0 and a.RAIN_STICK_TIME == 0.6, "constantes da chuva")
	check(enemy.taken == 0.0, "nada de dano antes de tocar o chão")
	await wait_land()
	var exp: float = rain_dmg(0.5)
	check(is_equal_approx(enemy.taken, exp), "acerta 1 inimigo com 50%% (veio %s, esperado %s)" % [enemy.taken, exp])
	check(enemy.hits == 1, "um único hit no alvo")
	check(not enemy.knocked, "sem knockback")
	check(near.taken == 0.0, "só 1 alvo por flecha (vizinho a 8px intacto)")
	check(other.taken == 0.0, "só 1 alvo por flecha (raio 12: inimigo a 20px intacto)")
	var after_src: float = float(p.stats_damage_dealt_by_source.get("arrow_rain", 0.0))
	check(is_equal_approx(after_src - before_src, exp), "painel de dano: fonte arrow_rain")
	check(is_instance_valid(a) and a.is_stuck, "sem pedra/maré: fica cravada no chão")
	# Chão vazio: sem dano em ninguém, crava e some.
	clear_world()
	var far := mk_enemy(Vector2(400, 150))
	var b: Node = p._spawn_rain_arrow(Vector2(300, 150), 0.5, ArrowRainCtx.new())
	await wait_land()
	check(far.taken == 0.0, "chão vazio: ninguém toma dano")
	check(is_instance_valid(b) and b.is_stuck, "chão vazio: crava")
	await create_timer(1.3).timeout
	await process_frame
	check(not is_instance_valid(b), "cravada some depois (0.6s + fade)")


func t_exclusions() -> void:
	reset_player()
	clear_world()
	p.perfuracao_level = 4
	p.graviton_level = 4
	p.repulsor_level = 4
	p.ricochet_arrow_level = 4
	p.spectral_arrow_level = 4
	p.critical_chance_level = 4  # 100% crit
	p._spectral_kill_counter = 1  # o próximo kill de flecha normal soltaria espectral
	var enemy := mk_enemy(Vector2(200, 150), ["enemy"], 1.0)  # morre no hit
	var a: Node = p._spawn_rain_arrow(enemy.global_position, 0.5, ArrowRainCtx.new())
	check(not a.is_piercing, "sem perfuração")
	check(not a.is_graviton, "sem gráviton")
	check(not a.is_repulsor, "sem repulsor")
	check(not a.is_ricochet, "sem ricochete")
	check(a.suppress_spectral, "espectral suprimida")
	check(is_equal_approx(a.pierce_first_dmg_mult, 1.0), "sem bônus de perfuração no 1º alvo")
	var exp: float = rain_dmg(0.5)
	check(is_equal_approx(a.damage, exp), "dano carimbado = 50%")
	await wait_land()
	check(crit_mult() > 1.0, "crit 100%: multiplicador > 1")
	check(is_equal_approx(enemy.taken, exp * crit_mult()), "acerto crita com 100%% de crit (veio %s, esperado %s)" % [enemy.taken, exp * crit_mult()])
	check(enemy.crit_hits == 1, "acerto marcado como crítico (número amarelo)")
	check(not enemy.knocked, "sem knockback (nem o 2× do crit)")
	var spectrals: int = 0
	for c in world.get_children():
		if "is_spectral" in c and c.is_spectral:
			spectrals += 1
	check(spectrals == 0, "kill da chuva não solta espectral")
	check(p._spectral_kill_counter == 1, "kill da chuva não conta pro contador da espectral")


func t_arbusto() -> void:
	reset_player()
	clear_world()
	p.arbusto_hide_active = true
	p.arbusto_hide_arrow_bonus_damage = 5.0
	p.arbusto_hide_heal_per_hit = 3.0
	var enemy := mk_enemy(Vector2(200, 150))
	var a: Node = p._spawn_rain_arrow(enemy.global_position, 0.5, ArrowRainCtx.new())
	check(is_equal_approx(a.damage, rain_dmg(0.5)), "Arbusto: sem +dano do esconderijo")
	check(a.arbusto_heal_on_hit == 0.0, "Arbusto: sem cura por hit")
	check(a.modulate == Color.WHITE, "Arbusto: sem tinta verde")
	# Controle: tiro normal no esconderijo continua com bônus/cura/tinta.
	var n: Node = p._spawn_arrow(Vector2.RIGHT, 1.0, false, false)
	check(n.arbusto_heal_on_hit == 3.0 and n.modulate != Color.WHITE, "Arbusto: tiro normal intacto")
	await wait_land()
	reset_player()


func t_esquivando_adrenalina() -> void:
	reset_player()
	clear_world()
	p.esquivando_level = 4  # L4: todo hit de flecha daria stack
	p.adrenalina_level = 3
	p._adrenalina_skill_remaining = 5.0
	p._adrenalina_heal_last_shot = -999
	p.hp = 50.0
	var stacks_before: int = p._esquivando_stacks
	var enemy := mk_enemy(Vector2(200, 150))
	p._spawn_rain_arrow(enemy.global_position, 0.5, ArrowRainCtx.new())
	await wait_land()
	check(enemy.taken > 0.0, "Esquivando/Adrenalina: a flecha acertou")
	check(p._esquivando_stacks == stacks_before, "Esquivando: sem stack")
	check(is_equal_approx(p.hp, 50.0), "Adrenalina: sem cura (hp %s)" % p.hp)
	check(p._adrenalina_heal_last_shot == -999, "Adrenalina: adrenalina_try_heal não chamado")
	p._adrenalina_skill_remaining = 0.0
	p.hp = p.max_hp
	reset_player()


func _child_of(node: Node, cls) -> Node:
	for c in node.get_children():
		if is_instance_of(c, cls):
			return c
	return null


func t_fire() -> void:
	reset_player()
	clear_world()
	p.fire_arrow_level = 1
	p.critical_chance_level = 4  # 100% crit: queima crita igual flecha extra normal
	var enemy := mk_enemy(Vector2(200, 150))
	var a: Node = p._spawn_rain_arrow(enemy.global_position, 0.5, ArrowRainCtx.new())
	check(a.is_fire, "Fogo: flecha de fogo")
	check(is_equal_approx(a.burn_dps, p._fire_burn_dps() * 0.6), "Fogo: queima a 60% (flecha extra)")
	check(not a.fire_trail_enabled, "Fogo L1: sem rastro")
	check((a.get_node("FireSprite") as Node2D).position.x < -40.0, "Fogo: desenho de fogo também cai")
	await wait_land()
	var dot: Node = _child_of(enemy, BurnDoT)
	check(dot != null, "Fogo: inimigo queimando após o pouso")
	var t0: float = enemy.taken
	await create_timer(0.75).timeout
	await process_frame
	var tick: float = p._fire_burn_dps() * 0.6 * 0.5
	var diff: float = enemy.taken - t0
	check(is_crit_ticks(diff, tick), "Fogo: ticks da queima critam (dif %s, tick critado %s)" % [diff, crit_tick(tick)])
	# L4 (rastro sempre ligado no tiro normal): chuva continua sem rastro.
	p.fire_arrow_level = 4
	var b: Node = p._spawn_rain_arrow(Vector2(300, 300), 0.5, ArrowRainCtx.new())
	check(not b.fire_trail_enabled, "Fogo L4: chuva sem rastro de fogo da flecha")
	var n: Node = p._spawn_arrow(Vector2.RIGHT, 1.0, false, false)
	check(n.fire_trail_enabled, "Fogo L4: tiro normal mantém o rastro")
	await wait_land()
	reset_player()


func t_ice() -> void:
	reset_player()
	clear_world()
	p.ice_arrow_level = 2
	p.critical_chance_level = 4
	var enemy := mk_enemy(Vector2(200, 150))
	var a: Node = p._spawn_rain_arrow(enemy.global_position, 0.5, ArrowRainCtx.new())
	check(a.is_ice, "Gelo: flecha de gelo")
	check(is_equal_approx(a.freeze_dps, p._ice_freeze_dps() * 0.6), "Gelo: congelamento a 60%")
	check(not a.is_primary_arrow, "Gelo: flecha extra (is_primary_arrow false)")
	await wait_land()
	var fd: Node = _child_of(enemy, FreezeDebuff)
	check(fd != null, "Gelo: inimigo congelado")
	check(_added_with(ICE_SLOW_AREA_PATH).is_empty(), "Gelo L2: chuva NÃO cria a área de lentidão")
	var t0: float = enemy.taken
	await create_timer(0.75).timeout
	await process_frame
	var tick: float = p._ice_freeze_dps() * 0.6 * 0.5
	var diff: float = enemy.taken - t0
	check(is_crit_ticks(diff, tick), "Gelo: ticks do congelamento critam (dif %s, tick critado %s)" % [diff, crit_tick(tick)])
	reset_player()


func t_curse() -> void:
	reset_player()
	clear_world()
	p.curse_arrow_level = 1
	p.critical_chance_level = 4
	var enemy := mk_enemy(Vector2(200, 150))
	var a: Node = p._spawn_rain_arrow(enemy.global_position, 0.5, ArrowRainCtx.new())
	check(a.is_curse and is_equal_approx(a.curse_dps, p._curse_dps() * 0.6), "Maldição: a 60%")
	await wait_land()
	var cd: Node = _child_of(enemy, CurseDebuff)
	check(cd != null, "Maldição: inimigo amaldiçoado")
	var t0: float = enemy.taken
	await create_timer(0.75).timeout
	await process_frame
	var tick: float = p._curse_dps() * 0.6 * 0.5
	var diff: float = enemy.taken - t0
	check(is_crit_ticks(diff, tick), "Maldição: ticks critam (dif %s, tick critado %s)" % [diff, crit_tick(tick)])
	reset_player()


# A e B lado a lado (60px); C no meio, mais perto de ambos. Cadeia L1 = 1 salto pro
# mais próximo → C. Duas cadeias = C toma 2 hits; uma cadeia = 1.
func _chain_case(attack_token_used: bool) -> void:
	clear_world()
	p.chain_lightning_level = 1
	p.critical_chance_level = 4
	p._chain_attack_used = attack_token_used
	var a_e := mk_enemy(Vector2(200, 300))
	var b_e := mk_enemy(Vector2(260, 300))
	var c_e := mk_enemy(Vector2(230, 310))
	var ctx := ArrowRainCtx.new()
	var r1: Node = p._spawn_rain_arrow(a_e.global_position, 0.5, ctx)
	p._spawn_rain_arrow(b_e.global_position, 0.5, ctx)
	var chain_dmg: float = float(r1.damage) * float(r1.chain_dmg_pct)
	await wait_land()
	check(c_e.hits == 1, "Cadeia (token do ataque=%s): só 1 cadeia por chuva (C levou %d hits)" % [attack_token_used, c_e.hits])
	check(is_equal_approx(c_e.taken, chain_dmg * crit_mult()), "Cadeia: salto crita (veio %s, esperado %s)" % [c_e.taken, chain_dmg * crit_mult()])
	check(c_e.crit_hits == 1, "Cadeia: salto marcado como crítico")
	check(ctx.chain_used, "Cadeia: ctx consumido")
	check(p._chain_attack_used == attack_token_used, "Cadeia: não mexe no _chain_attack_used (%s)" % attack_token_used)


func t_chain() -> void:
	reset_player()
	await _chain_case(true)
	await _chain_case(false)
	reset_player()


# Diamante da Cadeia (L2+): a estática do 1º alvo atordoa — no máx. 1× por chuva
# (ctx.static_stun_used), separado do stun da Pedra. Alvos longe um do outro (sem
# salto) e longe do player (fora do auto-raio).
func t_chain_diamond_static() -> void:
	reset_player()
	clear_world()
	p.chain_lightning_level = 2
	p._diamond_upgrade_id = "chain_lightning"
	check(p.chain_diamond_active(), "Diamante da Cadeia ativo")
	var e1 := mk_enemy(Vector2(700, 500))
	var e2 := mk_enemy(Vector2(1000, 500))
	var ctx := ArrowRainCtx.new()
	p._spawn_rain_arrow(e1.global_position, 0.5, ctx)
	p._spawn_rain_arrow(e2.global_position, 0.5, ctx)
	await wait_land()
	check(e1.hits >= 1 and e2.hits >= 1, "Estática: as duas flechas acertam")
	check((e1.stunned > 0) != (e2.stunned > 0), "Estática: mesmo ctx → só 1 atordoamento (e1=%d e2=%d)" % [e1.stunned, e2.stunned])
	check(ctx.static_stun_used, "Estática: ctx.static_stun_used marcado")
	check(not ctx.stun_used, "Estática: não usa o stun da Pedra (stun_used)")
	# Ctx diferentes (2 chuvas, ex.: diamante da chuva): cada uma pode atordoar.
	clear_world()
	var f1 := mk_enemy(Vector2(700, 500))
	var f2 := mk_enemy(Vector2(1000, 500))
	var c1 := ArrowRainCtx.new()
	var c2 := ArrowRainCtx.new()
	p._spawn_rain_arrow(f1.global_position, 0.5, c1)
	p._spawn_rain_arrow(f2.global_position, 0.5, c2)
	await wait_land()
	check(f1.stunned > 0 and f2.stunned > 0, "Estática: ctx diferentes → cada um atordoa (f1=%d f2=%d)" % [f1.stunned, f2.stunned])
	# Alvo em trava (já atordoado pela estática há pouco) não gasta o ctx da chuva.
	clear_world()
	var locked := mk_enemy(Vector2(700, 500))
	var fresh := mk_enemy(Vector2(1000, 500))
	locked.set_meta(&"chain_stun_until", Time.get_ticks_msec() + 100000)
	var c3 := ArrowRainCtx.new()
	p._spawn_rain_arrow(locked.global_position, 0.5, c3)
	await wait_land()
	check(locked.stunned == 0 and not c3.static_stun_used, "Estática: alvo em trava não consome o ctx")
	p._spawn_rain_arrow(fresh.global_position, 0.5, c3)
	await wait_land()
	check(fresh.stunned > 0, "Estática: próximo alvo da mesma chuva ainda pode atordoar")
	reset_player()


func t_chain_shielded() -> void:
	reset_player()
	clear_world()
	p.chain_lightning_level = 1
	var boss := mk_enemy(Vector2(200, 300), ["enemy", "boss_shielded"])
	var minion := mk_enemy(Vector2(230, 300))
	p._spawn_rain_arrow(boss.global_position, 0.5, ArrowRainCtx.new())
	await wait_land()
	check(boss.hits >= 1, "Boss com escudo: flecha bate nele")
	check(minion.hits == 0, "Boss com escudo: cadeia não sai dele")
	reset_player()


func t_stone() -> void:
	reset_player()
	clear_world()
	p.stone_arrow_level = 1
	p.critical_chance_level = 4
	p._stone_stun_attack_used = true  # tiro normal do mesmo ataque já usou o dele
	var e1 := mk_enemy(Vector2(200, 300))
	var e2 := mk_enemy(Vector2(400, 300))
	var ctx := ArrowRainCtx.new()
	var s1: Node = p._spawn_rain_arrow(e1.global_position, 0.5, ctx)
	p._spawn_rain_arrow(e2.global_position, 0.5, ctx)
	check(s1.is_stone, "Pedra: flecha de pedra")
	var s_dmg: float = float(s1.damage)
	var s_stun: float = float(s1.stone_stun_duration)
	await wait_land()
	check(e1.taken > 0.0 and e2.taken > 0.0, "Pedra: as duas acertam")
	# Alvo direto fica fora do dano do próprio respingo: taken = só o acerto critado.
	check(is_equal_approx(e1.taken, s_dmg * crit_mult()), "Pedra: acerto direto crita (veio %s, esperado %s)" % [e1.taken, s_dmg * crit_mult()])
	check((e1.stunned > 0) != (e2.stunned > 0), "Pedra: só 1 atordoamento por chuva (e1=%d e2=%d)" % [e1.stunned, e2.stunned])
	var stunned_e: Node2D = e1 if e1.stunned > 0 else e2
	check(is_equal_approx(stunned_e.max_stun, s_stun * crit_mult()), "Pedra: crítico aumenta o atordoamento (veio %s, esperado %s)" % [stunned_e.max_stun, s_stun * crit_mult()])
	check(ctx.stun_used, "Pedra: ctx consumido")
	check(p._stone_stun_attack_used, "Pedra: não mexe no _stone_stun_attack_used")
	var aoes := _added_with(STONE_AOE_PATH)
	check(aoes.size() == 2 and aoes.all(func(r): return is_equal_approx(r["radius"], 20.0)), "Pedra: respingo com raio 20 no acerto direto")
	check(not is_instance_valid(s1), "Pedra: estilhaça (não crava)")
	# Chão vazio: explode mesmo assim (AoE de queda, raio 20), com crítico.
	clear_world()
	p._stone_stun_attack_used = false
	var side := mk_enemy(Vector2(215, 300))  # 15px: fora do impacto (12), dentro do respingo (20)
	var g: Node = p._spawn_rain_arrow(Vector2(200, 300), 0.5, ArrowRainCtx.new())
	var ref_dmg: float = float(g.stone_aoe_damage)
	await wait_land()
	aoes = _added_with(STONE_AOE_PATH)
	check(aoes.size() == 1 and is_equal_approx(aoes[0]["radius"], 20.0), "Pedra: chão vazio cria StoneAoE com radius 20")
	check(aoes.size() == 1 and aoes[0]["stun"] > 0.0, "Pedra: chão vazio usa o stun da chuva (ctx novo)")
	var exp: float = ref_dmg * 0.8 * crit_mult()
	check(is_equal_approx(side.taken, exp), "Pedra: AoE de chão 80%% critado (veio %s, esperado %s)" % [side.taken, exp])
	check(side.crit_hits == 1, "Pedra: respingo marcado como crítico")
	check(side.stunned > 0, "Pedra: AoE de chão atordoa")
	check(not p._stone_stun_attack_used, "Pedra: chão vazio não consome o token do ataque")
	reset_player()


func t_tide() -> void:
	reset_player()
	clear_world()
	p.tide_arrow_level = 1
	var side := mk_enemy(Vector2(215, 300))  # 15px do ponto de queda
	var a: Node = p._spawn_rain_arrow(Vector2(200, 300), 0.5, ArrowRainCtx.new())
	check(a.is_tide, "Maré: flecha de água")
	await wait_land()
	check(_child_of(side, TideVulnerability) != null, "Maré: chão vazio aplica a vulnerabilidade em área")
	check(not is_instance_valid(a), "Maré: estoura (não crava)")
	# Com alvo: o alvo toma o hit cheio e fica vulnerável.
	clear_world()
	var tgt := mk_enemy(Vector2(200, 300))
	p._spawn_rain_arrow(tgt.global_position, 0.5, ArrowRainCtx.new())
	await wait_land()
	check(tgt.taken > 0.0 and _child_of(tgt, TideVulnerability) != null, "Maré: alvo direto toma dano e debuff")
	reset_player()


func t_allies() -> void:
	reset_player()
	clear_world()
	var cases := [["ally"], ["structure"], ["enemy", "ally"], ["enemy", "structure"], ["enemy", "tank_ally"]]
	var nodes: Array = []
	var x: float = 100.0
	for g in cases:
		var n := mk_enemy(Vector2(x, 400), g)
		nodes.append(n)
		p._spawn_rain_arrow(n.global_position, 0.5, ArrowRainCtx.new())
		x += 80.0
	await wait_land()
	for i in nodes.size():
		check(nodes[i].taken == 0.0, "Aliado/estrutura %s no impacto: sem dano" % [cases[i]])
	# Inimigo morto (hp 0) também não é alvo.
	clear_world()
	var dead := mk_enemy(Vector2(200, 400), ["enemy"], 0.0)
	p._spawn_rain_arrow(dead.global_position, 0.5, ArrowRainCtx.new())
	await wait_land()
	check(dead.hits == 0, "Inimigo morto: não é alvo")


func t_normal_shot_intact() -> void:
	reset_player()
	clear_world()
	var n: Node = p._spawn_arrow(Vector2.RIGHT, 1.0, false, false)
	check(n != null and not n.is_rain, "tiro normal: _spawn_arrow devolve flecha fora do modo chuva")
	check(n.body_entered.is_connected(n._on_hit), "tiro normal: colisão conectada")
	check(n.telemetry_source_id == "arrow_base", "tiro normal: fonte arrow_base")
	check(n.volley_id == p._esquivando_volley_id, "tiro normal: volley_id do player")
	check(n.get_node("Sprite2D").position == Vector2.ZERO, "tiro normal: desenho sem deslocamento")
