extends SceneTree

# Corpo partilhado "Urban_Noturno" (kits Urban e Noturno). O teste mexe no
# user://settings.cfg real → backup dos bytes antes, restaura no fim.

const SETTINGS := "user://settings.cfg"
const BACKUP := "user://settings.cfg.urban_noturno_bak"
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
	var kits: Array = SkinLoadout._kits_using_shared_part("Urban_Noturno")
	check(kits.has("Urban"), "kits partilhando Urban_Noturno contém Urban")
	check(kits.has("Noturno"), "kits partilhando Urban_Noturno contém Noturno")
	check(SkinLoadout.KIT_PART_OVERRIDE.get("Urban", {}).get(&"body", "") == "Urban_Noturno", "override Urban body")
	check(SkinLoadout.KIT_PART_OVERRIDE.get("Noturno", {}).get(&"body", "") == "Urban_Noturno", "override Noturno body")
	check(SkinLoadout.PART_NAME_MIGRATIONS[&"body"].get("Urban", "") == "Urban_Noturno", "migração body Urban")
	check(SkinLoadout.find_part(&"body", "Urban_Noturno") != null, "find_part body Urban_Noturno existe")
	check(SkinLoadout.find_part(&"body", "Urban") == null, "find_part body Urban não existe mais")
	# Save antigo com body="Urban" migra pra Urban_Noturno.
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("skin", "body", "Urban")
	cfg.save(SETTINGS)
	var lo: Dictionary = SkinLoadout.load_loadout()
	var body: SkinPart = lo.get(&"body")
	check(body != null and body.display_name == "Urban_Noturno", "save antigo body=Urban carrega Urban_Noturno")
