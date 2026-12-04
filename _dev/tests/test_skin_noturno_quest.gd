extends SceneTree

# Quest da skin Noturno: eliminar 50 morcegos (acumulado entre runs, qualquer fonte).
# O teste mexe no user://settings.cfg real → backup dos bytes antes, restaura no fim.

const SETTINGS := "user://settings.cfg"
const BACKUP := "user://settings.cfg.noturno_bak"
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
	# --- Player: contagem de morcegos ---
	var p: Node = load("res://scripts/player/player.gd").new()
	check("stats_bat_kills" in p, "player tem stats_bat_kills")
	if "stats_bat_kills" in p:
		var bat := Node.new()
		bat.add_to_group("bat")
		p.notify_enemy_killed(bat)
		check(int(p.stats_bat_kills) == 1, "morcego conta (1)")
		var monkey := Node.new()
		monkey.add_to_group("monkey")
		p.notify_enemy_killed(monkey)
		check(int(p.stats_bat_kills) == 1, "macaco não conta")
		p.notify_enemy_killed(null)
		check(int(p.stats_bat_kills) == 1, "null não conta")
		bat.free()
		monkey.free()
	p.free()

	# --- Quest ---
	check(SkinLoadout.SKIN_QUESTS.has("Noturno"), "SKIN_QUESTS tem Noturno")
	var q: Dictionary = SkinLoadout.SKIN_QUESTS.get("Noturno", {})
	check(String(q.get("type", "")) == "bat_kills" and int(q.get("value", 0)) == 50, "quest bat_kills 50")
	check(String(q.get("label", "")) == "PLAYER_QUEST_NOTURNO", "label é a key i18n")
	check(not bool(q.get("hidden", true)), "não é hidden")
	var consts: Dictionary = (SkinLoadout as Script).get_script_constant_map()
	check(String(consts.get("STAT_BAT_KILLS", "")) == "bat_kills_total", "STAT_BAT_KILLS = bat_kills_total")
	var stat := StringName("bat_kills_total")
	SkinLoadout.set_stat(stat, 0)

	check(not SkinLoadout._is_quest_satisfied_live(q, {"bat_kills": 49}), "live 49 não libera")
	check(SkinLoadout._is_quest_satisfied_live(q, {"bat_kills": 50}), "live 50 libera (toast)")

	var r1: Array = SkinLoadout.record_run({"bat_kills": 30})
	check(SkinLoadout.get_stat(stat) == 30, "stat soma 30")
	check(not r1.has("Noturno"), "primeira run (30) não libera")
	check(SkinLoadout.quest_progress_suffix(q).ends_with("30 / 50"), "progresso 30 / 50")
	var r2: Array = SkinLoadout.record_run({"bat_kills": 30})
	check(SkinLoadout.get_stat(stat) == 60, "duas runs somam 60")
	check(r2.has("Noturno"), "segunda run libera Noturno")
	check(SkinLoadout.quest_progress_suffix(q).ends_with("50 / 50"), "progresso capado em 50 / 50")

	# --- Kit ---
	var kit: Dictionary = SkinLoadout.get_parts_by_skin_name("Noturno")
	var names := {}
	for slot in kit:
		names[String(slot)] = (kit[slot] as SkinPart).display_name
	print("  kit Noturno: ", names)
	check(names.get("body", "") == "Urban_Noturno", "kit Noturno: corpo = Urban_Noturno")
	var all_n := true
	for s in ["legs", "shirt", "cape", "hair", "quiver", "bow"]:
		if names.get(s, "") != "Noturno":
			all_n = false
	check(all_n, "kit Noturno: legs/shirt/cape/hair/quiver/bow = Noturno")
