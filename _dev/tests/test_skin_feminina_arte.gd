extends SceneTree

# Arte da base feminina padrão, gerada por _dev/ferramentas-skin/gerar_skin_feminina.gd:
# o corpo feminino só muda no tronco (cabeça/braços/pés iguais ao masculino), a camisa
# feminina cobre todo pixel novo do corpo, nenhuma roupa deixa pele aparecer onde a
# masculina cobria, e a cabeça feminina tem testa e sobrancelhas próprias.
# Rodar: Godot_console --headless --path . -s _dev/tests/test_skin_feminina_arte.gd
const P := "res://assets/player/"
const H := "res://assets/Hud/playerHud/"
const WORLD := ["fem/skin/Default.png", "fem/shirt/Default.png", "fem/legs/Default.png", "hair/Long_Hair.png"]
const HUD := ["fem/head/default.png", "fem/shirt/default.png", "hair/long_hair.png"]
const GRID_COLS := 6
const GRID_ROWS := 8
const CELL := 32
const TORSO_FRAMES := [3, 4, 5, 6, 3, 2, 4, 2]
var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func png(p: String) -> Image:
	var path := ProjectSettings.globalize_path(p)
	if not FileAccess.file_exists(path):
		return null
	var i := Image.load_from_file(path)
	i.convert(Image.FORMAT_RGBA8)
	return i


func opaque(img: Image, x: int, y: int) -> bool:
	return img.get_pixel(x, y).a > 0


func test_front_lock_over_hood() -> void:
	var body := png(P + "skin/Default.png")
	var face := png(P + "fem/skin/Default.png")
	var rows := [3, 4, 5, 6, 3, 2, 4, 4]
	var util := preload("res://_dev/ferramentas-skin/skin_gen_util.gd")
	for path in ["hair/Forest_Archer.png", "fem/hair/Gingerale.png", "fem/hair/Red_Velvet.png"]:
		var hair := png(P + path)
		var covered := 0
		var gaps := 0
		var loose_tips := 0
		var poses := 0
		for r in rows.size():
			for c in rows[r]:
				var offset: Variant = util.eye_offset(body, r, c, "2a2d48", Vector2i(15, 13))
				if offset == null:
					continue
				poses += 1
				var origin: Vector2i = Vector2i(c, r) * CELL + offset
				# A lateral da testa muda até dois pixels em relação aos olhos.
				for y in range(10, 13):
					var skin_edge := 15
					var hair_edge := 15
					for x in range(15, 24):
						if face.get_pixelv(origin + Vector2i(x, y)).a > 0:
							skin_edge = x
						if hair.get_pixelv(origin + Vector2i(x, y)).a > 0:
							hair_edge = x
					for x in range(skin_edge + 1, hair_edge):
						if hair.get_pixelv(origin + Vector2i(x, y)).a == 0:
							gaps += 1
					if y == 12 and absi(hair_edge - skin_edge) > 1:
						loose_tips += 1
				var light := hair.get_pixelv(origin + Vector2i(18, 8))
				var outline := hair.get_pixelv(origin + Vector2i(20, 7))
				for y in [9, 10]:
					if light.a == 0 or hair.get_pixelv(origin + Vector2i(19, y)) != light:
						covered += 1
					if outline.a == 0 or hair.get_pixelv(origin + Vector2i(21, y)) != outline:
						covered += 1
				if hair.get_pixelv(origin + Vector2i(19, 6)) != outline:
					covered += 1
		check(poses == 26 and covered == 0, "%s: mecha da têmpora contínua nas %d poses com capuz" % [path, poses])
		check(gaps == 0 and loose_tips == 0, "%s: junção da testa com a franja (%d frestas, %d pontas afastadas)" % [path, gaps, loose_tips])


func test_files() -> bool:
	var ok := true
	for rel in WORLD:
		var im := png(P + rel)
		var good: bool = im != null and im.get_size() == Vector2i(192, 256)
		check(good, "mundo %s existe com 192x256" % rel)
		ok = ok and good
	for rel in HUD:
		var im := png(H + rel)
		var good: bool = im != null and im.get_size() == Vector2i(858, 66)
		check(good, "HUD %s existe com 858x66" % rel)
		ok = ok and good
	return ok


# Algum px opaco de `img` a ≤1 px (Chebyshev) de (x,y), sem sair da célula.
func near_opaque(img: Image, cell: Rect2i, x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := Vector2i(x + dx, y + dy)
			if cell.has_point(q) and opaque(img, q.x, q.y):
				return true
	return false


func test_fem_body_only_torso_differs() -> void:
	var male := png(P + "skin/Default.png")
	var fem := png(P + "fem/skin/Default.png")
	var shirt := png(P + "shirt/Default.png")
	var stray := 0
	for r in GRID_ROWS:
		for c in GRID_COLS:
			var cell := Rect2i(c * CELL, r * CELL, CELL, CELL)
			for y in range(cell.position.y, cell.end.y):
				for x in range(cell.position.x, cell.end.x):
					if male.get_pixel(x, y) != fem.get_pixel(x, y) and not near_opaque(shirt, cell, x, y):
						stray += 1
						if stray <= 5:
							print("  px fora do tronco: quadro (%d,%d) px (%d,%d)" % [r, c, x - cell.position.x, y - cell.position.y])
	check(stray == 0, "corpo: só o tronco (camisa masculina ±1px) difere do masculino nos 48 quadros (fora=%d)" % stray)


func test_fem_body_has_shape() -> void:
	var male := png(P + "skin/Default.png")
	var fem := png(P + "fem/skin/Default.png")
	var diff := 0
	for y in CELL:
		for x in CELL:
			if male.get_pixel(x, y) != fem.get_pixel(x, y):
				diff += 1
	check(diff >= 2, "corpo: idle quadro 0 tem forma feminina (px diferentes=%d)" % diff)


func test_bust_covered_by_fem_shirt() -> void:
	var male := png(P + "skin/Default.png")
	var fem := png(P + "fem/skin/Default.png")
	var shirt := png(P + "fem/shirt/Default.png")
	var bare := 0
	for y in fem.get_height():
		for x in fem.get_width():
			if opaque(fem, x, y) and not opaque(male, x, y) and not opaque(shirt, x, y):
				bare += 1
	check(bare == 0, "camisa feminina cobre todo px novo do corpo (descobertos=%d)" % bare)


func test_white_bra() -> void:
	var male := png(P + "skin/Default.png")
	var fem := png(P + "fem/skin/Default.png")
	var shirt := png(P + "fem/shirt/Default.png")
	var male_white := 0
	var fem_white := 0
	for y in range(17, 22):
		for x in CELL:
			male_white += int(male.get_pixel(x, y) == Color.WHITE)
			fem_white += int(fem.get_pixel(x, y) == Color.WHITE)
	check(fem_white >= 4 and male_white == 0,
		"sutiã branco nas linhas 17–21 do idle 0 (feminino=%d, masculino=%d)" % [fem_white, male_white])

	var missing: Array[Vector2i] = []
	var uncovered := 0
	for r in TORSO_FRAMES.size():
		for c in TORSO_FRAMES[r]:
			var added_white := 0
			for y in range(r * CELL, (r + 1) * CELL):
				for x in range(c * CELL, (c + 1) * CELL):
					if fem.get_pixel(x, y) == Color.WHITE and male.get_pixel(x, y) != Color.WHITE:
						added_white += 1
						uncovered += int(not opaque(shirt, x, y))
			if added_white == 0:
				missing.append(Vector2i(r, c))
	check(missing.is_empty(), "sutiã nos quadros com tronco, incluindo morte e dash (faltam=%s)" % [missing])
	check(uncovered == 0, "camisa feminina cobre o sutiã (descobertos=%d)" % uncovered)


func test_long_hair_in_death_and_dash() -> void:
	var short_hair := png(P + "hair/Default.png")
	var long_hair := png(P + "hair/Long_Hair.png")
	var frames := [Vector2i(6, 3), Vector2i(7, 0), Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3)]
	var missing: Array[Vector2i] = []
	for frame in frames:
		var added := 0
		for y in range(frame.x * CELL, (frame.x + 1) * CELL):
			for x in range(frame.y * CELL, (frame.y + 1) * CELL):
				if opaque(long_hair, x, y) and not opaque(short_hair, x, y):
					added += 1
		if added == 0:
			missing.append(frame)
	check(missing.is_empty(), "Long_Hair tem mechas na morte deitada e nos quatro quadros do dash (faltam=%s)" % [missing])


# Anti-meta do design: nada de pele vazando. Onde a roupa masculina cobria o corpo,
# a feminina continua cobrindo (se o corpo feminino ainda tem px ali).
func test_fem_clothes_cover_like_male() -> void:
	var fem := png(P + "fem/skin/Default.png")
	for slot in ["shirt", "legs"]:
		var male_part := png(P + slot + "/Default.png")
		var fem_part := png(P + "fem/" + slot + "/Default.png")
		var leak := 0
		for y in fem.get_height():
			for x in fem.get_width():
				if opaque(male_part, x, y) and opaque(fem, x, y) and not opaque(fem_part, x, y):
					leak += 1
		check(leak == 0, "%s feminina cobre o corpo onde a masculina cobria (vazamentos=%d)" % [slot, leak])


func test_fem_head_contour_and_brows() -> void:
	var male := png(H + "head/default.png")
	var fem := png(H + "fem/head/default.png")
	var origin := male.get_region(Rect2i(0, 0, 66, 66)).get_used_rect().position
	var lower_contour := 0
	var scalp_gaps := 0
	var gaps := 0
	var missing_strokes := 0
	var clipped_lashes := 0
	for frame in 13:
		var cell := Rect2i(frame * 66, 0, 66, 66)
		var offset := male.get_region(cell).get_used_rect().position - origin
		var brow_area := Rect2i(cell.position + offset + Vector2i(25, 24), Vector2i(29, 6))
		for point in [Vector2i(32, 6), Vector2i(23, 12), Vector2i(16, 21), Vector2i(15, 26)]:
			scalp_gaps += int(fem.get_pixelv(cell.position + offset + point).a == 0)
		if frame in [0, 1, 3, 4, 6, 9, 11, 12]:
			for point in [Vector2i(34, 28), Vector2i(53, 26), Vector2i(46, 28)]:
				clipped_lashes += int(fem.get_pixelv(cell.position + offset + point) != Color("4a2a36"))
		for y in 66:
			for x in range(cell.position.x, cell.end.x):
				if brow_area.has_point(Vector2i(x, y)):
					gaps += int(not opaque(fem, x, y))
				elif y >= 30 + offset.y:
					lower_contour += int(opaque(fem, x, y) != opaque(male, x, y))
		for brow in [Vector2i(23, 36), Vector2i(43, 53)]:
			var previous_y := -1
			for x in range(brow.x, brow.y + 1):
				var stroke_y := -1
				for y in range(22, 28):
					if fem.get_pixelv(cell.position + offset + Vector2i(x, y)) in [Color("996f65"), Color("80594f")]:
						stroke_y = y
						break
				missing_strokes += int(stroke_y < 0 or (previous_y >= 0 and absi(stroke_y - previous_y) > 1))
				previous_y = stroke_y
	check(scalp_gaps == 0 and lower_contour == 0, "retrato sem cabelo: testa e têmporas completas e contorno inferior preservado")
	check(gaps == 0, "retrato: base feminina sem frestas sob as sobrancelhas nos 13 quadros")
	check(clipped_lashes == 0, "retrato: os cílios abertos atravessam os recortes do molde original")
	check(missing_strokes == 0, "retrato: ambas as sobrancelhas são contínuas com o cabelo oculto nos 13 quadros")


func test_fem_head_has_changes() -> void:
	var male := png(H + "head/default.png")
	var fem := png(H + "fem/head/default.png")
	var diff := 0
	for y in male.get_height():
		for x in male.get_width():
			if male.get_pixel(x, y) != fem.get_pixel(x, y):
				diff += 1
	check(diff > 0, "retrato: rosto feminino tem traços próprios (px diferentes=%d)" % diff)


func test_fem_head_blink() -> void:
	var head := png(H + "fem/head/default.png")
	for eye in [Rect2i(25, 27, 12, 8), Rect2i(43, 27, 12, 8)]:
		var heights: Array[int] = []
		var continuous := true
		for frame in [7, 8, 9]:
			var rows: Array[int] = []
			for y in range(eye.position.y, eye.end.y):
				for x in range(eye.position.x, eye.end.x):
					var pixel := head.get_pixel(frame * 66 + x, y)
					if pixel in [Color("646a9a"), Color("2a2d48")]:
						rows.append(y)
						break
			heights.append(rows.size())
			if not rows.is_empty():
				continuous = continuous and rows.back() - rows.front() + 1 == rows.size()
		check(continuous and heights[0] == 0 and heights[1] > 0 and heights[1] < heights[2],
			"retrato: a íris em x=%d reabre sem linha cortando a pupila (alturas=%s)" % [eye.position.x, heights])


func _initialize() -> void:
	if test_files():
		test_fem_body_only_torso_differs()
		test_fem_body_has_shape()
		test_bust_covered_by_fem_shirt()
		test_white_bra()
		test_long_hair_in_death_and_dash()
		test_front_lock_over_hood()
		test_fem_clothes_cover_like_male()
		test_fem_head_contour_and_brows()
		test_fem_head_has_changes()
		test_fem_head_blink()
	quit(1 if failures > 0 else 0)
