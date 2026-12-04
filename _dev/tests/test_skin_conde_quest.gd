extends SceneTree

# Quest da skin Conde: transformar 5 morcegos em aliados numa ÚNICA run (recorde, não soma).
# O teste mexe no user://settings.cfg real → backup dos bytes antes, restaura no fim.

const SETTINGS := "user://settings.cfg"
const BACKUP := "user://settings.cfg.conde_bak"
var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _backup() -> void:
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
	# --- Player ---
	var p: Node = load("res://scripts/player/player.gd").new()
	check("stats_bats_cursed" in p, "player tem stats_bats_cursed")
	check(p.has_method("notify_bat_cursed"), "player tem notify_bat_cursed")
	if "stats_bats_cursed" in p and p.has_method("notify_bat_cursed"):
		p.notify_bat_cursed()
		p.notify_bat_cursed()
		check(int(p.stats_bats_cursed) == 2, "notify_bat_cursed soma (2)")
	p.free()

	# --- Quest ---
	check(SkinLoadout.SKIN_QUESTS.has("Conde"), "SKIN_QUESTS tem Conde")
	var q: Dictionary = SkinLoadout.SKIN_QUESTS.get("Conde", {})
	check(q == {"type": "bats_cursed", "value": 5, "label": "PLAYER_QUEST_CONDE", "hidden": false}, "quest bats_cursed 5 completa")
	var consts: Dictionary = (SkinLoadout as Script).get_script_constant_map()
	check(String(consts.get("STAT_BATS_CURSED", "")) == "max_bats_cursed_run", "STAT_BATS_CURSED = max_bats_cursed_run")
	var stat := StringName("max_bats_cursed_run")
	SkinLoadout.set_stat(stat, 0)

	check(not SkinLoadout._is_quest_satisfied_live(q, {"bats_cursed": 4}), "live 4 não libera")
	check(SkinLoadout._is_quest_satisfied_live(q, {"bats_cursed": 5}), "live 5 libera (toast)")

	var r1: Array = SkinLoadout.record_run({"bats_cursed": 3})
	check(SkinLoadout.get_stat(stat) == 3, "recorde 3")
	check(not r1.has("Conde"), "primeira run (3) não libera")
	check(SkinLoadout.quest_progress_suffix(q).ends_with("3 / 5"), "progresso 3 / 5")
	# Não acumula: outra run de 3 não soma (decisão do Rafa) e o toast também não.
	check(not SkinLoadout._is_quest_satisfied_live(q, {"bats_cursed": 4}), "live 4 com recorde 3 não libera (não soma)")
	var r2: Array = SkinLoadout.record_run({"bats_cursed": 3})
	check(SkinLoadout.get_stat(stat) == 3, "duas runs de 3 não somam (recorde segue 3)")
	check(not r2.has("Conde"), "segunda run de 3 não libera")
	var r3: Array = SkinLoadout.record_run({"bats_cursed": 1})
	check(SkinLoadout.get_stat(stat) == 3, "run menor não baixa o recorde")
	check(not r3.has("Conde"), "run de 1 não libera")
	var r4: Array = SkinLoadout.record_run({"bats_cursed": 5})
	check(SkinLoadout.get_stat(stat) == 5, "run de 5 vira recorde")
	check(r4.has("Conde"), "5 numa única run libera Conde")

	# --- Kit ---
	var kit: Dictionary = SkinLoadout.get_parts_by_skin_name("Conde")
	var names := {}
	for slot in kit:
		names[String(slot)] = (kit[slot] as SkinPart).display_name
	print("  kit Conde: ", names)
	check(names.get("body", "") == "Conde", "kit Conde: corpo = Conde")
	var all_c := true
	for s in ["legs", "shirt", "cape", "hair", "quiver", "bow"]:
		if names.get(s, "") != "Conde":
			all_c = false
	check(all_c, "kit Conde: legs/shirt/cape/hair/quiver/bow = Conde")
