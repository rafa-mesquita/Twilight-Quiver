extends SceneTree

# Folhas de revisão da base feminina padrão (saída em _dev/conceitos-skin/, não versionar):
#  (a) mundo ×8: masculino vs feminina V1 (silhueta) vs V2 (volume), vestidos e só o
#      corpo, em Idle/Walk/Attack; + V1 com o Long_Hair.
#  (a2) mundo ×6: as outras linhas (parado, morte, dash) do masculino e da V1.
#  (b) retrato ×6: rosto feminino sozinho e com cabelo/máscara Default, Pirata, Conde,
#      Bluey_Ghostly e long_hair, com o masculino em cima pra comparar; + quadros de
#      piscada e cabeça baixa do feminino.
# Rodar depois do gerar_skin_feminina.gd:
#   Godot_console --headless --path . -s _dev/ferramentas-skin/folha_revisao_feminina.gd
const OUT := "res://_dev/conceitos-skin/2026-12-05-feminina-"
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]
const BG := Color(0.102, 0.063, 0.188)
const FG := Color(0.9, 0.85, 1.0)
const TAG := Color(1, 0.8, 0.3)
const P := "res://assets/player/"
const H := "res://assets/Hud/playerHud/"
const GAP := 16
const LBL := 28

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
	var i := Image.load_from_file(ProjectSettings.globalize_path(p))
	i.convert(Image.FORMAT_RGBA8)
	return i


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
	if src != null and sy + 32 <= src.get_height() and sx + 32 <= src.get_width():
		dst.blend_rect(src, Rect2i(sx, sy, 32, 32), Vector2i.ZERO)


# kit: {slot: caminho res://}; slots sem caminho ficam de fora (só o corpo, p.ex.)
func kit(m: Dictionary) -> Dictionary:
	var d := {}
	for s in m:
		d[s] = L(m[s])
	return d


func dressed(skin: String, shirt: String, legs: String, hair := "Default") -> Dictionary:
	return kit({
		"skin": skin, "legs": legs, "quiver": P + "quiver/Default.png", "shirt": shirt,
		"cape": P + "cape/Default.png", "hair": P + "hair/" + hair + ".png",
		"bowb": P + "bow/Default_back.png", "bowf": P + "bow/Default_front.png",
	})


func cell(s: Dictionary, row: int, col: int) -> Image:
	var c := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var front: bool = row == 2 or row == 6
	if not front and row < 7:
		blit(c, s.get("bowb"), col * 32, row * 32)
	for p in ["skin", "legs", "quiver", "shirt", "cape", "hair"]:
		blit(c, s.get(p), col * 32, row * 32)
	if front and col < 5 and s.has("bowf"):
		c.blend_rect(s["bowf"], Rect2i(col * 32, 0 if row == 2 else 32, 32, 32), Vector2i.ZERO)
	return c


# Uma faixa: quadros das linhas `rows` lado a lado, escala sc.
func strip(k: Dictionary, rows: Array, sc: int) -> Image:
	var n := 0
	for r in rows:
		n += ROWS[r]
	var w := Image.create(n * 32 + (rows.size() - 1) * 4, 32, false, Image.FORMAT_RGBA8)
	w.fill(BG)
	var x := 0
	for r in rows:
		for c in ROWS[r]:
			w.blend_rect(cell(k, r, c), Rect2i(0, 0, 32, 32), Vector2i(x, 0))
			x += 32
		x += 4
	w.resize(w.get_width() * sc, w.get_height() * sc, Image.INTERPOLATE_NEAREST)
	return w


func sheet(entries: Array, rows: Array, sc: int, path: String) -> void:
	var strips: Array[Image] = []
	var wmax := 0
	for e in entries:
		var s := strip(e[1], rows, sc)
		strips.append(s)
		wmax = maxi(wmax, s.get_width())
	var hstep: int = LBL + 32 * sc + GAP
	var out := Image.create(wmax + 2 * GAP, GAP + entries.size() * hstep, false, Image.FORMAT_RGBA8)
	out.fill(BG)
	for i in entries.size():
		var y := GAP + i * hstep
		text(out, entries[i][0], GAP, y, 4, TAG if String(entries[i][0]).contains("FEM") else FG)
		out.blend_rect(strips[i], Rect2i(Vector2i.ZERO, strips[i].get_size()), Vector2i(GAP, y + LBL))
	out.save_png(ProjectSettings.globalize_path(path))
	print("ok ", path, " ", out.get_size())


# Retrato: camadas na ordem do jogo (head → shirt → cape → hair) + moldura.
func portrait(head: String, shirt: String, cape: String, hair: String, f: int, sc: int) -> Image:
	var im := Image.create(66, 66, false, Image.FORMAT_RGBA8)
	im.fill(BG)
	for p in [head, shirt, cape, hair]:
		if p != "":
			im.blend_rect(L(p), Rect2i(f * 66, 0, 66, 66), Vector2i.ZERO)
	im.blend_rect(L(H + "border.png"), Rect2i(0, 66, 66, 66), Vector2i.ZERO)
	im.resize(66 * sc, 66 * sc, Image.INTERPOLATE_NEAREST)
	return im


func portraits(path: String) -> void:
	var sc := 6
	var looks := [
		["SOZINHO", "", ""],
		["DEFAULT", "cape/default.png", "hair/default.png"],
		["PIRATA", "cape/pirata.png", "hair/pirata.png"],
		["CONDE", "cape/conde.png", "hair/conde.png"],
		["BLUEY_GHOSTLY", "cape/bluey.png", "hair/bluey_ghostly.png"],
		["LONG_HAIR", "cape/default.png", "hair/long_hair.png"],
	]
	var faces := [
		["MASCULINO", H + "head/default.png", H + "shirt/default.png", 0],
		["FEMININO", H + "fem/head/default.png", H + "fem/shirt/default.png", 0],
		["FEMININO PISCANDO Q2", H + "fem/head/default.png", H + "fem/shirt/default.png", 2],
		["FEMININO CABECA BAIXA Q8", H + "fem/head/default.png", H + "fem/shirt/default.png", 8],
	]
	var pw := 66 * sc
	var colw := pw + GAP
	var rowh := LBL + LBL + pw + GAP
	var out := Image.create(GAP + looks.size() * colw, GAP + faces.size() * rowh, false, Image.FORMAT_RGBA8)
	out.fill(BG)
	for r in faces.size():
		var y := GAP + r * rowh
		text(out, faces[r][0], GAP, y, 4, TAG if String(faces[r][0]).contains("FEM") else FG)
		for c in looks.size():
			var x := GAP + c * colw
			text(out, looks[c][0], x, y + LBL, 3, FG)
			var cape: String = H + looks[c][1] if looks[c][1] != "" else ""
			var hair: String = H + looks[c][2] if looks[c][2] != "" else ""
			var im := portrait(faces[r][1], faces[r][2], cape, hair, faces[r][3], sc)
			out.blend_rect(im, Rect2i(0, 0, pw, pw), Vector2i(x, y + 2 * LBL))
	out.save_png(ProjectSettings.globalize_path(path))
	print("ok ", path, " ", out.get_size())


func _init() -> void:
	var c := "res://_dev/conceitos-skin/2026-12-05-feminina-"
	var male := dressed(P + "skin/Default.png", P + "shirt/Default.png", P + "legs/Default.png")
	var v1 := dressed(P + "fem/skin/Default.png", P + "fem/shirt/Default.png", P + "fem/legs/Default.png")
	var v2 := dressed(c + "corpo-v2.png", c + "camisa-v2.png", P + "fem/legs/Default.png")
	var v1_long := dressed(P + "fem/skin/Default.png", P + "fem/shirt/Default.png", P + "fem/legs/Default.png", "Long_Hair")
	var body_m := kit({"skin": P + "skin/Default.png"})
	var body_1 := kit({"skin": P + "fem/skin/Default.png"})
	var body_2 := kit({"skin": c + "corpo-v2.png"})
	sheet([
		["MASCULINO", male], ["FEM V1 SILHUETA", v1], ["FEM V2 VOLUME", v2],
		["FEM V1 + LONG_HAIR", v1_long],
		["CORPO MASCULINO", body_m], ["CORPO FEM V1", body_1], ["CORPO FEM V2", body_2],
	], [0, 1, 2], 8, OUT + "mundo.png")
	sheet([
		["MASCULINO", male], ["FEM V1 SILHUETA", v1], ["FEM V2 VOLUME", v2],
		["CORPO MASCULINO", body_m], ["CORPO FEM V1", body_1],
	], [3, 4, 5, 6, 7], 6, OUT + "mundo-outras-linhas.png")
	portraits(OUT + "retrato.png")
	quit()
