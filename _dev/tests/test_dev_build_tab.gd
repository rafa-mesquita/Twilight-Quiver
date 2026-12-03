extends SceneTree

# DevBuildTab: aba Build do novo painel de dev.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	await process_frame
	await process_frame
	# load() so scripts compile after the autoloads (wave_shop references GameState).
	var DevCatalog = load("res://scripts/ui/dev/dev_catalog.gd")
	var StructureCatalog = load("res://scripts/world/structure_catalog.gd")
	var tab = load("res://scripts/ui/dev/dev_build_tab.gd").new()
	root.add_child(tab)
	var levels := {"fire_arrow": 2, "damage": 3, "arrow_tower": 2}
	var locks := {"curse_arrow": {"type": "exclusive", "owner": "fire_arrow"}}
	var icon_fn := func(_i, _l): return null
	tab.refresh(levels, locks, "player_first", icon_fn)

	var total: int = DevCatalog.upgrade_ids().size() + StructureCatalog.ENTRIES.size()
	check(tab.visible_ids().size() == total, "todos os ids visiveis (%d)" % total)

	tab.set_query("fogo")
	var v: Array = tab.visible_ids()
	check("fire_arrow" in v and not ("damage" in v), "busca 'fogo' filtra")
	tab.set_query("")
	tab.set_filter("elemental")
	var elem: Array = []
	for g in DevCatalog.groups():
		if g["id"] == "elemental":
			elem = g["ids"]
	check(tab.visible_ids() == elem, "filtro elemental")
	tab.set_filter("")

	var cur: Control = tab.row("curse_arrow")
	check(cur.modulate.a < 0.5, "travado fica apagado")
	var name_lbl: Label = cur.find_child("Name", true, false)
	var fire_name: String = tr(DevCatalog.title_key("fire_arrow"))
	check(name_lbl != null and name_lbl.tooltip_text.contains(fire_name), "tooltip da trava cita o dono")

	var got: Array = []
	tab.level_requested.connect(func(id, lvl): got.append([id, lvl]))
	tab.row("fire_arrow").get_node("Pip2").pressed.emit()
	check(got.size() == 1 and got[0] == ["fire_arrow", 1], "pip 2 no nivel 2 rebaixa pra 1")
	tab.row("fire_arrow").get_node("Pip4").pressed.emit()
	check(got.size() == 2 and got[1] == ["fire_arrow", 4], "pip 4 vai pra 4")
	tab.row("damage").get_node("Minus").pressed.emit()
	check(got.size() == 3 and got[2] == ["damage", 2], "minus do status")
	tab.row("damage").get_node("Plus").pressed.emit()
	check(got.size() == 4 and got[3] == ["damage", 4], "plus do status")

	check(tab.row("fire_arrow").get_node_or_null("TrailToggle") != null, "TrailToggle no fogo 2")
	var trails: Array = []
	tab.fire_trail_requested.connect(func(vv): trails.append(vv))
	tab.row("fire_arrow").get_node("TrailToggle").pressed.emit()
	check(trails == ["arrow_first"], "TrailToggle emite a outra variante")

	var before: int = got.size()
	tab.row("arrow_tower").get_node("Pip1").pressed.emit()
	check(got.size() == before, "estrutura nao baixa de nivel")
	tab.row("arrow_tower").get_node("Pip2").pressed.emit()
	check(got.size() == before, "estrutura: pip do nivel atual nao emite")
	tab.row("arrow_tower").get_node("Pip3").pressed.emit()
	check(got.size() == before + 1 and got[before] == ["arrow_tower", 3], "estrutura sobe")

	tab.row("curse_arrow").get_node("Pip3").pressed.emit()
	check(got.back() == ["curse_arrow", 3], "linha travada ainda emite")
	check(tab.row("fire_arrow").get_node("TrailToggle").text.begins_with(tr("DEV_FIRE_TRAIL")), "toggle com prefixo Rastro")
	check(tab.row("hp").get_node("Minus").disabled, "minus desabilitado em 0")

	# refresh repetido: sem duplicar linhas, preserva filtro/busca
	tab.set_query("fogo")
	tab.refresh({"fire_arrow": 4}, {}, "player_first", icon_fn)
	tab.refresh({"fire_arrow": 4}, {}, "player_first", icon_fn)
	check(tab.visible_ids() == ["fire_arrow"], "refresh preserva busca")
	check(tab.row("fire_arrow").get_node_or_null("TrailToggle") == null, "sem TrailToggle no fogo 4")
	tab.set_query("")
	check(tab.visible_ids().size() == total, "sem duplicar apos refresh")

	var resets: Array = []
	tab.reset_requested.connect(func(): resets.append(1))
	var rb: Button = tab.find_child("ResetButton", true, false)
	check(rb != null and rb.focus_mode == Control.FOCUS_NONE, "botao reset sem foco")
	if rb:
		rb.pressed.emit()
	check(resets.size() == 1, "reset emite")

	var foc: Array = []
	tab.search_focus_changed.connect(func(f): foc.append(f))
	tab.search.focus_entered.emit()
	tab.search.focus_exited.emit()
	check(foc == [true, false], "sinal de foco da busca")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
