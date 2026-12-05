extends SceneTree

const SETTINGS := "user://settings.cfg"
var failures := 0


func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	failures += int(not ok)


func _initialize() -> void:
	var existing := FileAccess.file_exists(SETTINGS)
	var saved := FileAccess.get_file_as_bytes(SETTINGS) if existing else PackedByteArray()
	ConfigFile.new().save(SETTINGS)
	check_quests()
	if existing:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(saved)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	quit(int(failures > 0))


func check_quests() -> void:
	var female := SkinLoadout.BASE_F
	var variants := {"Honey": "Gingerale", "Cheesecake": "Red_Velvet", "Ashen": "Ashen"}
	for id: String in variants:
		check(SkinLoadout.SKIN_QUESTS.has(id) and not SkinLoadout.is_kit_unlocked(id), id + " começa bloqueada")
		var canonical := SkinLoadout.kit_preview_parts(id)
		check(SkinLoadout.loadout_base(canonical) == female and canonical[&"hair"].display_name == variants[id],
			id + " usa a prévia feminina correspondente à conquista")
		check(SkinLoadout.get_parts_by_skin_name(id, SkinLoadout.BASE_M).is_empty(), id + " não equipa peças masculinas")
	SkinLoadout.record_run({"wave": 10, "kills": 3000, "enemy_hearts_collected": 49})
	for id: String in variants:
		check(not SkinLoadout.is_kit_unlocked(id), "requisitos masculinos e 49 corações não liberam " + id)
	for key in ["Gingerale", "Red_Velvet"]:
		for part: SkinPart in SkinLoadout.get_parts_by_skin_name(key, female).values():
			if part.display_name == key:
				check(not SkinLoadout.is_unlocked(part), "peça feminina ainda bloqueada: %s/%s" % [key, part.slot])
	var live := SkinLoadout.evaluate_live_unlocks({"enemy_hearts_collected": 1, "started_with_three_items": true})
	check(live.has("Cheesecake") and live.has("Honey") and not live.has("Ashen"), "toast usa as condições da partida em curso")
	var gained := SkinLoadout.record_run({"enemy_hearts_collected": 1, "started_with_three_items": true})
	check(gained.has("Cheesecake") and gained.has("Honey") and not gained.has("Ashen"), "50º coração acumulado e três itens")
	check(SkinLoadout.record_run({"wave": 4}).has("Ashen") == false, "alcançar a quarta rodada ainda não basta")
	check(SkinLoadout.record_run({"cleared_w4_without_upgrades": true}).has("Ashen"), "a quarta rodada concluída libera Ashen")
	check(SkinLoadout.record_run({}).is_empty(), "desbloqueios persistentes são anunciados uma vez")
	for id: String in variants:
		check(SkinLoadout.is_kit_unlocked(id), "progresso persistido para " + id)
		for part: SkinPart in SkinLoadout.get_parts_by_skin_name(variants[id], female).values():
			check(SkinLoadout.is_unlocked(part), "%s libera %s" % [id, part.slot])
