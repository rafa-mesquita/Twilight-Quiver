extends SceneTree

# Quest da skin Pirata ("Baú cheio"): ter 150 de ouro em mãos ao mesmo tempo numa
# run. Stat persistente = MAIOR ouro em mãos já visto (máximo, não soma).
# O teste mexe no user://settings.cfg real → backup dos bytes antes, restaura no fim.

const SETTINGS := "user://settings.cfg"
const BACKUP := "user://settings.cfg.pirata_bak"
var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _backup() -> void:
	# Backup órfão de uma execução que caiu no meio: restaura antes de tudo.
	if FileAccess.file_exists(BACKUP):
		_restore()
	if FileAccess.file_exists(SETTINGS):
		var f := FileAccess.open(BACKUP, FileAccess.WRITE)
		f.store_buffer(FileAccess.get_file_as_bytes(SETTINGS))
		f.close()


func _restore() -> void:
	if FileAccess.file_exists(BACKUP):
		var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
		f.store_buffer(FileAccess.get_file_as_bytes(BACKUP))
		f.close()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP))
	elif FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _initialize() -> void:
	var had_settings := FileAccess.file_exists(SETTINGS)
	_backup()
	_run()
	if had_settings:
		_restore()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	quit(1 if failures > 0 else 0)


func _run() -> void:
	# --- Player: pico de ouro em mãos ---
	var p: Node = load("res://scripts/player/player.gd").new()
	check("stats_max_gold_held" in p, "player tem stats_max_gold_held")
	if "stats_max_gold_held" in p:
		p.add_gold(100)
		p.spend_gold(80)
		p.add_gold(60)
		check(int(p.stats_max_gold_held) == 100, "gastar não reduz o pico (100)")
		p.add_gold(70)
		check(int(p.stats_max_gold_held) == 150, "pico sobe pra 150 com gold=150")
	p.free()

	# --- Quest ---
	check(SkinLoadout.SKIN_QUESTS.has("Pirata"), "SKIN_QUESTS tem Pirata")
	var q: Dictionary = SkinLoadout.SKIN_QUESTS.get("Pirata", {})
	check(String(q.get("type", "")) == "gold_hoard" and int(q.get("value", 0)) == 150, "quest gold_hoard 150")
	check(String(q.get("label", "")) == "PLAYER_QUEST_PIRATA", "label é a key i18n")
	var consts: Dictionary = (SkinLoadout as Script).get_script_constant_map()
	check(String(consts.get("STAT_GOLD_HOARD", "")) == "max_gold_held", "STAT_GOLD_HOARD = max_gold_held")
	var stat := StringName("max_gold_held")
	SkinLoadout.set_stat(stat, 0)

	check(not SkinLoadout._is_quest_satisfied_live(q, {"max_gold_held": 149}), "live 149 não libera")
	check(SkinLoadout._is_quest_satisfied_live(q, {"max_gold_held": 150}), "live 150 libera (toast)")

	var r1: Array = SkinLoadout.record_run({"max_gold_held": 100})
	var r2: Array = SkinLoadout.record_run({"max_gold_held": 100})
	check(SkinLoadout.get_stat(stat) == 100, "duas runs de 100 = recorde 100 (máximo, não soma)")
	check(not SkinLoadout._is_quest_satisfied(q) and not r1.has("Pirata") and not r2.has("Pirata"), "100 não libera")
	check(SkinLoadout.quest_progress_suffix(q).ends_with("100 / 150"), "progresso 100 / 150")

	var r3: Array = SkinLoadout.record_run({"max_gold_held": 180})
	check(r3.has("Pirata"), "run com 180 libera Pirata")
	check(SkinLoadout.get_stat(stat) == 180, "recorde vira 180")
	check(SkinLoadout.quest_progress_suffix(q).ends_with("150 / 150"), "progresso capado em 150 / 150")
	SkinLoadout.record_run({"max_gold_held": 50})
	check(SkinLoadout.get_stat(stat) == 180, "run pior não baixa o recorde")

	# --- Kit: corpo = Default (pele padrão), resto = peças Pirata ---
	var kit: Dictionary = SkinLoadout.get_parts_by_skin_name("Pirata")
	var names := {}
	for slot in kit:
		names[String(slot)] = (kit[slot] as SkinPart).display_name
	print("  kit Pirata: ", names)
	check(names.get("body", "") == "Default", "kit Pirata: corpo = Default")
	var all_pirata := true
	for s in ["legs", "shirt", "cape", "hair", "quiver", "bow"]:
		if names.get(s, "") != "Pirata":
			all_pirata = false
	check(all_pirata, "kit Pirata: legs/shirt/cape/hair/quiver/bow = Pirata")
