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
	_test_picked()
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


func _picked_live() -> bool:
	return SkinLoadout.evaluate_live_unlocks(hud._collect_run_stats(raids.wave_number)).has("Picked")


func _kill_boss(id: String) -> void:
	var boss: Node = load("res://scenes/enemies/%s.tscn" % id).instantiate()
	world.add_child(boss)
	boss.take_damage(1_000_000.0)
	check(boss.is_queued_for_deletion(), "derrota de %s na arena" % id)


func _test_picked() -> void:
	var female := SkinLoadout.BASE_F
	var kit := SkinLoadout.get_parts_by_skin_name("Picked", female)
	check(kit.size() == 7 and SkinLoadout.kit_base("Picked") == female, "Picked tem sete peças femininas")
	check(SkinLoadout.get_parts_by_skin_name("Picked", SkinLoadout.BASE_M).is_empty(), "Picked só aparece na base feminina")
	check(not SkinLoadout.is_kit_unlocked("Picked"), "Picked começa bloqueada")
	for part: SkinPart in kit.values():
		check(not SkinLoadout.is_unlocked(part), "peça bloqueada antes da conquista: " + part.slot)
	for layer: Dictionary in [{"slot": &"body", "dir": "head"}, {"slot": &"hair", "dir": "hair"},
			{"slot": &"shirt", "dir": "shirt"}, {"slot": &"cape", "dir": "cape"}]:
		check(ShopPlayerFace.resolve_texture_path(layer.dir, kit.get(layer.slot)).ends_with("/fem/%s/picked.png" % layer.dir),
			"retrato da Picked usa a camada própria " + layer.dir)

	InventoryItems.set_equipped(["midnight_dagger"])
	_new_player()
	InventoryItems.set_equipped([])
	raids.wave_number = 21
	_kill_boss("duskrose")
	_kill_boss("mage_monkey")
	check(not _picked_live(), "retirar do inventário um item aplicado à partida não habilita a conquista")

	_new_player()
	_kill_boss("mage_monkey")
	InventoryItems.set_equipped(["midnight_dagger"])
	_kill_boss("duskrose")
	check(not _picked_live(), "um espaço ocupado na hora de derrotar o segundo chefe impede a conquista")
	InventoryItems.set_equipped([])
	_new_player()
	raids.wave_number = 7
	_kill_boss("mage_monkey")
	raids.wave_number = 14
	_kill_boss("duskrose")
	raids.wave_number = 21
	check(not _picked_live(), "chegar ao round 21 após vencer os chefes nos rounds anteriores não basta")
	_kill_boss("duskrose")
	player.notify_boss_killed("duskrose")
	check(not _picked_live(), "derrotar só Duskrose no round 21 não basta, mesmo com notificação repetida")
	_new_player()
	_kill_boss("mage_monkey")
	check(not _picked_live(), "as duas mortes precisam ocorrer na mesma partida")
	_kill_boss("duskrose")
	check(_picked_live(), "a segunda morte no round 21 sem itens libera o aviso da Picked")
	raids.wave_number = 22
	hud._save_run_progress_like_death()
	check(SkinLoadout.is_kit_unlocked("Picked"), "continuar após a vitória e voltar ao menu salva a Picked")
	for part: SkinPart in kit.values():
		check(SkinLoadout.is_unlocked(part), "peça liberada após a vitória: " + part.slot)
	check(not SkinLoadout.record_run({}).has("Picked"), "o desbloqueio da Picked é concedido uma única vez")
