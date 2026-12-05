extends SceneTree

const HUD := "res://assets/Hud/playerHud/"
var failures := 0


func check_path(dir: String, part: SkinPart, relative: String) -> void:
	var actual := ShopPlayerFace.resolve_texture_path(dir, part)
	if actual == HUD + relative:
		print("PASS ", relative)
	else:
		print("FAIL esperado ", relative, ", recebido ", actual)
		failures += 1


func _initialize() -> void:
	var female := SkinLoadout.default_loadout(SkinLoadout.BASE_F)
	var male := SkinLoadout.default_loadout(SkinLoadout.BASE_M)
	check_path("head", female[&"body"], "fem/head/default.png")
	check_path("shirt", female[&"shirt"], "fem/shirt/forest_archer.png")
	check_path("head", male[&"body"], "head/default.png")
	check_path("hair", female[&"hair"], "hair/forest_archer.png")
	check_path("cape", female[&"cape"], "cape/default.png")
	for kit in ["Gingerale", "Red_Velvet"]:
		var parts := SkinLoadout.kit_preview_parts(kit, SkinLoadout.BASE_F)
		for slot in [&"hair", &"cape", &"shirt"]:
			check_path(slot, parts[slot], "fem/%s/%s.png" % [slot, kit.to_lower()])
	check_path("cape", SkinLoadout.find_part(&"cape", "Pirata"), "cape/pirata.png")
	var female_missing := SkinPart.new()
	female_missing.base = SkinLoadout.BASE_F
	female_missing.display_name = "Pirata"
	check_path("shirt", female_missing, "fem/shirt/default.png")
	quit(1 if failures else 0)
