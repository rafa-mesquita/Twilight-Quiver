extends SceneTree

const PLAYER := "res://assets/player/"
const HUD := "res://assets/Hud/playerHud/"
const CELL := 32
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]
var failures := 0


func check(condition: bool, message: String) -> void:
	print("PASS " if condition else "FAIL ", message)
	failures += int(not condition)


func png(path: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null


func check_files() -> bool:
	var pieces := {
		PLAYER + "fem/shirt/Maid.png": Vector2i(192, 256), PLAYER + "fem/legs/Maid.png": Vector2i(192, 256),
		PLAYER + "hair/Maid.png": Vector2i(192, 256), PLAYER + "cape/Maid.png": Vector2i(192, 256),
		PLAYER + "quiver/Maid.png": Vector2i(192, 224), PLAYER + "bow/Maid_back.png": Vector2i(192, 224),
		PLAYER + "bow/Maid_front.png": Vector2i(160, 64), HUD + "fem/shirt/maid.png": Vector2i(858, 66),
		HUD + "hair/maid.png": Vector2i(858, 66), HUD + "cape/maid.png": Vector2i(858, 66),
	}
	var all_present := true
	for path in pieces:
		var img := png(path)
		var valid: bool = img != null and img.get_size() == pieces[path]
		check(valid, "%s mede %s" % [path, pieces[path]])
		all_present = all_present and valid
	return all_present


func near_body(body: Image, point: Vector2i, radius: int) -> bool:
	var cell := Rect2i(point.x / CELL * CELL, point.y / CELL * CELL, CELL, CELL)
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var q := point + Vector2i(dx, dy)
			if cell.has_point(q) and body.get_pixelv(q).a > 0:
				return true
	return false


func check_clothes() -> void:
	var body := png(PLAYER + "fem/skin/Default.png")
	var male := png(PLAYER + "skin/Default.png")
	var shirt := png(PLAYER + "fem/shirt/Maid.png")
	var legs := png(PLAYER + "fem/legs/Maid.png")
	var uncovered := 0
	var shirt_outside := 0
	var legs_outside := 0
	for y in body.get_height():
		for x in body.get_width():
			var point := Vector2i(x, y)
			var skin := body.get_pixelv(point)
			var original := male.get_pixelv(point)
			var bust_pixel := skin.a > 0 and original.a == 0
			var bra_pixel := (skin == Color.WHITE or skin == Color("e6e1ea")) and skin != original
			var shirt_pixel := shirt.get_pixelv(point).a > 0
			uncovered += int((bust_pixel or bra_pixel) and not shirt_pixel)
			shirt_outside += int(shirt_pixel and not near_body(body, point, 2))
			legs_outside += int(legs.get_pixelv(point).a > 0 and not near_body(body, point, 3))
	check(uncovered == 0, "corpete cobre o busto e o sutiã (descobertos=%d)" % uncovered)
	check(shirt_outside == 0, "corpete acompanha o corpo (fora=%d)" % shirt_outside)
	check(legs_outside == 0, "saia e meias acompanham o corpo (fora=%d)" % legs_outside)
	var missing: Array[Vector2i] = []
	for r in ROWS.size():
		for c in ROWS[r]:
			var cell := Rect2i(c * CELL, r * CELL, CELL, CELL)
			if legs.get_region(cell).is_invisible():
				missing.append(Vector2i(r, c))
	check(missing.is_empty(), "saia ou rastro presente nos 31 quadros (faltam=%s)" % [missing])


func check_mask_and_hair() -> void:
	var world_mask := png(PLAYER + "cape/Maid.png")
	var hud_mask := png(HUD + "cape/maid.png")
	var reference := png(HUD + "cape/ghostly_branca.png")
	check(hud_mask.get_data() == reference.get_data(), "máscara branca da Ghostly nos 13 quadros do retrato")
	var visible := true
	for r in ROWS.size():
		for c in ROWS[r]:
			var rect := Rect2i(c * CELL, r * CELL, CELL, CELL)
			visible = visible and not world_mask.get_region(rect).is_invisible()
	check(visible, "máscara presente em todos os 31 quadros do mundo")
	var green := png(PLAYER + "cape/Ghostly_Verde.png")
	var wrong_shape := 0
	for y in world_mask.get_height():
		for x in world_mask.get_width():
			var guide := green.get_pixel(x, y)
			var face := guide.a > 0 and guide.g > guide.r and guide.g > guide.b
			var frame := Vector2i(x / CELL, y / CELL)
			var local := Vector2i(x % CELL, y % CELL)
			var cloth := world_mask.get_pixel(x, y)
			if frame == Vector2i(3, 6):
				if cloth.a > 0 and (not Rect2i(21, 23, 4, 6).has_point(local) or cloth.r < 0.65):
					wrong_shape += 1
				continue
			if frame.y == 7 and frame.x >= 2 and local.y >= 18:
				face = false
			if face != (cloth.a > 0) or (face and cloth.r < 0.65):
				wrong_shape += 1
	check(wrong_shape == 0, "o tecido branco cobre a máscara e deixa livre o contorno do vestido")
	var purple := false
	for hair in [png(PLAYER + "hair/Maid.png"), png(HUD + "hair/maid.png")]:
		for y in hair.get_height():
			for x in hair.get_width():
				var color: Color = hair.get_pixel(x, y)
				if color == Color("7a3fb8") or color == Color("a46ae0"):
					purple = true
	check(not purple, "cabelo do mundo e do HUD sem os pixels da armação roxa")
	var hair := png(HUD + "hair/maid.png")
	var crown_filled := true
	for frame in 13:
		var crown := hair.get_region(Rect2i(frame * 66 + 9, 3, 6, 5))
		crown_filled = crown_filled and crown.get_used_rect().get_area() >= 15
	check(crown_filled, "cabelo visível atrás da renda nos 13 quadros do HUD")
	var world_hair := png(PLAYER + "hair/Maid.png")
	var colors := {}
	for y in CELL:
		for x in CELL:
			var color := world_hair.get_pixel(x, y)
			if color.a > 0:
				colors[color.to_rgba32()] = true
	check(colors.size() <= 5, "cabelo e renda usam até cinco tons na pose parada do mundo")


func _initialize() -> void:
	if check_files():
		check_mask_and_hair()
		check_clothes()
	quit(1 if failures else 0)
