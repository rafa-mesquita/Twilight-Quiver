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
	var female_hair := names(female.get(&"hair", []))
	check(female_hair.has("Forest_Archer") and not female_hair.has("Pirata"), "a base feminina oferece o cabelo da Archer")
	check(not female_hair.has("Long_Hair") and not names(male[&"hair"]).has("Long_Hair"),
		"o cabelo de protótipo não aparece em nenhuma base")
	for kit in ["Gingerale", "Red_Velvet"]:
		var her := SkinLoadout.get_parts_by_skin_name(kit, f)
		var his := SkinLoadout.get_parts_by_skin_name(kit, m)
		for slot in [&"shirt", &"legs", &"cape", &"hair"]:
			check(part_matches(her, slot, kit, f) and her[slot].texture != his[slot].texture,
				"%s tem %s feminino próprio" % [kit, slot])
		for slot in [&"quiver", &"bow"]:
			check(part_matches(her, slot, kit, f) and her[slot].texture == his[slot].texture
				and her[slot].texture_back == his[slot].texture_back, "%s reutiliza %s na base feminina" % [kit, slot])
	set_test_settings({"base": "f", "hair": "Pirata", "cape": "Pirata"})
	var mixed := SkinLoadout.load_loadout()
	check(part_matches(mixed, &"hair", "Forest_Archer", f) and part_matches(mixed, &"cape", "Forest_Archer", f),
		"save feminino antigo substitui acessórios incompatíveis")
	for legacy_hair in ["Long_Hair", "res://assets/player/hair/Long_Hair.png"]:
		set_test_settings({"base": "f", "hair": legacy_hair, "cape": "Maid"})
		SkinLoadout.mark_skin_purchased("Maid")
		var migrated := SkinLoadout.load_loadout()
		check(part_matches(migrated, &"hair", "Forest_Archer", f) and part_matches(migrated, &"cape", "Maid", f),
			"save com %s recebe o cabelo da Archer e mantém a capa da Lacewing" % legacy_hair)

	set_test_settings({"shirt": "Pirata"})
	var old := SkinLoadout.load_loadout()
	check(SkinLoadout.load_base() == m and part_matches(old, &"shirt", "Pirata", m),
		"save antigo continua masculino e mantém a camisa Pirata")
	SkinLoadout.save_loadout(SkinLoadout.default_loadout(f))
	var saved := SkinLoadout.load_loadout()
	var mixed_equipment := saved.duplicate()
	mixed_equipment[&"bow"] = SkinLoadout.find_part(&"bow", "Gingerale")
	var filtered := SkinLoadout.with_base(mixed_equipment, f)
	check(part_matches(filtered, &"bow", "Default", f), "revalidar a mesma base remove arco do sexo oposto")
	SkinLoadout.save_loadout(mixed_equipment)
	check(part_matches(SkinLoadout.load_loadout(), &"bow", "Default", f), "um arco masculino nunca entra no save feminino")
	check(SkinLoadout.load_base() == f and part_matches(saved, &"body", "Default", f)
		and part_matches(saved, &"hair", "Forest_Archer", f), "save feminino recarrega a arqueira")
	set_test_settings({"base": "x"})
	check(SkinLoadout.load_base() == m, "base inválida cai no masculino")

	var male_with_pirate := SkinLoadout.default_loadout(m)
	male_with_pirate[&"hair"] = SkinLoadout.find_part(&"hair", "Pirata")
	male_with_pirate[&"shirt"] = old.get(&"shirt")
	var switched := SkinLoadout.with_base(male_with_pirate, f)
	check(part_matches(switched, &"hair", "Forest_Archer", f) and part_matches(switched, &"shirt", "Forest_Archer", f)
		and part_matches(male_with_pirate, &"shirt", "Pirata", m), "troca equipa a base de destino e preserva o loadout de origem")
	switched = SkinLoadout.with_base(switched, m)
	check(part_matches(switched, &"shirt", "Default", m), "volta à camisa Default masculina")
	check(SkinLoadout.kit_base("Pirata") == m and SkinLoadout.kit_base("Default") == m, "kits legados são masculinos")
	set_test_settings({"base":"f"})
	var starter := SkinLoadout.load_loadout()
	var preview := SkinLoadout.get_parts_by_skin_name("Default", f)
	for slot in [&"shirt", &"legs", &"hair", &"cape"]:
		var part: SkinPart = starter.get(slot)
		check(part != null and part.display_name == "Forest_Archer" and SkinLoadout.is_unlocked(part)
			and preview[slot].texture == part.texture, "a arqueira inicial equipa %s também no kit Default" % slot)
	for slot in [&"body", &"bow", &"quiver"]:
		check(starter[slot].display_name == "Default", "a arqueira reaproveita %s do Default" % slot)
	check(not SkinLoadout.SKIN_QUESTS.has("Forest_Archer") and SkinLoadout._kits_using_shared_part("Forest_Archer").is_empty(),
		"peças iniciais disponíveis sem quest ou compra")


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
