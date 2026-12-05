extends SceneTree

# Arte da base feminina padrão, gerada por _dev/ferramentas-skin/gerar_skin_feminina.gd:
# o corpo feminino só muda no tronco (cabeça/braços/pés iguais ao masculino), a camisa
# feminina cobre todo pixel novo do corpo, nenhuma roupa deixa pele aparecer onde a
# masculina cobria, e o rosto do retrato mantém o contorno da cabeça masculina.
# Rodar: Godot_console --headless --path . -s _dev/tests/test_skin_feminina_arte.gd
const P := "res://assets/player/"
const H := "res://assets/Hud/playerHud/"
const WORLD := ["fem/skin/Default.png", "fem/shirt/Default.png", "fem/legs/Default.png", "hair/Long_Hair.png"]
const HUD := ["fem/head/default.png", "fem/shirt/default.png", "hair/long_hair.png"]
const GRID_COLS := 6
const GRID_ROWS := 8
const CELL := 32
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


func test_fem_head_same_contour() -> void:
	var male := png(H + "head/default.png")
	var fem := png(H + "fem/head/default.png")
	var diff := 0
	for y in male.get_height():
		for x in male.get_width():
			if (male.get_pixel(x, y).a > 0.5) != (fem.get_pixel(x, y).a > 0.5):
				diff += 1
	check(diff == 0, "retrato: rosto feminino com o mesmo contorno da cabeça masculina nos 13 quadros (diferenças=%d)" % diff)


func test_fem_head_has_changes() -> void:
	var male := png(H + "head/default.png")
	var fem := png(H + "fem/head/default.png")
	var diff := 0
	for y in male.get_height():
		for x in male.get_width():
			if male.get_pixel(x, y) != fem.get_pixel(x, y):
				diff += 1
	check(diff > 0, "retrato: rosto feminino tem traços próprios (px diferentes=%d)" % diff)


func _initialize() -> void:
	if test_files():
		test_fem_body_only_torso_differs()
		test_fem_body_has_shape()
		test_bust_covered_by_fem_shirt()
		test_fem_clothes_cover_like_male()
		test_fem_head_same_contour()
		test_fem_head_has_changes()
	quit(1 if failures > 0 else 0)
