extends SceneTree

# Run em dev mode não conta: sair/morrer com GameState.dev_mode ligado não grava
# stats de skin/item, não deposita pétalas e não manda run_end. O settings.cfg
# real é salvo antes e restaurado no fim (mesmo se o teste falhar no meio).

const SETTINGS := "user://settings.cfg"

var failures: int = 0
var _backup: PackedByteArray = PackedByteArray()
var _had_settings: bool = false


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _read_settings() -> PackedByteArray:
	if not FileAccess.file_exists(SETTINGS):
		return PackedByteArray()
	return FileAccess.get_file_as_bytes(SETTINGS)


func _restore() -> void:
	if _had_settings:
		var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
		f.store_buffer(_backup)
		f.close()
	elif FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _run_end_count() -> int:
	var t: Node = root.get_node_or_null("Telemetry")
	if t == null:
		return -1
	var n: int = 0
	for e in t._buffer:
		if String(e.get("event_type", "")) == "run_end":
			n += 1
	return n


func _finalize() -> void:
	# Sempre restaura, mesmo se um erro de script abortar o _initialize (o
	# watchdog abaixo garante o quit → _finalize).
	_restore()


func _initialize() -> void:
	_had_settings = FileAccess.file_exists(SETTINGS)
	_backup = _read_settings()
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))

	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var player: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await process_frame
	await process_frame
	player.petals = 40

	var bank_before: int = PetalBank.get_total()
	var bytes_before: PackedByteArray = _read_settings()
	var tel_before: int = _run_end_count()

	root.get_node("GameState").dev_mode = true
	check(hud.has_method("_run_counts") and not hud._run_counts(), "dev mode: run não conta")
	hud._save_run_progress_like_death()
	hud._track_run_end(3)
	check(PetalBank.get_total() == bank_before, "dev mode: pétalas não vão pro banco (%d → %d)" % [bank_before, PetalBank.get_total()])
	check(_read_settings() == bytes_before, "dev mode: settings.cfg intacto (stats/pétalas)")
	check(_run_end_count() == tel_before, "dev mode: nenhum run_end na telemetria")

	# Controle: fora do dev mode a telemetria recebe o run_end (prova que o espião
	# funciona). Não chama o commit de verdade aqui — o settings é restaurado já já.
	root.get_node("GameState").dev_mode = false
	check(hud.has_method("_run_counts") and hud._run_counts(), "fora do dev mode: run conta")
	if tel_before >= 0:
		hud._track_run_end(3)
		check(_run_end_count() == tel_before + 1, "fora do dev mode: run_end entra na fila")

	# Review C1: trapaças do DevPanel não podem vazar pra uma run normal.
	var gs: Node = root.get_node("GameState")
	gs.dev_godmode = true
	gs.dev_mode = false
	check(not hud._run_counts(), "vida infinita ligada: run não conta mesmo fora do dev mode")
	gs.dev_clock_always_drop = true
	gs.dev_force_joker_next_shop = true
	gs.dev_force_roulette_next_shop = true
	gs.pending_respawn_upgrades = {"crit": 2}
	gs.dev_mode = true
	gs.reset()
	check(not gs.dev_mode and not gs.dev_godmode and not gs.dev_clock_always_drop
		and not gs.dev_force_joker_next_shop and not gs.dev_force_roulette_next_shop
		and gs.pending_respawn_upgrades.is_empty(), "GameState.reset limpa todas as flags de dev")
	var ms_src: String = FileAccess.get_file_as_string("res://scripts/ui/map_select.gd")
	check(ms_src.contains("GameState.reset()"), "Iniciar Jogo (map_select) chama GameState.reset()")

	# Review I1: run de dev não manda NENHUM evento de run pra telemetria, e o
	# run_id da telemetria é encerrado ao sair.
	var tel: Node = root.get_node_or_null("Telemetry")
	if tel != null:
		gs.dev_mode = true
		var n0: int = tel._buffer.size()
		tel.track("upgrade_acquired", {"id": "crit"})
		check(tel._buffer.size() == n0, "dev mode: upgrade_acquired não vai pra telemetria")
		tel._run_id = "run-de-dev"
		hud._track_run_end(3)
		check(String(tel._run_id).is_empty(), "dev mode: sair encerra o run_id da telemetria")
		gs.dev_mode = false
		tel.track("upgrade_acquired", {"id": "crit"})
		check(tel._buffer.size() == n0 + 1, "fora do dev mode: evento entra na fila (controle)")
	gs.reset()

	_restore()
	check(_read_settings() == _backup, "settings.cfg do jogador restaurado")
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
