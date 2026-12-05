extends SceneTree

const SETTINGS := "user://settings.cfg"
var failures := 0


func check(condition: bool, message: String) -> void:
	print("PASS " if condition else "FAIL ", message)
	failures += int(not condition)


func set_test_settings(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in values:
		cfg.set_value("skin", key, values[key])
	check(cfg.save(SETTINGS) == OK, "settings de teste gravado")


func part_matches(loadout: Dictionary, slot: StringName, label: String, base: StringName) -> bool:
	var part: SkinPart = loadout.get(slot)
	return part != null and part.display_name == label and part.base == base


func names(parts: Array) -> Array:
	return parts.map(func(part: SkinPart) -> String: return part.display_name)


func run_checks() -> void:
	var m := SkinLoadout.BASE_M
	var f := SkinLoadout.BASE_F
	var male := SkinLoadout.scan_available_parts(m)
	var female := SkinLoadout.scan_available_parts(f)
	var bodies: Array = female.get(&"body", [])
	check(bodies.any(func(part: SkinPart) -> bool: return part.display_name == "Default" and part.base == f),
		"varredura encontra o corpo feminino Default")
	var shared_hair := names(female.get(&"hair", []))
	check(shared_hair == names(male.get(&"hair", [])) and shared_hair.has("Long_Hair"),
		"cabelos compartilhados incluem Long_Hair")

	set_test_settings({"shirt": "Pirata"})
	var old := SkinLoadout.load_loadout()
	check(SkinLoadout.load_base() == m and part_matches(old, &"shirt", "Pirata", m),
		"save antigo continua masculino e mantém a camisa Pirata")
	SkinLoadout.save_loadout(SkinLoadout.default_loadout(f))
	var saved := SkinLoadout.load_loadout()
	check(SkinLoadout.load_base() == f and part_matches(saved, &"body", "Default", f)
		and part_matches(saved, &"hair", "Long_Hair", &""), "save feminino recarrega corpo e cabelo")
	set_test_settings({"base": "x"})
	check(SkinLoadout.load_base() == m, "base inválida cai no masculino")

	var male_with_pirate := SkinLoadout.default_loadout(m)
	male_with_pirate[&"hair"] = SkinLoadout.find_part(&"hair", "Pirata")
	male_with_pirate[&"shirt"] = old.get(&"shirt")
	var switched := SkinLoadout.with_base(male_with_pirate, f)
	check(part_matches(switched, &"hair", "Pirata", &"") and part_matches(switched, &"shirt", "Default", f)
		and part_matches(male_with_pirate, &"shirt", "Pirata", m), "troca mantém cabelo e copia o loadout")
	switched = SkinLoadout.with_base(switched, m)
	check(part_matches(switched, &"shirt", "Default", m), "volta à camisa Default masculina")
	check(not SkinLoadout.SKIN_QUESTS.has("Default") and not SkinLoadout.SKIN_QUESTS.has("Long_Hair")
		and SkinLoadout._kits_using_shared_part("Long_Hair").is_empty(), "base e cabelo femininos já estão liberados")
	check(SkinLoadout.kit_base("Pirata") == m and SkinLoadout.kit_base("Default") == m, "kits legados são masculinos")
	check(part_matches(SkinLoadout.kit_preview_parts("Default", f), &"hair", "Long_Hair", &""),
		"prévia do kit Default feminino usa Long_Hair")


func _initialize() -> void:
	var had_settings := FileAccess.file_exists(SETTINGS)
	var original := FileAccess.get_file_as_bytes(SETTINGS) if had_settings else PackedByteArray()
	run_checks()
	if had_settings:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(original)
		file.close()
	elif FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	quit(1 if failures else 0)
