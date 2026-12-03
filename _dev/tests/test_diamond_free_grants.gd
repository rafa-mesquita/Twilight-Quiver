extends SceneTree

# Diamante de Eulária:
# - nada da CATEGORIA exclusiva do upgrade do diamante vem de graça (boas-vindas,
#   Mestre Elemental, Amuleto, recompensa de boss); o próprio upgrade do diamante
#   pode vir de graça.
# - com o No Limite (dá Chuva de Coins L1 no início) o diamante nunca sorteia a
#   Chuva de Coins.
#
# Equipa itens no settings.cfg real (InventoryItems usa user://settings.cfg fixo),
# então faz backup EM DISCO antes e restaura no fim — inclusive se travar.

const CFG: String = "user://settings.cfg"
const BAK: String = "user://settings.cfg.test-diamond-free.bak"
const ELEMENTALS: Array[String] = ["fire_arrow", "curse_arrow", "chain_lightning", "ice_arrow", "stone_arrow", "tide_arrow"]
const MOBILITY: Array[String] = ["dash", "esquivando", "fenda", "adrenalina"]

var failures: int = 0
var _had_cfg: bool = false


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _backup() -> void:
	_had_cfg = FileAccess.file_exists(CFG)
	if _had_cfg:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(CFG), ProjectSettings.globalize_path(BAK))


func _restore() -> void:
	if _had_cfg:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(BAK), ProjectSettings.globalize_path(CFG))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK))
	elif FileAccess.file_exists(CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))


func _pool_ids(pool: Array) -> Array[String]:
	var out: Array[String] = []
	for e in pool:
		out.append(String(e.get("id", "")))
	return out


func _initialize() -> void:
	_backup()
	create_timer(30.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		_restore()
		quit(1))

	InventoryItems.set_equipped(["no_limite", "diamante_primeira_classe"])
	check(InventoryItems.start_granted_amount("gold_magnet") == 1, "No Limite equipado dá Chuva de Coins L1")

	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var p: Node = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	await process_frame

	# --- No Limite: Chuva de Coins nunca vira o upgrade do diamante ---
	check(p.get_upgrade_count("gold_magnet") == 1, "player começou com Chuva de Coins L1")
	var rolled: Dictionary = {}
	var coins_rolled: bool = false
	for i in 400:
		p._roll_diamond_upgrade()
		var d: String = p.get_diamond_upgrade_id()
		rolled[d] = true
		if d == "gold_magnet":
			coins_rolled = true
	check(not coins_rolled, "com No Limite o diamante nunca sorteia a Chuva de Coins")
	check(rolled.size() >= 15, "sorteio continua variado (%d upgrades diferentes)" % rolled.size())

	# --- Ganhos grátis x categoria do diamante ---
	var wm: Node = load("res://scripts/systems/wave_manager.gd").new()

	# Diamante num elemental: os outros elementais não vêm de graça; ele vem.
	p._diamond_upgrade_id = "fire_arrow"
	var ids: Array[String] = _pool_ids(wm._welcome_upgrade_pool(p))
	check("fire_arrow" in ids, "boas-vindas pode dar o próprio upgrade do diamante (Fogo)")
	var other_elem: bool = false
	for e in ELEMENTALS:
		if e != "fire_arrow" and e in ids:
			other_elem = true
	check(not other_elem, "boas-vindas não dá outro elemental com diamante no Fogo")
	check("dash" in ids and "multi_arrow" in ids, "outras categorias continuam no boas-vindas")
	var only_fire: bool = true
	for i in 30:
		if wm._elemental_choice_options(p) != ["fire_arrow"]:
			only_fire = false
	check(only_fire, "Mestre Elemental só oferece o Fogo (diamante)")
	check(wm._diamond_blocks_free(p, "ice_arrow"), "Gelo bloqueado como grátis (Amuleto/boss usam o mesmo filtro)")
	check(not wm._diamond_blocks_free(p, "fire_arrow"), "Fogo (diamante) liberado como grátis")
	check(not wm._diamond_blocks_free(p, "dash"), "categoria de fora liberada como grátis")

	# Diamante na mobilidade: elementais voltam, só a mobilidade é filtrada.
	p._diamond_upgrade_id = "esquivando"
	ids = _pool_ids(wm._welcome_upgrade_pool(p))
	check("esquivando" in ids, "boas-vindas pode dar o Esquivando (diamante)")
	check(not ("dash" in ids) and not ("fenda" in ids) and not ("adrenalina" in ids), "boas-vindas não dá outra mobilidade")
	check("fire_arrow" in ids and "ice_arrow" in ids, "elementais voltam ao boas-vindas")
	check(wm._elemental_choice_options(p).size() == 3, "Mestre Elemental volta a oferecer 3")

	# Diamante fora de grupo exclusivo: nada é filtrado.
	p._diamond_upgrade_id = "boomerang"
	ids = _pool_ids(wm._welcome_upgrade_pool(p))
	var all_in: bool = "boomerang" in ids
	for e in ELEMENTALS + MOBILITY:
		all_in = all_in and (e in ids)
	check(all_in, "diamante sem categoria não filtra nada")

	# Sem diamante: nada filtrado.
	p._diamond_upgrade_id = ""
	check(not wm._diamond_blocks_free(p, "ice_arrow"), "sem diamante nada é bloqueado")

	wm.free()
	_restore()
	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
