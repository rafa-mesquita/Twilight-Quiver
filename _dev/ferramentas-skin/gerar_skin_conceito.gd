extends SceneTree

# Gera a skin do conceito (cabelo branco + arco verde) recolorindo as sheets da
# Default com as trocas de cor extraídas pixel a pixel dos painéis do conceito.
const ROOT := "C:/Users/rafam/Desktop/Rpositórios Github - claude/Pessoal/Twilight-Quiver/"
const NAME := "Nova_Skin"  # PROVISÓRIO: o Rafa define o nome final
const P := "assets/player/"
const H := "assets/Hud/playerHud/"

const BOW := {"c492cf": "2fd27a", "dfc5e5": "b8ffcf", "2a2d48": "1f9e57"}
const WORLD := {
	"skin": {"2a2d48": "4dff8f"},
	"hair": {"f6ddcb": "f2f5f7", "b4a193": "a9b2bc"},
	"shirt": {"171b35": "111117", "1f2239": "1a1a22", "9e737e": "c9ced6"},
	"legs": {"463341": "5a606b", "9e737e": "c9ced6", "dfc5e5": "b8ffcf", "171b35": "111117", "1f2239": "1a1a22", "101430": "0b0b0f"},
	"quiver": {"c492cf": "2fd27a", "dfc5e5": "b8ffcf"},
}
# Capa + máscara: [cor da capa, sombra da máscara, máscara, brilho da máscara]
const CAPES := {
	"": ["1e1b26", "1e1b26", "3a3f4b", "5a606b"],
	"_Verde": ["1e1b26", "1f9e57", "4dff8f", "b8ffcf"],
	"_Branca": ["2a1b4d", "2a1b4d", "e6eaee", "ffffff"],
}
const HUD := {
	"head": {"2a2d48": "1f9e57", "646a9a": "4dff8f"},
	"hair": {"f6ddcb": "f2f5f7", "f2d2ba": "e3e8ec", "cfb098": "c5ccd3", "b4a193": "a9b2bc", "b09581": "a1aab4", "9a8677": "8a939e"},
	"shirt": {"171b35": "111117", "03082c": "0a0a0d"},
}
# HUD máscara: 381f3e (sombra), 513558, 71497b (base), 7d5288 (brilho)
const HUD_CAPES := {
	"": {"381f3e": "1e1b26", "513558": "2c2f38", "71497b": "3a3f4b", "7d5288": "454b58"},
	"_Verde": {"381f3e": "1f9e57", "513558": "35c472", "71497b": "4dff8f", "7d5288": "7dffab"},
	"_Branca": {"381f3e": "b9c0c8", "513558": "d2d8de", "71497b": "e6eaee", "7d5288": "f6f8fa"},
}

func load_abs(p: String) -> Image:
	var i := Image.load_from_file(ROOT + p)
	i.convert(Image.FORMAT_RGBA8)
	return i

func hx(c: Color) -> String:
	return c.to_html(false)

func recolor(im: Image, m: Dictionary) -> Dictionary:
	var unmapped := {}
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			if c.a <= 0:
				continue
			var k := hx(c)
			if m.has(k):
				var n := Color.html(m[k])
				n.a = c.a
				im.set_pixel(x, y, n)
			else:
				unmapped[k] = int(unmapped.get(k, 0)) + 1
	return unmapped

func save(im: Image, p: String) -> void:
	var err := im.save_png(ROOT + p)
	print("  ", p, " ", "OK" if err == OK else "ERRO %d" % err)

func is_face(c: Color) -> bool:
	var k := hx(c)
	return k == "f6cdba" or k == "d0908e"

func make_cape(suffix: String, cols: Array) -> void:
	var src := load_abs(P + "cape/Default.png")
	var body := load_abs(P + "skin/Default.png")
	var out := src.duplicate()
	var dark := "381f3e"
	var w := src.get_width()
	var h := src.get_height()
	# sombra da máscara = escuro com rosto embaixo e a <=2px da máscara (71497b),
	# + escuros sem corpo embaixo encostados nessa sombra (1 passo).
	var near_mask := func(x: int, y: int) -> bool:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var qx := x + dx
				var qy := y + dy
				if qx >= 0 and qy >= 0 and qx < w and qy < h and (qx / 32 == x / 32) and (qy / 32 == y / 32):
					if hx(src.get_pixel(qx, qy)) == "71497b":
						return true
		return false
	var shadow := {}
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a > 0 and hx(c) == dark and is_face(body.get_pixel(x, y)) and near_mask.call(x, y):
				shadow[Vector2i(x, y)] = true
	var grow := {}
	for p in shadow:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and not shadow.has(q) and q.x / 32 == p.x / 32 and q.y / 32 == p.y / 32:
				if hx(src.get_pixel(q.x, q.y)) == dark and body.get_pixel(q.x, q.y).a <= 0 and near_mask.call(q.x, q.y):
					grow[q] = true
	for q in grow:
		shadow[q] = true
	var unmapped := {}
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a <= 0:
				continue
			var k := hx(c)
			var n := ""
			if k == dark:
				n = cols[1] if shadow.has(Vector2i(x, y)) else cols[0]
			elif k == "71497b":
				n = cols[2]
			elif k == "c492cf":
				n = cols[3]
			else:
				unmapped[k] = int(unmapped.get(k, 0)) + 1
				continue
			var nc := Color.html(n)
			nc.a = c.a
			out.set_pixel(x, y, nc)
	print("  capa", suffix, ": sombra da mascara=", shadow.size(), "px  nao mapeado=", unmapped)
	save(out, P + "cape/" + NAME + suffix + ".png")

func _init() -> void:
	print("== mundo ==")
	for slot in WORLD:
		var im := load_abs(P + slot + "/Default.png")
		var um := recolor(im, WORLD[slot])
		print("  ", slot, " nao mapeado: ", um)
		save(im, P + slot + "/" + NAME + ".png")
	for side in ["back", "front"]:
		var im := load_abs(P + "bow/Default_" + side + ".png")
		print("  bow ", side, " nao mapeado: ", recolor(im, BOW))
		save(im, P + "bow/" + NAME + "_" + side + ".png")
	for suffix in CAPES:
		make_cape(suffix, CAPES[suffix])
	print("== HUD ==")
	var lname := NAME.to_lower()
	for slot in HUD:
		var im := load_abs(H + slot + "/default.png")
		print("  hud ", slot, " nao mapeado: ", recolor(im, HUD[slot]))
		save(im, H + slot + "/" + lname + ".png")
	for suffix in HUD_CAPES:
		var im := load_abs(H + "cape/default.png")
		print("  hud capa", suffix, " nao mapeado: ", recolor(im, HUD_CAPES[suffix]))
		save(im, H + "cape/" + (NAME + suffix).to_lower() + ".png")
	quit()
