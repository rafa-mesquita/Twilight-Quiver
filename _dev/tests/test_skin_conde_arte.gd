extends SceneTree

# Arte da skin Conde (vampiro), gerada por _dev/ferramentas-skin/gerar_skin_conde.gd:
# gola da HUD cobre o contorno das máscaras, olho vermelho no corpo, capa com
# preto dominando e peças sem pixel duplicado do corpo.
const P := "res://assets/player/"
const H := "res://assets/Hud/playerHud/"
const BLACKS := ["0e0d16", "1c1a2a", "2e2b44"]
const WORLD := {
	"skin/Conde.png": Vector2i(192, 256), "legs/Conde.png": Vector2i(192, 256),
	"shirt/Conde.png": Vector2i(192, 256), "cape/Conde.png": Vector2i(192, 256),
	"hair/Conde.png": Vector2i(192, 256), "quiver/Conde.png": Vector2i(192, 224),
	"bow/Conde_back.png": Vector2i(192, 224), "bow/Conde_front.png": Vector2i(160, 64),
}
const HUD := ["head/conde.png", "hair/conde.png", "cape/conde.png", "shirt/conde.png"]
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


func hx(c: Color) -> String:
	return c.to_html(false)


func test_files() -> bool:
	var ok := true
	for rel in WORLD:
		var im := png(P + rel)
		var good: bool = im != null and im.get_size() == WORLD[rel]
		check(good, "mundo %s existe com %s" % [rel, WORLD[rel]])
		ok = ok and good
	for rel in HUD:
		var im := png(H + rel)
		var good: bool = im != null and im.get_size() == Vector2i(858, 66)
		check(good, "HUD %s existe com 858x66" % rel)
		ok = ok and good
	return ok


func test_hud_collar() -> void:
	var base := png(H + "cape/default.png")
	var conde := png(H + "cape/conde.png")
	var holes := 0
	for f in 13:
		for y in 66:
			for x in 66:
				if base.get_pixel(f * 66 + x, y).a > 0 and conde.get_pixel(f * 66 + x, y).a <= 0:
					holes += 1
	check(holes == 0, "HUD: gola cobre todo o contorno da máscara default nos 13 quadros (buracos=%d)" % holes)


func test_body() -> void:
	var body := png(P + "skin/Conde.png")
	var blue := 0
	for y in body.get_height():
		for x in body.get_width():
			var c := body.get_pixel(x, y)
			if c.a > 0 and hx(c) == "2a2d48":
				blue += 1
	check(blue == 0, "corpo: sem olho azul 2a2d48 (achados=%d)" % blue)
	var red := 0
	for y in 32:
		for x in 32:
			var c := body.get_pixel(x, y)
			if c.a > 0 and hx(c) == "c8283a":
				red += 1
	check(red > 0, "corpo: olho vermelho c8283a no idle 0 (px=%d)" % red)


func test_cape_black() -> void:
	var cape := png(P + "cape/Conde.png")
	var total := 0
	var black := 0
	for y in cape.get_height():
		for x in cape.get_width():
			var c := cape.get_pixel(x, y)
			if c.a <= 0:
				continue
			total += 1
			if hx(c) in BLACKS:
				black += 1
	var ratio := float(black) / float(maxi(total, 1))
	check(total > 0 and ratio >= 0.6, "capa: preto domina (%.0f%% de %d px)" % [ratio * 100.0, total])


func test_no_body_dupes() -> void:
	var body := png(P + "skin/Conde.png")
	for slot in ["cape", "shirt", "hair", "legs"]:
		var im := png(P + slot + "/Conde.png")
		var dupes := 0
		for y in mini(im.get_height(), body.get_height()):
			for x in mini(im.get_width(), body.get_width()):
				var a := im.get_pixel(x, y)
				var b := body.get_pixel(x, y)
				if a.a > 0 and b.a > 0 and hx(a) == hx(b):
					dupes += 1
		check(dupes == 0, "%s: nenhum pixel idêntico ao corpo (achados=%d)" % [slot, dupes])


func _initialize() -> void:
	if test_files():
		test_hud_collar()
		test_body()
		test_cape_black()
		test_no_body_dupes()
	quit(1 if failures > 0 else 0)
