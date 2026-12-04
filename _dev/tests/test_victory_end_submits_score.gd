extends SceneTree

# Bug 0.20.5: "Terminar aqui" na vitória da wave 21 não mandava o score pro
# ranking. O HUD chamava submit_run() e trocava de cena NO MESMO FRAME; o cliente
# do leaderboard era filho do HUD, então o HTTPRequest morria junto com a cena
# antes de mandar um único byte.
#
# Teste de ponta a ponta: um servidor TCP LOCAL faz o papel do backend (nada vai
# pra produção). Telemetria é removida (o caminho de release faria flush pro
# backend real). O settings.cfg do jogador é salvo antes e restaurado no fim.

const SETTINGS := "user://settings.cfg"
const NICK := "teste_w21"
const TIME_W21 := 754321

var failures: int = 0
var _backup: PackedByteArray = PackedByteArray()
var _had_settings: bool = false
var _server := TCPServer.new()
var _peers: Array = []
var _received: Dictionary = {}  # peer -> String
var _answered: Dictionary = {}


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


func _finalize() -> void:
	_restore()


# Aceita conexões, junta os bytes de cada uma e responde 201 quando o corpo
# (Content-Length) chegou inteiro.
func _pump_server() -> void:
	while _server.is_connection_available():
		var p: StreamPeerTCP = _server.take_connection()
		_peers.append(p)
		_received[p] = ""
	for p in _peers:
		p.poll()
		if p.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			continue
		var n: int = p.get_available_bytes()
		if n > 0:
			_received[p] += p.get_utf8_string(n)
		var raw: String = _received[p]
		var sep: int = raw.find("\r\n\r\n")
		if sep < 0 or _answered.has(p):
			continue
		var clen: int = 0
		for line in raw.substr(0, sep).split("\r\n"):
			if line.to_lower().begins_with("content-length:"):
				clen = int(line.split(":")[1].strip_edges())
		if raw.substr(sep + 4).to_utf8_buffer().size() >= clen:
			_answered[p] = true
			var body := '{"ok":true}'
			p.put_data(("HTTP/1.1 201 Created\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [body.length(), body]).to_utf8_buffer())


func _posted_runs() -> Array:
	var out: Array = []
	for p in _peers:
		var raw: String = _received[p]
		if raw.begins_with("POST /api/runs"):
			var sep: int = raw.find("\r\n\r\n")
			if sep >= 0:
				var parsed: Variant = JSON.parse_string(raw.substr(sep + 4))
				if typeof(parsed) == TYPE_DICTIONARY:
					out.append(parsed)
	return out


func _leaderboard_clients_alive() -> int:
	var n: int = 0
	for c in root.get_children():
		if c.get_script() == preload("res://scripts/systems/leaderboard_client.gd"):
			n += 1
	return n


func _initialize() -> void:
	_had_settings = FileAccess.file_exists(SETTINGS)
	_backup = _read_settings()
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	await process_frame

	# Backend falso local.
	check(_server.listen(0, "127.0.0.1") == OK, "servidor local escutando")
	LeaderboardClient.base_url_override = "http://127.0.0.1:%d" % _server.get_local_port()

	# Sem telemetria: o caminho de release faria flush pro backend de produção.
	var tel: Node = root.get_node_or_null("Telemetry")
	if tel != null:
		tel.free()

	# Nickname salvo (o envio exige). O settings real volta no fim.
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("player", "nickname", NICK)
	cfg.save(SETTINGS)

	var gs: Node = root.get_node("GameState")
	gs.reset()

	# Cena de jogo mínima: world + player + HUD + wave_manager na wave 21.
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var player: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	var wm_script := GDScript.new()
	wm_script.source_code = "extends Node\nvar wave_number: int = 21\n"
	wm_script.reload()
	var wm := Node.new()
	wm.set_script(wm_script)
	wm.add_to_group("wave_manager")
	world.add_child(wm)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await process_frame
	await process_frame
	player.stats_time_to_w21_ms = TIME_W21
	if player.has_method("apply_upgrade"):
		player.apply_upgrade("fire_arrow")

	check(hud.has_method("end_run_to_menu"), "HUD tem end_run_to_menu (Terminar aqui)")
	# Caminho de release (no editor o build é debug e não auto-envia).
	hud._auto_send_enabled = true

	# Clique em "Terminar aqui": salva, envia e troca pro menu no mesmo frame.
	hud.end_run_to_menu()

	# Dá até ~5s pro POST chegar (local, chega em poucos frames).
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		await process_frame
		_pump_server()
		if not _posted_runs().is_empty() and _answered.size() > 0 and _leaderboard_clients_alive() == 0:
			break

	var runs: Array = _posted_runs()
	check(runs.size() == 1, "Terminar aqui: 1 POST /api/runs chegou no servidor (veio %d)" % runs.size())
	if runs.size() >= 1:
		var r: Dictionary = runs[0]
		check(String(r.get("nickname", "")) == NICK, "payload: nickname")
		check(int(r.get("wave", -1)) == 21, "payload: wave 21 (veio %s)" % str(r.get("wave")))
		check(int(r.get("time_to_w21_ms", -1)) == TIME_W21, "payload: tempo até o 21")
		check(r.has("time_ms"), "payload: time_ms")
		check(String(r.get("version", "")) == str(ProjectSettings.get_setting("application/config/version", "")), "payload: version do projeto")
		check(typeof(r.get("build")) == TYPE_DICTIONARY and (r["build"] as Dictionary).has("upgrades"), "payload: build")
		check(r.has("score"), "payload: score")
	# O cliente que sobreviveu à troca de cena não pode ficar pendurado na raiz.
	check(_leaderboard_clients_alive() == 0, "cliente do leaderboard se libera depois do envio")

	LeaderboardClient.base_url_override = ""
	gs.reset()
	_restore()
	check(_read_settings() == _backup, "settings.cfg do jogador restaurado")
	print("RESULT failures=%d" % failures)
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
