extends Node

# Prévia do golpe buffado da Duskrose NO JOGO (main.tscn em dev mode, wave 14).
# Roteiro: golpe normal (acerta, grito) → buffado com o player saindo da área
# vermelha → dash duplo buffado → buffado com Escudo da Fonte (mata mesmo assim)
# → tela de morte. Os outros poderes dela ficam travados pra focar no golpe.
# Rodar com janela + --write-movie:
#   "$G" --path . --fixed-fps 60 --write-movie out.avi --quit-after 3600 res://_dev/ferramentas-duskrose/previa_golpe_buffado.tscn

const MAIN := "res://scenes/main.tscn"


class Director extends Node:
	var boss: Node2D
	var player: Node2D
	var frames: int = 0
	var hold_action: String = ""

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		# Janela sem foco dispara o auto-pause do HUD; o painel dev cobre a tela.
		var hud: Node = get_tree().get_first_node_in_group("hud")
		if hud != null and bool(hud.get("_pause_visible")):
			hud._close_pause()
		var dp: Node = get_tree().root.find_child("DevPanel", true, false)
		if dp != null and dp.has_method("_set_panel_visible") and dp.panel.visible:
			dp._set_panel_visible(false)
		if dp != null and dp.toggle_btn.visible:
			dp.toggle_btn.visible = false

	func _physics_process(_delta: float) -> void:
		frames += 1
		if hold_action != "":
			Input.action_press(hold_action)
		boss = _find_boss()
		if boss != null and is_instance_valid(boss):
			# Só o dash: trava rotação de poderes, shield e dark balls.
			boss._power_cd = 999.0
			boss._first_power_done = true
			boss._shield_cd_remaining = 999.0
			boss._dark_ball_cd = 999.0
			if boss._shield_active:
				boss._deactivate_shield()
		# Sem minions atrapalhando a cena.
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and not ("buffed_strike_chance" in e) and not e.is_queued_for_deletion():
				e.queue_free()

	func mark(label: String) -> void:
		print("MARK %s frame=%d t=%.2f" % [label, frames, frames / 60.0])

	func wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, true).timeout

	func wait_until(cond: Callable, timeout: float) -> void:
		var t := 0.0
		while not cond.call() and t < timeout:
			await get_tree().physics_frame
			t += 1.0 / 60.0

	func hold(action: String, sec: float) -> void:
		var p0: Vector2 = player.global_position
		hold_action = action
		await wait(sec)
		hold_action = ""
		Input.action_release(action)
		print("MOVE %s %s -> %s" % [action, p0, player.global_position])

	func place_player(pos: Vector2) -> void:
		player.global_position = pos
		player.velocity = Vector2.ZERO

	func dash_and_wait(double: bool) -> void:
		boss = _find_boss()
		boss._cast_dash_attack(double)
		await wait_until(func() -> bool: return boss._dash_phase.is_empty(), 8.0)

	func run() -> void:
		GameState.dev_godmode = false
		GameState.dev_duskrose_buffed_always = false
		await wait_until(func() -> bool: return get_tree().get_first_node_in_group("player") != null, 10.0)
		await wait(1.0)
		player = get_tree().get_first_node_in_group("player") as Node2D
		player._diamond_upgrade_id = ""
		DevActions.start_wave(get_tree(), 14)
		await wait_until(func() -> bool: return _find_boss() != null, 20.0)
		boss = _find_boss()
		mark("boss_spawned")
		# Espera a cinematic de intro acabar (player volta a andar).
		await wait(1.0)
		await wait_until(func() -> bool:
			var cam: Node = get_tree().get_first_node_in_group("camera")
			return cam == null or not bool(cam.get("cinematic_mode")), 25.0)
		await wait(2.0)
		player = get_tree().get_first_node_in_group("player") as Node2D
		player.max_hp = 300.0
		player.hp = 300.0
		player.hp_changed.emit(player.hp, player.max_hp)
		mark("ready")

		# 1) Golpe normal: área branca, acerta, grito.
		boss.buffed_strike_chance = 0.0
		place_player(Vector2(250, 230))
		mark("normal")
		await dash_and_wait(false)
		await wait(1.2)

		# 2) Golpe buffado: vermelha desde o dash, player sai da área a tempo.
		boss.buffed_strike_chance = 1.0
		place_player(Vector2(330, 220))
		mark("buffed_escape")
		boss._cast_dash_attack(false)
		# Reage quando ela fica vermelha (o alvo do dash já está fixado).
		await wait(0.3)
		await hold("move_left", 1.2)
		await wait_until(func() -> bool: return boss._dash_phase.is_empty(), 6.0)
		await wait(1.2)

		# 3) Dash duplo: 1º normal, 2º buffado (sorteio por golpe).
		mark("double")
		boss.buffed_strike_chance = 0.0
		place_player(Vector2(200, 240))
		boss._cast_dash_attack(true)
		await wait_until(func() -> bool: return boss._dash_phase == "return", 4.0)
		boss.buffed_strike_chance = 1.0
		await wait_until(func() -> bool: return boss._dash_phase == "dashing", 4.0)
		await wait(0.25)
		await hold("move_down", 1.2)
		await wait_until(func() -> bool: return boss._dash_phase.is_empty(), 6.0)
		await wait(1.2)

		# 4) Buffado com Escudo da Fonte: atravessa e mata.
		mark("buffed_kill")
		player.grant_fountain_shield()
		place_player(Vector2(280, 230))
		await wait(0.5)
		await dash_and_wait(false)
		mark("dead")
		await wait(9.0)
		mark("end")
		get_tree().quit()

	func _find_boss() -> Node2D:
		for e in get_tree().get_nodes_in_group("enemy"):
			if "buffed_strike_chance" in e:
				return e as Node2D
		return null


func _ready() -> void:
	GameState.dev_mode = true
	var d := Director.new()
	d.name = "PreviaDirector"
	get_tree().root.add_child.call_deferred(d)
	d.ready.connect(d.run, CONNECT_ONE_SHOT)
	get_tree().change_scene_to_file.call_deferred(MAIN)
