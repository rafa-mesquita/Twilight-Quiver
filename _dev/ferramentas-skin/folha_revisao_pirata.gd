extends SceneTree

# Prévia da skin Pirata: (1) Default x Pirata x misturas, 3 primeiras linhas de
# animação; (2) retrato da loja frame 0 grande. Saída em _dev/conceitos-skin/.
const ROOT := "C:/Users/rafam/Desktop/Rpositórios Github - claude/Pessoal/Twilight-Quiver/"
const OUT := ROOT + "_dev/conceitos-skin/2026-12-02-pirata-previa.png"
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]
const BG := Color(0.102, 0.063, 0.188)
const P := "assets/player/"
const H := "assets/Hud/playerHud/"

func L(p: String) -> Image:
	var i := Image.load_from_file(ROOT + p)
	i.convert(Image.FORMAT_RGBA8)
	return i

func blit(dst: Image, src: Image, sx: int, sy: int) -> void:
	if sy + 32 <= src.get_height() and sx + 32 <= src.get_width():
		dst.blend_rect(src, Rect2i(sx, sy, 32, 32), Vector2i.ZERO)

# kit = {slot: nome} ; bow usa _back/_front
func kit(m: Dictionary) -> Dictionary:
	var d := {}
	for s in ["skin", "legs", "quiver", "shirt", "cape", "hair"]:
		d[s] = L(P + s + "/" + m.get(s, "Default") + ".png")
	d["bowb"] = L(P + "bow/" + m.get("bow", "Default") + "_back.png")
	d["bowf"] = L(P + "bow/" + m.get("bow", "Default") + "_front.png")
	return d

func cell(s: Dictionary, row: int, col: int) -> Image:
	var c := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var front: bool = row == 2 or row == 6
	if not front and row < 7:
		blit(c, s["bowb"], col * 32, row * 32)
	for part in ["skin", "legs", "quiver", "shirt", "cape", "hair"]:
		blit(c, s[part], col * 32, row * 32)
	if front and col < 5:
		c.blend_rect(s["bowf"], Rect2i(col * 32, 0 if row == 2 else 32, 32, 32), Vector2i.ZERO)
	return c

func hud(sets: Array, f: int) -> Image:
	var im := Image.create(66, 66, false, Image.FORMAT_RGBA8)
	for layer in sets:
		var src := L(H + layer[0] + "/" + layer[1] + ".png")
		im.blend_rect(src, Rect2i(f * 66, 0, 66, 66), Vector2i.ZERO)
	return im

func _init() -> void:
	var pir := {"legs": "Pirata", "quiver": "Pirata", "shirt": "Pirata", "cape": "Pirata", "hair": "Pirata", "bow": "Pirata"}
	var kits := [
		kit({}),
		kit(pir),
		kit({"hair": "Pirata"}),  # chapéu Pirata com o resto Default
		kit({"legs": "Pirata", "quiver": "Pirata", "shirt": "Pirata", "cape": "Pirata", "bow": "Pirata", "hair": "Nautica"}),
	]
	var S := 5
	var cols := 5
	var block := cols * 32 + 6
	var w := kits.size() * block * S
	var world := Image.create(kits.size() * block, 3 * 32, false, Image.FORMAT_RGBA8)
	world.fill(BG)
	for k in kits.size():
		for row in 3:
			for col in ROWS[row]:
				world.blend_rect(cell(kits[k], row, col), Rect2i(0, 0, 32, 32), Vector2i(k * block + col * 32, row * 32))
	world.resize(world.get_width() * S, world.get_height() * S, Image.INTERPOLATE_NEAREST)
	var huds := [
		hud([["head", "default"], ["shirt", "default"], ["cape", "default"], ["hair", "default"]], 0),
		hud([["head", "default"], ["shirt", "pirata"], ["cape", "pirata"], ["hair", "pirata"]], 0),
		hud([["head", "default"], ["shirt", "default"], ["cape", "default"], ["hair", "pirata"]], 0),
		hud([["head", "default"], ["shirt", "pirata"], ["cape", "pirata"], ["hair", "nautica"]], 0),
	]
	var HS := 6
	var out := Image.create(w, world.get_height() + 66 * HS + 30, false, Image.FORMAT_RGBA8)
	out.fill(BG)
	out.blit_rect(world, Rect2i(Vector2i.ZERO, world.get_size()), Vector2i.ZERO)
	for i in huds.size():
		var h: Image = huds[i]
		h.resize(66 * HS, 66 * HS, Image.INTERPOLATE_NEAREST)
		var x0 := i * block * S + (block * S - 66 * HS) / 2
		var bg := Image.create(66 * HS, 66 * HS, false, Image.FORMAT_RGBA8)
		bg.fill(BG)
		out.blend_rect(h, Rect2i(0, 0, 66 * HS, 66 * HS), Vector2i(x0, world.get_height() + 30))
	out.save_png(OUT)
	print("ok ", OUT)
	quit()
