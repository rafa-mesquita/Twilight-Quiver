extends SceneTree

# Repulsor: ligado em loja, boas-vindas, exclusao com Graviton, telas e textos.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _has_group(groups: Array) -> bool:
	for g in groups:
		if "graviton" in g and "repulsor" in g:
			return true
	return false


func _ids_have(arr: Array, label: String) -> void:
	check("repulsor" in arr, "%s contem repulsor" % label)


func _initialize() -> void:
	var shop = load("res://scripts/ui/wave_shop.gd")
	var wm = load("res://scripts/systems/wave_manager.gd")
	var hud = load("res://scripts/ui/hud.gd")
	var dev = load("res://scripts/ui/dev_panel.gd")
	var dmg = load("res://scripts/ui/damage_panel.gd")
	var sk = load("res://scripts/systems/skin_loadout.gd")
	var pl = load("res://scripts/player/player.gd")

	var pool_ids: Array = []
	for u in shop.UPGRADE_POOL:
		pool_ids.append(u["id"])
	_ids_have(pool_ids, "wave_shop.UPGRADE_POOL")
	var free_ids: Array = []
	for u in wm.FREE_UPGRADE_POOL:
		free_ids.append(u["id"])
	_ids_have(free_ids, "wave_manager.FREE_UPGRADE_POOL")
	_ids_have(hud.UPGRADE_DISPLAY_ORDER, "hud.UPGRADE_DISPLAY_ORDER")
	_ids_have(hud._BUILD_UPGRADE_IDS, "hud._BUILD_UPGRADE_IDS")
	_ids_have(hud._DEV_RESPAWN_UPGRADE_IDS, "hud._DEV_RESPAWN_UPGRADE_IDS")
	_ids_have(dev._ALL_UPGRADE_IDS, "dev_panel._ALL_UPGRADE_IDS")
	var btn_ids: Array = load("res://scripts/ui/dev/dev_catalog.gd").upgrade_ids()
	_ids_have(btn_ids, "DevCatalog.upgrade_ids()")
	check(dmg.SOURCE_LABELS.has("repulsor"), "damage_panel.SOURCE_LABELS tem repulsor")
	_ids_have(sk._UPGRADE_IDS, "skin_loadout._UPGRADE_IDS")
	_ids_have(pl.DIAMOND_ELIGIBLE, "player.DIAMOND_ELIGIBLE")

	var p1: String = shop.CARD_PATH_OVERRIDES.get("repulsor", "")
	var p2: String = wm.FREE_REWARD_CARD_PATHS.get("repulsor", "")
	check(p1 != "" and p1 == p2, "card path igual em shop e wave_manager")
	check(p1 != "" and ResourceLoader.exists(p1), "arquivo da carta existe")

	check(_has_group(shop.EXCLUSIVE_PAIRS), "EXCLUSIVE_PAIRS tem grupo graviton+repulsor")
	check(_has_group(wm._UPGRADE_MUTEX_GROUPS), "_UPGRADE_MUTEX_GROUPS tem grupo graviton+repulsor")
	check(_has_group(pl._DIAMOND_EXCLUSIVE_GROUPS), "_DIAMOND_EXCLUSIVE_GROUPS tem grupo graviton+repulsor")

	# CSV: 5 colunas (keys + 4 idiomas) nao vazias.
	var keys := ["SHOP_UPG_REPULSOR", "SHOP_REPULSOR_DESC_1", "SHOP_REPULSOR_DESC_2",
		"SHOP_REPULSOR_DESC_3", "SHOP_REPULSOR_DESC_4", "SHOP_DIAMANTE_DESC_REPULSOR",
		"DMG_PANEL_REPULSOR"]
	var f := FileAccess.open("res://assets/i18n/translations.csv", FileAccess.READ)
	var rows := {}
	while not f.eof_reached():
		var r := f.get_csv_line()
		if r.size() > 0:
			rows[r[0]] = r
	for k in keys:
		var ok: bool = rows.has(k) and rows[k].size() >= 5
		if ok:
			for i in range(1, 5):
				if String(rows[k][i]).strip_edges() == "":
					ok = false
		check(ok, "CSV key %s com 4 colunas" % k)

	var tab = load("res://scripts/ui/dev/dev_build_tab.gd").new()
	root.add_child(tab)
	tab.refresh({}, {}, "", func(_i, _l): return null)
	check(tab.row("repulsor") != null, "DevBuildTab tem linha repulsor")
	tab.free()

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
