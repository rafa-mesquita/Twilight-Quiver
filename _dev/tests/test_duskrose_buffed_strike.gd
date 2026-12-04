extends SceneTree

# Golpe buffado da Duskrose (2026-12-04): 20% dos golpes melee (dash simples e
# cada golpe do duplo) viram buffados — ela fica vermelha desde o dash, a área do
# golpe fica vermelha e o acerto mata na hora, atravessando TUDO (escudos,
# armadura, esquiva, i-frames, Pai do Verde). Só a Vida Infinita do dev protege.
# Todo golpe melee toca o grito "Iaah".

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _count_audio(world: Node) -> int:
	var n: int = 0
	for c in world.get_children():
		if c is AudioStreamPlayer2D:
			n += 1
	return n


func _count_cries(world: Node) -> int:
	var n: int = 0
	for c in world.get_children():
		if c is AudioStreamPlayer2D and (c as AudioStreamPlayer2D).stream != null and String((c as AudioStreamPlayer2D).stream.resource_path).contains("grito"):
			n += 1
	return n


func _new_player(world: Node) -> Node2D:
	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	p._diamond_upgrade_id = ""
	return p


func _protect_everything(p: Node2D) -> void:
	p.has_fountain_shield = true
	p._tide_shield_active_remaining = 4.0
	p._iframes_remaining = 2.0
	p.add_to_group("bush_hidden")
	p.damage_reduction_pct = 0.99


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var gs: Node = root.get_node("GameState")
	gs.dev_godmode = false
	gs.dev_duskrose_buffed_always = false
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world

	# ---------- Player: take_lethal_hit atravessa tudo ----------
	var p: Node2D = _new_player(world)
	await process_frame
	await process_frame
	_protect_everything(p)
	p.take_lethal_hit("duskrose_dash_buffed")
	check(p.hp == 0.0, "hitkill zera o HP mesmo com escudos/iframes/Verde/armadura")
	check(p.is_dead, "hitkill mata o player")
	check(p.stats_killed_by == "duskrose_dash_buffed", "killcam recebe a fonte do golpe buffado")
	await process_frame

	# Vida Infinita do dev continua protegendo.
	gs.dev_godmode = true
	var p2: Node2D = _new_player(world)
	await process_frame
	var hp_before: float = p2.hp
	p2.take_lethal_hit("duskrose_dash_buffed")
	check(p2.hp == hp_before and not p2.is_dead, "Vida Infinita do dev bloqueia o hitkill")
	gs.dev_godmode = false
	p2.queue_free()
	p.queue_free()
	await process_frame

	# Killcam: label próprio, traduzido.
	var hud_consts: Dictionary = load("res://scripts/ui/hud.gd").get_script_constant_map()
	var labels: Dictionary = hud_consts["_DEATH_SOURCE_LABELS"]
	var key: String = String(labels.get("duskrose_dash_buffed", ""))
	check(key == "HUD_DEATH_BY_DUSKROSE_BUFFED_STRIKE", "fonte buffada mapeia pra key própria da killcam")
	for loc in ["pt_BR", "en", "es", "fr"]:
		TranslationServer.set_locale(loc)
		check(tr(key) != key, "killcam traduzida em " + loc)
	TranslationServer.set_locale("pt_BR")

	# ---------- Duskrose: sorteio, tint, área, golpe, grito ----------
	var player: Node2D = _new_player(world)
	player.global_position = Vector2(260, 200)
	var boss: Node2D = load("res://scenes/enemies/duskrose.tscn").instantiate()
	world.add_child(boss)
	boss.set_physics_process(false)
	await process_frame
	await process_frame
	boss.global_position = Vector2(260, 15)

	check(is_equal_approx(boss.buffed_strike_chance, 0.20), "chance padrão do golpe buffado é 20%")

	# Chance 0 → nunca buffado, sem tint.
	boss.buffed_strike_chance = 0.0
	boss._start_single_dash()
	check(not boss._dash_buffed, "chance 0 não sorteia golpe buffado")
	check(boss.sprite.self_modulate == Color.WHITE, "golpe normal não tinge a Duskrose")
	boss._enter_dash_telegraph()
	check(is_equal_approx(boss._dash_phase_timer, boss.dash_telegraph_duration), "telegraph normal usa o tempo padrão")
	var normal_poly: Polygon2D = boss._dash_indicator.get_child(0) as Polygon2D
	check(normal_poly.color.r == 1.0 and normal_poly.color.g == 1.0, "área normal continua branca")
	boss._enter_dash_return()

	# Chance 1 → buffado, vermelha desde o início do dash.
	boss.buffed_strike_chance = 1.0
	boss.global_position = Vector2(260, 15)
	boss._start_single_dash()
	check(boss._dash_buffed, "chance 1 sorteia golpe buffado")
	check(boss.sprite.self_modulate == boss.BUFFED_TINT, "Duskrose fica vermelha desde o começo do dash")
	boss._enter_dash_telegraph()
	check(is_equal_approx(boss._dash_phase_timer, boss.dash_telegraph_duration), "golpe buffado tem o MESMO telegraph do normal")
	var buffed_poly: Polygon2D = boss._dash_indicator.get_child(0) as Polygon2D
	check(buffed_poly.color.r > 0.8 and buffed_poly.color.g < 0.4 and buffed_poly.color.b < 0.4, "área do golpe buffado é vermelha")

	# Player na área com tudo ligado → morre.
	player.global_position = boss._dash_target_pos
	_protect_everything(player)
	var audio_before: int = _count_audio(world)
	boss._apply_dash_strike()
	check(player.is_dead, "golpe buffado mata mesmo com escudo da fonte/água, iframes, Verde e armadura")
	check(player.stats_killed_by == "duskrose_dash_buffed", "morte registrada como golpe buffado")
	check(_count_audio(world) >= audio_before + 2, "golpe toca impacto + grito")
	boss._enter_dash_return()
	check(boss.sprite.self_modulate == Color.WHITE, "tint vermelho some quando ela volta")
	check(not boss._dash_buffed, "flag do golpe buffado limpa na volta")
	await process_frame

	# Golpe buffado fora da área → nada.
	var player2: Node2D = _new_player(world)
	await process_frame
	player.remove_from_group("player")
	boss.global_position = Vector2(260, 15)
	player2.global_position = Vector2(260, 200)
	boss._start_single_dash()
	boss._enter_dash_telegraph()
	player2.global_position = boss._dash_target_pos + Vector2(200, 0)
	var hp2: float = player2.hp
	boss._apply_dash_strike()
	check(not player2.is_dead and player2.hp == hp2, "golpe buffado fora da área não faz nada")

	# Golpe normal também grita.
	boss._enter_dash_return()
	boss.buffed_strike_chance = 0.0
	boss.global_position = Vector2(260, 15)
	boss._start_single_dash()
	boss._enter_dash_telegraph()
	audio_before = _count_audio(world)
	boss._apply_dash_strike()
	check(_count_audio(world) >= audio_before + 2, "golpe normal também toca o grito")
	boss._enter_dash_return()

	# Rastro no dash: rosa no golpe normal, vermelho no buffado.
	boss.buffed_strike_chance = 0.0
	boss.global_position = Vector2(100, 15)
	player2.global_position = Vector2(400, 300)
	boss._start_single_dash()
	for i in 10:
		boss._tick_dash_phase(1.0 / 60.0)
	var ghosts: Array = get_nodes_in_group("duskrose_afterimage")
	check(ghosts.size() > 0, "dash normal deixa rastro")
	check(ghosts.size() > 0 and ghosts[0].modulate.r == boss.TRAIL_COLOR.r and ghosts[0].modulate.g == boss.TRAIL_COLOR.g, "rastro do dash normal é rosa")
	for g in ghosts:
		g.free()
	boss._enter_dash_return()
	boss.buffed_strike_chance = 1.0
	boss.global_position = Vector2(100, 15)
	boss._start_single_dash()
	for i in 10:
		boss._tick_dash_phase(1.0 / 60.0)
	ghosts = get_nodes_in_group("duskrose_afterimage")
	check(ghosts.size() > 0 and ghosts[0].modulate.g == boss.BUFFED_TRAIL_COLOR.g and ghosts[0].modulate.r == boss.BUFFED_TRAIL_COLOR.r, "rastro do dash buffado é vermelho")
	check(boss.TRAIL_COLOR.b > 0.5 and boss.BUFFED_TRAIL_COLOR.g < 0.35, "rosa tem azul, vermelho não tem verde")
	boss._enter_dash_return()
	var n_after_return: int = get_nodes_in_group("duskrose_afterimage").size()
	boss._tick_dash_phase(0.2)
	check(get_nodes_in_group("duskrose_afterimage").size() == n_after_return, "volta pra patrulha não deixa rastro")

	# Grito cronometrado: começa durante o dash pra TERMINAR junto com o golpe,
	# toca uma vez só, e é mais suave que o impacto.
	check(boss.battle_cry_volume_db <= -12.0, "grito mais suave (%.1f dB)" % boss.battle_cry_volume_db)
	boss.buffed_strike_chance = 0.0
	boss.global_position = Vector2(60, 15)
	player2.global_position = Vector2(500, 330)
	var cry_before: int = _count_cries(world)
	boss._cast_dash_attack(false)
	var t: float = 0.0
	var t_cry: float = -1.0
	var t_strike: float = -1.0
	var cries: int = 0
	var dt: float = 1.0 / 60.0
	while t < 5.0 and t_strike < 0.0:
		var was: bool = boss._cry_played
		boss._tick_dash_phase(dt)
		t += dt
		if boss._cry_played and not was:
			t_cry = t
			cries += 1
		if boss._dash_strike_done:
			t_strike = t
	var cry_len: float = boss._cry_stream.get_length()
	check(t_cry > 0.0 and t_strike > 0.0, "grito e golpe aconteceram")
	check(absf((t_strike - t_cry) - cry_len) <= 2.0 * dt, "fim do grito cai no golpe (antecedência %.2fs, áudio %.2fs)" % [t_strike - t_cry, cry_len])
	var cry_players: int = _count_cries(world) - cry_before
	check(cries == 1 and cry_players == 1, "grito toca uma vez só por golpe (%d players)" % cry_players)
	boss._enter_dash_return()

	# Toggle dev força 100%.
	gs.dev_duskrose_buffed_always = true
	boss.global_position = Vector2(260, 15)
	boss._start_single_dash()
	check(boss._dash_buffed, "toggle dev força golpe buffado mesmo com chance 0")
	boss._enter_dash_return()
	gs.dev_duskrose_buffed_always = false

	print("RESULT failures=", failures)
	quit(0 if failures == 0 else 1)
