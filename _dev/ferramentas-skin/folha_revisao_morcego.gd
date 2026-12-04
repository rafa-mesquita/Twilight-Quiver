extends SceneTree

# Folha de revisão das skins Noturno e Conde: mundo (Idle, Walk, Atack, Death, Dash)
# + retrato da HUD (quadro 0) de cada skin, ao lado de comparações e das misturas
# da gola do Conde. Saída em _dev/conceitos-skin/.
const ROOT := "C:/Users/rafam/Desktop/Rpositórios Github - claude/Pessoal/Twilight-Quiver/"
const OUT := ROOT + "_dev/conceitos-skin/2026-12-04-morcego-previa.png"
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]
const SHOW_ROWS := [0, 1, 2, 6, 7]
const BG := Color(0.102, 0.063, 0.188)
const FG := Color(0.9, 0.85, 1.0)
const P := "assets/player/"
const H := "assets/Hud/playerHud/"
const S := 3   # escala do mundo
const HS := 3  # escala da HUD
const GAP := 12
const LBL := 24

const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
	"Q": "010101101111011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111", "_": "000000000000111", "+": "000010111010000",
	"-": "000000111000000", "/": "001001010100100", "0": "111101101101111", "1": "010110010010111",
	"2": "110001010100111", "3": "110001010001110", "4": "101101111001001", "5": "111100110001110",
	"6": "011100111101111", "7": "111001010010010", "8": "111101111101111", "9": "111101111001110",
}

func L(p: String) -> Image:
	var i := Image.load_from_file(ROOT + p)
	i.convert(Image.FORMAT_RGBA8)
	return i

func has(p: String) -> bool:
	return FileAccess.file_exists(ROOT + p)

func text(dst: Image, s: String, x: int, y: int, sc: int, col: Color) -> void:
	var cx := x
	for ch in s.to_upper():
		if FONT.has(ch):
			var g: String = FONT[ch]
			for i in 15:
				if g[i] == "1":
					dst.fill_rect(Rect2i(cx + (i % 3) * sc, y + (i / 3) * sc, sc, sc), col)
		cx += 4 * sc

func blit(dst: Image, src: Image, sx: int, sy: int) -> void:
	if sy + 32 <= src.get_height() and sx + 32 <= src.get_width():
		dst.blend_rect(src, Rect2i(sx, sy, 32, 32), Vector2i.ZERO)

# peça do slot com fallback pro Default
func part(slot: String, name: String) -> Image:
	var p: String = P + slot + "/" + name + ".png"
	if not has(p):
		push_warning("falta " + p + " -> Default")
		p = P + slot + "/Default.png"
	return L(p)

func bowimg(name: String, side: String) -> Image:
	for cand in [name + "_" + side, name + "_" + side.capitalize()]:
		var p: String = P + "bow/" + cand + ".png"
		if has(p):
			return L(p)
	push_warning("falta arco " + name + " " + side)
	return L(P + "bow/Default_" + side + ".png")

func kit(m: Dictionary) -> Dictionary:
	var d := {}
	for s in ["skin", "legs", "quiver", "shirt", "cape", "hair"]:
		d[s] = part(s, m.get(s, "Default"))
	d["bowb"] = bowimg(m.get("bow", "Default"), "back")
	d["bowf"] = bowimg(m.get("bow", "Default"), "front")
	return d

func cell(s: Dictionary, row: int, col: int) -> Image:
	var c := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var front: bool = row == 2 or row == 6
	if not front and row < 7:
		blit(c, s["bowb"], col * 32, row * 32)
	for p in ["skin", "legs", "quiver", "shirt", "cape", "hair"]:
		blit(c, s[p], col * 32, row * 32)
	if front and col < 5:
		c.blend_rect(s["bowf"], Rect2i(col * 32, 0 if row == 2 else 32, 32, 32), Vector2i.ZERO)
	return c

# sets = [[dir, nome], ...] na ordem de desenho
func hud(sets: Array) -> Image:
	var im := Image.create(66, 66, false, Image.FORMAT_RGBA8)
	im.fill(BG)
	for layer in sets:
		var p: String = H + layer[0] + "/" + layer[1] + ".png"
		if not has(p):
			push_warning("falta " + p + " -> default")
			p = H + layer[0] + "/default.png"
		im.blend_rect(L(p), Rect2i(0, 0, 66, 66), Vector2i.ZERO)
	var b := L(H + "border.png")
	im.blend_rect(b, Rect2i(0, 66, 66, 66), Vector2i.ZERO)
	im.resize(66 * HS, 66 * HS, Image.INTERPOLATE_NEAREST)
	return im

func hset(head: String, others: String, hair := "") -> Array:
	if hair == "":
		hair = others
	return [["cape", others], ["head", head], ["shirt", others], ["hair", hair]]

func world(k: Dictionary) -> Image:
	var w := Image.create(5 * 32, SHOW_ROWS.size() * 32, false, Image.FORMAT_RGBA8)
	w.fill(BG)
	for r in SHOW_ROWS.size():
		for col in ROWS[SHOW_ROWS[r]]:
			w.blend_rect(cell(k, SHOW_ROWS[r], col), Rect2i(0, 0, 32, 32), Vector2i(col * 32, r * 32))
	w.resize(w.get_width() * S, w.get_height() * S, Image.INTERPOLATE_NEAREST)
	return w

func _init() -> void:
	var skins := [
		["NOTURNO", kit({"skin": "Urban_Noturno", "legs": "Noturno", "quiver": "Noturno", "shirt": "Noturno", "cape": "Noturno", "hair": "Noturno", "bow": "Noturno"}), hset("urban_noturno", "noturno")],
		["CONDE", kit({"skin": "Conde", "legs": "Conde", "quiver": "Conde", "shirt": "Conde", "cape": "Conde", "hair": "Conde", "bow": "Conde"}), hset("conde", "conde")],
		["BLUEY", kit({"hair": "Bluey_Ghostly", "legs": "Bluey", "quiver": "Bluey", "shirt": "Bluey", "cape": "Bluey", "bow": "Bluey"}), hset("bluey", "bluey", "bluey_ghostly")],
		["HAWK", kit({"skin": "Hawk_Destiny", "legs": "Hawk", "quiver": "Hawk_Skeleton", "shirt": "Hawk", "cape": "Hawk", "hair": "Hawk", "bow": "Hawk_Skeleton"}), hset("hawk_destiny", "hawk")],
		["URBAN", kit({"skin": "Urban_Noturno", "legs": "Urban", "quiver": "Urban", "shirt": "Urban", "cape": "Urban", "hair": "Urban", "bow": "Urban"}), hset("urban_noturno", "urban")],
		["DESTINY", kit({"skin": "Hawk_Destiny", "legs": "Destiny", "shirt": "Destiny", "cape": "Destiny", "hair": "Destiny"}), hset("hawk_destiny", "destiny")],
		["RED_VELVET", kit({"legs": "Red_Velvet", "quiver": "Red_Velvet", "shirt": "Red_Velvet", "cape": "Red_Velvet", "hair": "Red_Velvet", "bow": "Red_Velvet"}), hset("red_velvet", "red_velvet")],
	]
	var bw := 5 * 32 * S
	var wh := SHOW_ROWS.size() * 32 * S
	var hw := 66 * HS
	var per_row := 3
	var bh := LBL + wh + GAP + hw
	var cols_total := per_row * (bw + GAP) + GAP
	var rows_total := 3
	var h_total := rows_total * (bh + GAP + LBL) + GAP + 20
	var out := Image.create(cols_total, h_total, false, Image.FORMAT_RGBA8)
	out.fill(BG)
	for i in skins.size():
		var gx := GAP + (i % per_row) * (bw + GAP)
		var gy := GAP + (i / per_row) * (bh + GAP + LBL)
		var nm: String = skins[i][0]
		var tag := Color(1, 0.8, 0.3) if i < 2 else FG
		text(out, nm, gx, gy, 3, tag)
		out.blend_rect(world(skins[i][1]), Rect2i(0, 0, bw, wh), Vector2i(gx, gy + LBL))
		var h := hud(skins[i][2])
		out.blend_rect(h, Rect2i(0, 0, hw, hw), Vector2i(gx, gy + LBL + wh + GAP))
	# linha de misturas: gola do Conde sobre 3 cabeças
	var mx := GAP + 1 * (bw + GAP)
	var my := GAP + 2 * (bh + GAP + LBL)
	var gx0 := GAP + 0
	var mixes := [
		["GOLA CONDE + DEFAULT", [["cape", "conde"], ["head", "default"], ["shirt", "default"], ["hair", "default"]]],
		["GOLA CONDE + URBAN_NOTURNO", [["cape", "conde"], ["head", "urban_noturno"], ["shirt", "default"], ["hair", "default"]]],
		["GOLA CONDE + LINKED_PINK", [["cape", "conde"], ["head", "linked_pink"], ["shirt", "default"], ["hair", "default"]]],
	]
	# Red_Velvet ocupa a coluna 0 da linha 3; misturas nas colunas 1-2 em 3 retratos
	var mix_w := hw + 18
	for m in mixes.size():
		var x := mx + m * 0
		x = mx + (m % 2) * (bw / 2 + GAP / 2)
		var y := my + (m / 2) * (hw + LBL + GAP)
		text(out, mixes[m][0], x, y, 2, FG)
		out.blend_rect(hud(mixes[m][1]), Rect2i(0, 0, hw, hw), Vector2i(x, y + 14))
	out.save_png(OUT)
	print("ok ", OUT, " ", out.get_size())
	quit()
