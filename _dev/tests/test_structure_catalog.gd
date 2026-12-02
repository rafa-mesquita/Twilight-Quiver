extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	check(StructureCatalog.ENTRIES.size() == 7, "catalogo tem 7 estruturas")
	check(StructureCatalog.id_for_scene("res://scenes/world/structures/arrow_tower.tscn") == "arrow_tower", "id_for_scene acha a torre")
	check(StructureCatalog.id_for_scene("res://scenes/allies/claudio_druida.tscn") == "", "claudio nao e estrutura do catalogo")
	check(StructureCatalog.price_for_level(1) == 7, "preco nivel 1 = 7")
	var owned: Array = [
		{"scene_path": "res://scenes/world/structures/arrow_tower.tscn"},
		{"scene_path": "res://scenes/world/structures/arrow_tower.tscn"},
		{"scene_path": "res://scenes/allies/claudio_druida.tscn"},
	]
	var ids: Array[String] = StructureCatalog.owned_ids(owned)
	check(ids.size() == 1 and ids[0] == "arrow_tower", "owned_ids sem repeticao e ignora claudio")
	for e in StructureCatalog.ENTRIES:
		check(ResourceLoader.exists(String(e["scene"])), "cena existe: " + String(e["id"]))
	_test_roll_offers()
	_test_free_gift()
	quit(1 if failures > 0 else 0)


func _all_ids() -> Array[String]:
	var out: Array[String] = []
	for e in StructureCatalog.ENTRIES:
		out.append(String(e["id"]))
	return out


func _test_roll_offers() -> void:
	var ids: Array[String] = _all_ids()
	# Nada possuído → 2 novas, distintas, nível 1.
	var ok_empty: bool = true
	for i in 200:
		var offers: Array[Dictionary] = StructureCatalog.roll_offers({})
		if offers.size() != 2 or offers[0]["id"] == offers[1]["id"]:
			ok_empty = false
			continue
		for o in offers:
			if int(o["level"]) != 1 or bool(o["upgrade"]) or not ids.has(String(o["id"])):
				ok_empty = false
	check(ok_empty, "roll_offers({}) = 2 novas distintas no nivel 1")
	# 5 no L1 + 1 faltando → 1 nova (a que falta) + 1 melhoria pro nível 2.
	var five_l1: Dictionary = {}
	for id in ids:
		if id != "healing_fountain":
			five_l1[id] = 1
	var ok_five: bool = true
	for i in 200:
		var offers2: Array[Dictionary] = StructureCatalog.roll_offers(five_l1)
		if offers2.size() != 2 or offers2[0]["id"] == offers2[1]["id"]:
			ok_five = false
			continue
		var news: Array = offers2.filter(func(o): return not bool(o["upgrade"]))
		var ups: Array = offers2.filter(func(o): return bool(o["upgrade"]))
		if news.size() != 1 or ups.size() != 1:
			ok_five = false
			continue
		if String(news[0]["id"]) != "healing_fountain" or int(news[0]["level"]) != 1:
			ok_five = false
		if not five_l1.has(String(ups[0]["id"])) or int(ups[0]["level"]) != 2:
			ok_five = false
	check(ok_five, "roll_offers(5 no L1) = a nova que falta + 1 melhoria pro nivel 2")
	# Tudo no L3 → nada.
	var all_l3: Dictionary = {}
	for id in ids:
		all_l3[id] = 3
	check(StructureCatalog.roll_offers(all_l3).is_empty(), "roll_offers(tudo L3) = []")
	# 5 no L3 + glacial no L2 → só a glacial pro 3.
	var almost: Dictionary = all_l3.duplicate()
	almost["frost_tower"] = 2
	var ok_almost: bool = true
	for i in 200:
		var offers3: Array[Dictionary] = StructureCatalog.roll_offers(almost)
		if offers3.size() != 1 or String(offers3[0]["id"]) != "frost_tower" or int(offers3[0]["level"]) != 3 or not bool(offers3[0]["upgrade"]):
			ok_almost = false
	check(ok_almost, "roll_offers(5 L3 + glacial L2) = [glacial -> 3, upgrade]")
	# Nunca 2 melhorias enquanto falta alguma (2 possuídas, 4 faltando).
	var partial: Dictionary = {"arrow_tower": 1, "war_banner": 2}
	var ok_partial: bool = true
	var saw_upgrade: bool = false
	for i in 200:
		var offers4: Array[Dictionary] = StructureCatalog.roll_offers(partial)
		if offers4.size() != 2 or offers4[0]["id"] == offers4[1]["id"]:
			ok_partial = false
			continue
		var n_up: int = offers4.filter(func(o): return bool(o["upgrade"])).size()
		if n_up > 1:
			ok_partial = false
		if n_up == 1:
			saw_upgrade = true
		for o in offers4:
			if bool(o["upgrade"]) and int(o["level"]) != int(partial[String(o["id"])]) + 1:
				ok_partial = false
	check(ok_partial, "roll_offers nunca da 2 melhorias enquanto falta estrutura")
	check(saw_upgrade, "roll_offers parcial as vezes oferece melhoria")
	# Todas possuídas abaixo do L3 → 2 melhorias distintas.
	var all_l1: Dictionary = {}
	for id in ids:
		all_l1[id] = 1
	var ok_all: bool = true
	for i in 200:
		var offers5: Array[Dictionary] = StructureCatalog.roll_offers(all_l1)
		if offers5.size() != 2 or offers5[0]["id"] == offers5[1]["id"]:
			ok_all = false
			continue
		for o in offers5:
			if not bool(o["upgrade"]) or int(o["level"]) != 2:
				ok_all = false
	check(ok_all, "roll_offers(tudo L1) = 2 melhorias distintas pro nivel 2")


func _test_free_gift() -> void:
	var ids: Array[String] = _all_ids()
	var seen: Dictionary = {}
	var ok_empty: bool = true
	for i in 300:
		var g: Dictionary = StructureCatalog.pick_free_gift({})
		if g.is_empty() or bool(g["upgrade"]) or not ids.has(String(g["id"])):
			ok_empty = false
			continue
		seen[String(g["id"])] = true
	check(ok_empty and seen.size() == 7, "pick_free_gift({}) sorteia os 7 ids, sem upgrade")
	var ok_owned: bool = true
	for i in 300:
		var g2: Dictionary = StructureCatalog.pick_free_gift({"arrow_tower": 1})
		if g2.is_empty() or String(g2["id"]) == "arrow_tower" or bool(g2["upgrade"]):
			ok_owned = false
	check(ok_owned, "pick_free_gift nunca devolve a possuida")
	var all_owned: Dictionary = {}
	for id in ids:
		all_owned[id] = 3
	all_owned["war_banner"] = 2
	var g3: Dictionary = StructureCatalog.pick_free_gift(all_owned)
	check(String(g3.get("id", "")) == "war_banner" and bool(g3.get("upgrade", false)), "tudo possuido -> upgrade da abaixo do L3")
	all_owned["war_banner"] = 3
	check(StructureCatalog.pick_free_gift(all_owned).is_empty(), "tudo no L3 -> {}")
	# roll_offers embaralha: a melhoria nao fica sempre na 2a vaga.
	var five: Dictionary = {}
	for id in ids:
		if id != "healing_fountain":
			five[id] = 1
	var upgrade_first: bool = false
	for i in 200:
		if bool(StructureCatalog.roll_offers(five)[0]["upgrade"]):
			upgrade_first = true
			break
	check(upgrade_first, "roll_offers embaralha a ordem das vagas")
