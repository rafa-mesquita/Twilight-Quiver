extends SceneTree

# Pós-edição do retrato da Pirata (HUD):
# 1. lê assets/Hud/playerHud/Pirata.aseprite (o Rafa edita lá);
# 2. a edição do Cabelo no FRAME 0 (diff vs o frame 0 de BASE) é replicada nos
#    outros 12 frames seguindo o balanço da cabeça (offset pela silhueta do rosto);
# 3. aplica sombra pontilhada (dithering xadrez) nas transições de tom do chapéu;
# 4. grava hair/pirata.png e regrava o .aseprite (demais camadas intactas).
# BASE = PNG do Cabelo ANTES da edição (passado como 1º arg; default: hair/pirata.png).
# Rodar: Godot_console --headless --path . -s _dev/ferramentas-skin/pirata_hud_pos_edicao.gd [-- base.png]
const R = preload("res://_dev/ferramentas-skin/aseprite_reader.gd")
const W = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const ASE := "res://assets/Hud/playerHud/Pirata.aseprite"
const HAIR := "res://assets/Hud/playerHud/hair/pirata.png"
const HEAD := "res://assets/Hud/playerHud/head/default.png"
const N := 66
const FRAMES := 13
# Tons do chapéu do claro pro escuro (só esses recebem dithering).
const HAT_TONES := ["524a60", "342e3e", "29232f", "241f2c"]


func img(p: String) -> Image:
	var i := Image.load_from_file(ProjectSettings.globalize_path(p) if p.begins_with("res://") else p)
	i.convert(Image.FORMAT_RGBA8)
	return i


func key(c: Color) -> String:
	return c.to_html(false) if c.a > 0 else ""


func head_offset(head: Image, f: int) -> Vector2i:
	var best := Vector2i.ZERO
	var best_d := 1 << 30
	for oy in range(-4, 5):
		for ox in range(-4, 5):
			var d := 0
			for y in range(0, N, 2):
				for x in range(0, N, 2):
					var a := head.get_pixel(x, y).a > 0
					var q := Vector2i(x + ox, y + oy)
					var b := q.x >= 0 and q.y >= 0 and q.x < N and q.y < N and head.get_pixel(f * N + q.x, q.y).a > 0
					if a != b:
						d += 1
			if d < best_d:
				best_d = d
				best = Vector2i(ox, oy)
	return best


# Dithering: pixel de tom i vizinho (4-viz.) de um tom i+1 vira i+1 no xadrez;
# a 2 px de distância, xadrez esparso — transição pontilhada de 2 px.
func dither(im: Image) -> int:
	var src := im.duplicate()
	var changed := 0
	for y in N:
		for x in N:
			var i := HAT_TONES.find(key(src.get_pixel(x, y)))
			if i < 0 or i == HAT_TONES.size() - 1:
				continue
			var darker: String = HAT_TONES[i + 1]
			var d1 := false
			var d2 := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for k in [1, 2]:
					var q: Vector2i = Vector2i(x, y) + d * k
					if q.x < 0 or q.y < 0 or q.x >= N or q.y >= N:
						continue
					if key(src.get_pixel(q.x, q.y)) == darker:
						if k == 1:
							d1 = true
						else:
							d2 = true
			if (d1 and (x + y) % 2 == 0) or (not d1 and d2 and x % 2 == 0 and y % 2 == 0):
				im.set_pixel(x, y, Color.html(darker))
				changed += 1
	return changed


# Volume na aba antes do dithering: sombra que a copa projeta (2 px abaixo do
# vinco 241f2c) e luz na parte de cima das pontas viradas (2 px abaixo do
# filete dourado de cima). Só mexe em px do tom base do chapéu.
func shade_brim(im: Image) -> void:
	var src := im.duplicate()
	for y in N:
		for x in N:
			if key(src.get_pixel(x, y)) != "342e3e":
				continue
			for k in [1, 2]:
				if y - k < 0:
					continue
				var up := key(src.get_pixel(x, y - k))
				if up == "241f2c":
					im.set_pixel(x, y, Color.html("29232f"))
					break
				if up == "e3a83e" and k <= 2:
					im.set_pixel(x, y, Color.html("524a60"))
					break
				if up != "342e3e":
					break


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var base := img(args[0] if args.size() > 0 else HAIR)
	var head := img(HEAD)
	var doc: Dictionary = R.read(ProjectSettings.globalize_path(ASE))
	var layers: Array = doc["layers"]
	var li := layers.find("Cabelo")
	var cels: Dictionary = doc["cels"]
	var empty := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var ed0: Image = cels.get("0:%d" % li, empty)
	# edição = onde o frame 0 do .aseprite difere da base
	var edits := {}
	for y in N:
		for x in N:
			if key(ed0.get_pixel(x, y)) != key(base.get_pixel(x, y)):
				edits[Vector2i(x, y)] = ed0.get_pixel(x, y)
	print("px editados no frame 0: ", edits.size())
	var out := Image.create(N * FRAMES, N, false, Image.FORMAT_RGBA8)
	var total_d := 0
	for f in FRAMES:
		var fr: Image = (cels.get("%d:%d" % [f, li], empty) as Image).duplicate()
		if f > 0:
			var off := head_offset(head, f)
			for p in edits:
				var q: Vector2i = p + off
				if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N:
					fr.set_pixel(q.x, q.y, edits[p])
		# A moldura do retrato (border.png) cobre a linha 0: o que cair lá desce
		# pra linha 1 (mantém o contorno de cima da copa visível em todo frame).
		for x in N:
			var c0 := fr.get_pixel(x, 0)
			if c0.a > 0:
				fr.set_pixel(x, 1, c0)
				fr.set_pixel(x, 0, Color(0, 0, 0, 0))
		shade_brim(fr)
		total_d += dither(fr)
		out.blit_rect(fr, Rect2i(0, 0, N, N), Vector2i(f * N, 0))
		cels["%d:%d" % [f, li]] = fr
	print("px de dithering: ", total_d)
	var err := out.save_png(ProjectSettings.globalize_path(HAIR))
	var frames: Array = []
	for f in FRAMES:
		var row: Array = []
		for l in layers.size():
			var c: Variant = cels.get("%d:%d" % [f, l])
			row.append(null if c == null or (c as Image).is_invisible() else c)
		frames.append(row)
	var err2 := W.write(ProjectSettings.globalize_path(ASE), N, N, layers, frames, [])
	print("png: ", error_string(err), "  aseprite: ", error_string(err2))
	quit(0 if err == OK and err2 == OK else 1)
