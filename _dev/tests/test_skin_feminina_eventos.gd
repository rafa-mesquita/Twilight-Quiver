extends SceneTree

const SETTINGS := "user://settings.cfg"
const EQUIPMENT := ["midnight_dagger", "golden_bow", "cajado_crepusculo"]

var failures := 0
var world := Node2D.new()
var player: Node
var raids: Node
var hud: Node


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	print("PASS " if condition else "FAIL ", message)
	failures += int(not condition)


func _run() -> void:
	# Este teste simula várias runs na mesma sessão. Desconecta o serviço de rede.
	var telemetry := root.get_node("Telemetry")
	root.remove_child(telemetry)
	var had_settings := FileAccess.file_exists(SETTINGS)
	var saved := FileAccess.get_file_as_bytes(SETTINGS) if had_settings else PackedByteArray()
	ConfigFile.new().save(SETTINGS)
	for id in EQUIPMENT:
		InventoryItems.mark_purchased(id)
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	_new_player()
	await _test_hearts()

	raids = load("res://scripts/systems/wave_manager.gd").new()
	raids.wave1_min_guaranteed_drops = 0
	world.add_child(raids)
	raids.set_process(false)
	hud = get_first_node_in_group("hud")
	# Avançamos os eventos das raids diretamente, sem aguardar telas de introdução.
	hud.remove_from_group("hud")
	_test_start_items()
	_test_round_four()
	raids.stopped = true
	await create_timer(raids.pre_cleared_hold + 0.2).timeout
	world.free()
	telemetry.free()

	if had_settings:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(saved)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	print("FAILURES: ", failures)
	quit(int(failures > 0))


func _new_player() -> void:
	if is_instance_valid(player):
		player.free()
	player = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)


func _test_hearts() -> void:
	var scene := load("res://scenes/pickups/heart.tscn") as PackedScene
	player.life_steal_level = 1
	seed(459)
	for i in 100:
		HeartDrop.try_drop(world, scene, Vector2(30, 0))
		if get_first_node_in_group("heart") != null:
			break
	var heart := get_first_node_in_group("heart") as Node2D
	if heart == null:
		check(false, "o inimigo soltou um coração")
		return
	heart.set("pickup_sound", null)
	player.hp = player.max_hp
	heart.magnet_to_player()
	check(player.get("stats_enemy_hearts_collected") == 0, "iniciar o ímã ainda não coleta o coração")
	# O magnetismo da varredura termina pelo mesmo sinal físico que a coleta manual.
	for i in 90:
		await physics_frame
		if not is_instance_valid(heart) or heart.get("_picked"):
			break
	check(player.get("stats_enemy_hearts_collected") == 1 and player.hp == player.max_hp,
		"coração puxado e tocado com HP cheio conta uma vez")
	var manual: Node2D = scene.instantiate()
	manual.set("pickup_sound", null)
	manual.position = Vector2(100, 0)
	world.add_child(manual)
	manual.body_entered.emit(world)
	player.hp -= 5
	player.heal(5, true)
	check(player.get("stats_enemy_hearts_collected") == 1, "cura aliada e contato de outro corpo não contam")
	manual.body_entered.emit(player)
	manual.body_entered.emit(player)
	check(player.get("stats_enemy_hearts_collected") == 2, "coleta manual conta uma vez por coração")
	await create_timer(0.3).timeout


func _test_start_items() -> void:
	InventoryItems.set_equipped(["midnight_dagger", "midnight_dagger", "retirado", "golden_bow"])
	raids._start_next_wave()
	var stats: Dictionary = hud._collect_run_stats(1)
	check(stats.get("enemy_hearts_collected") == 2, "HUD entrega os corações desta run")
	check(stats.get("started_with_three_items") == false, "save com duplicata e ID órfão tem só dois itens válidos")
	InventoryItems.set_equipped(EQUIPMENT)
	raids._start_next_wave()
	check(hud._collect_run_stats(2).get("started_with_three_items") == false,
		"equipar o terceiro item depois da primeira raid não conta")
	_new_player()
	raids.wave_number = 0
	raids._start_next_wave()
	InventoryItems.set_equipped([])
	check(hud._collect_run_stats(1).get("started_with_three_items") == true,
		"iniciar a raid 1 com três itens válidos registra a condição imediatamente")


func _test_round_four() -> void:
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	world.add_child(shop)
	player.gold = 100
	shop.status_slots[0] = {"id": "damage", "price": 2, "available": true}
	shop._selected_status_idx = 0
	shop._commit_status_only()
	shop.aliado_slots[0] = {"id": "leno", "price": 3, "available": true, "auto_spawn": true}
	shop._selected_aliado_idx = 0
	shop._commit_aliado_no_placement()
	raids.register_structure("res://scenes/world/structures/arrow_tower.tscn", Vector2.ZERO)
	shop.estrutura_slots[0] = {"id": "arrow_tower", "price": 4, "available": true, "upgrade": true}
	shop._selected_estrut_idx = 0
	shop._commit_estrutura_upgrade()
	check(player.gold == 91, "compras de status, pet e melhoria de estrutura efetivamente cobradas")
	player.apply_upgrade("life_steal")  # Recompensa grátis, sem passar pela loja.

	shop.upg_slots[0] = {"id": "multi_arrow", "price": 4, "available": true}
	shop._buy_upgrade(0)
	shop._buy_upgrade(0)
	shop._commit_upgrades_and_close()
	shop._buy_upgrade(0)
	player.gold = 2
	shop._commit_upgrades_and_close()
	check(player.gold == 2 and player.get_upgrade_count("multi_arrow") == 0, "seleção cancelada e pagamento recusado")

	raids.wave_number = 3
	raids._finish_wave()
	raids._start_next_wave()
	check(hud._collect_run_stats(4).get("cleared_w4_without_upgrades") == false,
		"entrar na raid 4 ainda não basta")
	raids._finish_wave()
	check(hud._collect_run_stats(4).get("cleared_w4_without_upgrades") == true,
		"concluir a raid 4 sem comprar upgrades registra antes de abrir a loja")
	player.gold = 10
	shop._commit_upgrades_and_close()
	check(player.gold == 6 and hud._collect_run_stats(4).get("cleared_w4_without_upgrades") == true,
		"compra posterior à quarta raid preserva a conquista")
	shop.free()

	for slot: Dictionary in [
		{"id": "multi_arrow"},
		{"id": "joker", "is_joker": true},
		{"id": "elemental_roulette", "is_roulette": true},
	]:
		_new_player()
		# O coringa tem um alvo elegível e a roleta tem um elemental para trocar.
		player.apply_upgrade("damage")
		for i in 3:
			player.apply_upgrade("fire_arrow")
		raids.wave_number = 3
		shop = load("res://scenes/ui/wave_shop.tscn").instantiate()
		world.add_child(shop)
		slot.merge({"price": 4, "available": true})
		shop.upg_slots[0] = slot
		player.gold = 10
		shop._buy_upgrade(0)
		shop._commit_upgrades_and_close()
		raids.wave_number = 4
		raids._finish_wave()
		check(player.gold == 6 and hud._collect_run_stats(4).get("cleared_w4_without_upgrades") == false,
			"compra confirmada de %s impede o desbloqueio" % slot.id)
		shop.free()
