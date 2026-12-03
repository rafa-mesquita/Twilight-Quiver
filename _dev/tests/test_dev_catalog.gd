extends SceneTree

# DevCatalog: dados e logica pura do novo painel de dev.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	var C = load("res://scripts/ui/dev/dev_catalog.gd")
	var dev = load("res://scripts/ui/dev_panel.gd")

	var legacy: Array = dev._ALL_UPGRADE_IDS
	var ids: Array = C.upgrade_ids()
	var sub := true
	for i in legacy:
		if not (i in ids):
			sub = false
			print("faltando no catalogo: ", i)
	var sup := true
	for i in ids:
		if not (i in legacy):
			sup = false
			print("a mais no catalogo: ", i)
	check(sub, "_ALL_UPGRADE_IDS contido em upgrade_ids()")
	check(sup, "upgrade_ids() contido em _ALL_UPGRADE_IDS")
	check(ids.size() == legacy.size(), "sem duplicatas em upgrade_ids()")

	check(C.kind("hp") == "status", "kind hp")
	check(C.kind("leno") == "ally", "kind leno")
	check(C.kind("arrow_tower") == "structure", "kind arrow_tower")
	check(C.kind("fire_arrow") == "upgrade", "kind fire_arrow")
	check(C.max_level("damage") == 0, "max_level damage")
	check(C.max_level("arrow_tower") == 3, "max_level arrow_tower")
	check(C.max_level("fenda") == 4, "max_level fenda")

	check(C.lock_reason("curse_arrow", {"fire_arrow": 2}, 2) == {"type": "exclusive", "owner": "fire_arrow"}, "lock exclusive")
	check(C.lock_reason("fire_arrow", {"fire_arrow": 2}, 2) == {}, "dono nao trava")
	check(C.lock_reason("repulsor", {"graviton": 1}, 2).get("type") == "exclusive", "repulsor x graviton")
	check(C.lock_reason("ting", {"leno": 1, "tilisko": 2}, 2) == {"type": "pet_cap", "cap": 2}, "pet_cap")
	check(C.lock_reason("ting", {"leno": 1, "tilisko": 2}, 3) == {}, "pet_cap 3 livre")
	check(C.lock_reason("leno", {"leno": 1, "tilisko": 2}, 2) == {}, "aliado ja possuido nao trava")

	check(C.swap_snapshot({"fire_arrow": 2, "multi_arrow": 3}, "curse_arrow", 3, true, 2, []) == {"multi_arrow": 3, "curse_arrow": 3}, "swap exclusivo")
	check(C.swap_snapshot({"fire_arrow": 2, "multi_arrow": 3}, "curse_arrow", 3, false, 2, []) == {"fire_arrow": 2, "multi_arrow": 3, "curse_arrow": 3}, "swap sem regras")
	check(C.swap_snapshot({"leno": 1, "tilisko": 2}, "ting", 1, true, 2, ["tilisko", "leno"]) == {"tilisko": 2, "ting": 1}, "swap pet_order")
	check(C.swap_snapshot({"leno": 1, "tilisko": 2}, "ting", 1, true, 2, []) == {"leno": 1, "ting": 1}, "swap pet sem order")
	check(C.swap_snapshot({"damage": 3}, "damage", 2, true, 2, []) == {"damage": 2}, "swap status")
	check(C.swap_snapshot({"damage": 3}, "damage", 0, true, 2, []) == {}, "swap nivel 0")
	check(C.swap_snapshot({"arrow_tower": 2, "hp": 0, "hp2": -1}, "damage", 1, true, 2, []) == {"damage": 1}, "swap tira estrutura e <=0")

	check(C.click_target(2, 2) == 1, "click 2,2")
	check(C.click_target(1, 1) == 0, "click 1,1")
	check(C.click_target(0, 3) == 3, "click 0,3")
	check(C.click_target(3, 1) == 1, "click 3,1")

	check(C.matches("Fúria da Maré", "furia"), "matches acento")
	check(C.matches("Flecha de Fogo", "FOGO"), "matches caixa")
	check(not C.matches("Dano", "fogo"), "matches negativo")
	check(C.matches("x", "  "), "matches vazio")

	check(C.title_key("hp") == "SHOP_HP_TITLE", "title hp")
	check(C.title_key("arrow_tower") == "SHOP_TOWER_NAME", "title torre")
	check(C.desc_key("claudio_druida", 2) == "SHOP_CD_DESC_2", "desc claudio")
	check(C.desc_key("fire_arrow", 1) != "", "desc fire")
	check(C.desc_key("arrow_tower", 1) == "SHOP_TOWER_DESC", "desc torre")
	check(C.groups().size() == 8, "8 grupos")
	check(C.ENEMIES.size() == 9, "9 inimigos")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
