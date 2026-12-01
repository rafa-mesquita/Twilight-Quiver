extends SceneTree

# Desenha as estruturas novas no estilo da Torre de Flechas e exporta PNG (o que
# o jogo usa) + .aseprite (camadas Base/Corpo/Detalhe/Brilho pro Rafa retocar).
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/desenhar_estruturas.gd"

const AsepriteWriter = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const OUT_DIR := "res://assets/estruturas/"
const REVIEW := "res://_dev/ferramentas-estruturas/revisao_estruturas.png"
const W := 64
const H := 75
const LAYERS := ["Base", "Corpo", "Detalhe", "Brilho"]

# Paleta da Torre de Flechas (frame 0) + um destaque por estrutura.
const C := {
	"outline": "1f0b08", "wood_dark": "28120e", "wood": "3e1d17", "wood_light": "4b1f17", "wood_tip": "613d36", "wood_pale": "8a5a45",
	"stone_dark": "4b3f54", "stone_shadow": "594a65", "stone": "72657c", "stone_mid": "7c7284", "stone_light": "92879a",
	"purple_dark": "1e0c35", "purple": "2f164f", "purple_mid": "45246e", "purple_light": "9073b4",
	"gold_dark": "8c7a45", "gold": "c1b16f", "gold_light": "e6c35a",
	"yellow": "fbdd82", "yellow_hot": "fff4c2", "white": "ffffff",
	"ice_dark": "1b316c", "ice_deep": "2e6aa8", "ice": "5fc8e6", "ice_light": "c8f4ff",
	"thorn_dark": "1f3a24", "thorn": "3e6b3a", "thorn_light": "5f8f4a",
	"rose_dark": "7a2346", "rose": "c2476e", "rose_light": "e87a9a",
	"water_dark": "1d4f8a", "water": "3f8fd6", "water_light": "a6dcff",
	"mask": "ffffff",
}
# Tons de pedra do mais escuro pro mais claro (luz vem da direita).
const STONE := ["stone_dark", "stone_shadow", "stone", "stone_mid", "stone_light"]

var _tower_base: Image  # pedra da base da Torre de Flechas (y >= 54), reaproveitada


func _initialize() -> void:
	var tower := Image.load_from_file(ProjectSettings.globalize_path("res://assets/estruturas/torre de flechas.png"))
	tower.convert(Image.FORMAT_RGBA8)
	_tower_base = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_tower_base.blit_rect(tower, Rect2i(0, 54, W, H - 54), Vector2i(0, 54))
	var all := {
		"obelisco de raio": [_draw_obelisk, "quebrado"],
		"barricada de espinhos": [_draw_barricade, "quebrada"],
		"estandarte de guerra": [_draw_banner, "quebrado"],
		"torre glacial": [_draw_frost_tower, "quebrada"],
		"fonte de cura": [_draw_fountain, "quebrada"],
	}
	var review_rows: Array[Image] = []
	for name in all:
		var frames: Array = []  # frames[f] = [Base, Corpo, Detalhe, Brilho]
		for f in 4:
			var layers: Array = []
			for l in LAYERS.size():
				layers.append(Image.create(W, H, false, Image.FORMAT_RGBA8))
			(all[name][0] as Callable).call(layers, f)
			frames.append(layers)
		_export(name, String(all[name][1]), frames)
		review_rows.append(_flatten_row(frames))
	_export_crystal()
	_export_review(review_rows)
	print("arte gerada")
	quit()


# ---------- Primitivas ----------

func col(key: String) -> Color:
	return Color.html(C[key])

func px(im: Image, x: int, y: int, key: String) -> void:
	if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
		im.set_pixel(x, y, col(key))

func clear(im: Image, x: int, y: int) -> void:
	if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
		im.set_pixel(x, y, Color(0, 0, 0, 0))

func is_on(im: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height() and im.get_pixel(x, y).a > 0.0

func rect(im: Image, x: int, y: int, w: int, h: int, key: String) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			px(im, xx, yy, key)

func ellipse(im: Image, cx: int, cy: int, rx: int, ry: int, key: String) -> void:
	for yy in range(cy - ry, cy + ry + 1):
		for xx in range(cx - rx, cx + rx + 1):
			# +0.5 no raio: borda arredondada sem "bico" de 1px nas pontas.
			var dx := float(xx - cx) / (rx + 0.5)
			var dy := float(yy - cy) / (ry + 0.5)
			if dx * dx + dy * dy <= 1.0:
				px(im, xx, yy, key)

# Só a borda de uma elipse (anel de 1px).
func ring(im: Image, cx: int, cy: int, rx: int, ry: int, key: String) -> void:
	var tmp := part()
	ellipse(tmp, cx, cy, rx, ry, "mask")
	for yy in range(cy - ry, cy + ry + 1):
		for xx in range(cx - rx, cx + rx + 1):
			if not is_on(tmp, xx, yy):
				continue
			if not (is_on(tmp, xx + 1, yy) and is_on(tmp, xx - 1, yy) and is_on(tmp, xx, yy + 1) and is_on(tmp, xx, yy - 1)):
				px(im, xx, yy, key)

func line(im: Image, x0: int, y0: int, x1: int, y1: int, key: String) -> void:
	var n: int = maxi(absi(x1 - x0), absi(y1 - y0))
	for i in n + 1:
		var t := float(i) / maxf(n, 1)
		px(im, roundi(lerpf(x0, x1, t)), roundi(lerpf(y0, y1, t)), key)

# Polígono preenchido; vértices em coordenadas de canto de pixel.
func poly(im: Image, pts: Array, key: String) -> void:
	var pv := PackedVector2Array()
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for p in pts:
		var v := Vector2(p)
		pv.append(v)
		mn = mn.min(v)
		mx = mx.max(v)
	for y in range(floori(mn.y), ceili(mx.y) + 1):
		for x in range(floori(mn.x), ceili(mx.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pv):
				px(im, x, y, key)

func part() -> Image:
	return Image.create(W, H, false, Image.FORMAT_RGBA8)

# Quanto o contorno escurece a cor vizinha (subtom).
const OUTLINE_DARKEN := 0.38

# Contorno de 1px em volta dos pixels opacos da camada. Estilo do jogo: nada de
# traço escuro uniforme — com key "outline" o contorno é um SUBTOM da cor da peça
# (a cor vizinha escurecida). Outra key = contorno de cor fixa (ex: brilho da lua).
func outline(im: Image, key := "outline") -> void:
	var src := im.duplicate() as Image
	for y in H:
		for x in W:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H and src.get_pixel(q.x, q.y).a > 0.0:
					if key == "outline":
						var c := src.get_pixel(q.x, q.y).darkened(OUTLINE_DARKEN)
						c.a = 1.0
						im.set_pixel(x, y, c)
					else:
						im.set_pixel(x, y, col(key))
					break

# Contorna (opcional) a peça e aplica na camada.
func put(layer: Image, p: Image, line_key := "outline") -> void:
	if line_key != "":
		outline(p, line_key)
	layer.blend_rect(p, Rect2i(0, 0, W, H), Vector2i.ZERO)

func hsh(a: int, b: int, c: int) -> int:
	return absi((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) % 997

# Faixa horizontal de cada linha da peça: [x0, x1] ou [-1, -1].
func span(im: Image, y: int) -> Vector2i:
	var x0 := -1
	var x1 := -1
	for x in W:
		if im.get_pixel(x, y).a > 0.0:
			if x0 < 0:
				x0 = x
			x1 = x
	return Vector2i(x0, x1)

# Recolore os pixels opacos com uma rampa da esquerda (escuro) pra direita (claro).
func ramp(im: Image, keys: Array, y_from := 0, y_to := H - 1) -> void:
	for y in range(y_from, y_to + 1):
		var s := span(im, y)
		if s.x < 0:
			continue
		for x in range(s.x, s.y + 1):
			if im.get_pixel(x, y).a == 0.0:
				continue
			var f := (float(x - s.x) + 0.5) / float(s.y - s.x + 1)
			px(im, x, y, keys[clampi(int(f * keys.size()), 0, keys.size() - 1)])

# Recolore os pixels opacos com textura de blocos de pedra (luz da direita).
func stone(im: Image, bw := 6, bh := 4, seed := 0, shade := true) -> void:
	var src := im.duplicate() as Image
	for y in H:
		var s := span(src, y)
		if s.x < 0:
			continue
		var row := floori(float(y + seed) / bh)
		var ry := posmod(y + seed, bh)
		# Juntas verticais com largura variando por bloco (menos "grade").
		var joints := {}
		var jx := s.x - posmod(row * 5 + seed * 3, bw)
		var k := 0
		while jx <= s.y:
			joints[jx] = k
			jx += bw - 1 + hsh(row, k, seed) % 3
			k += 1
		var bx := 0
		for x in range(s.x, s.y + 1):
			if joints.has(x):
				bx = joints[x]
			if src.get_pixel(x, y).a == 0.0:
				continue
			var rx := 0 if joints.has(x) else 2
			if joints.has(x - 1):
				rx = 1
			var t := 2
			if hsh(bx, row, seed) % 4 == 0:
				t = 3
			if ry == bh - 1 or rx == 0:
				t = 1
			elif ry == 0 and rx > 1:
				t += 1
			if shade:
				var fr := (float(x - s.x) + 0.5) / float(s.y - s.x + 1)
				if fr < 0.18:
					t -= 1
				elif fr > 0.8:
					t += 1
			if not is_on(src, x, y + 1):
				t = mini(t, 1)
			px(im, x, y, STONE[clampi(t, 0, 4)])

# Losango pequeno (caco de cristal/pedra no chão).
func shard(im: Image, cx: int, cy: int, hw: int, hh: int, dark: String, light: String) -> void:
	poly(im, [Vector2(cx - hw, cy + 0.5), Vector2(cx + 0.5, cy - hh), Vector2(cx + hw + 1, cy + 0.5), Vector2(cx + 0.5, cy + hh + 1)], dark)
	for y in range(cy - hh, cy + 1):
		for x in range(cx + 1, cx + hw + 1):
			if is_on(im, x, y):
				px(im, x, y, light)

# Faísca de raio: zigue-zague de 3 pixels.
func spark(im: Image, x: int, y: int, key: String, flip := false) -> void:
	var d := -1 if flip else 1
	px(im, x, y, key)
	px(im, x + d, y + 1, key)
	px(im, x, y + 2, key)
	px(im, x + d, y + 3, key)


# ---------- Receitas ----------
# Cada função recebe layers = [Base, Corpo, Detalhe, Brilho] e o frame f
# (0-2 idle, 3 quebrada).

func _draw_obelisk(layers: Array, f: int) -> void:
	var broken := f == 3
	# Base: pedestal de dois degraus.
	var low := part()
	rect(low, 16, 66, 32, 9, "mask")
	stone(low, 7, 4, 1)
	for x in range(16, 48):
		px(low, x, 66, "stone_light" if x > 40 else "stone_mid")
		px(low, x, 67, "stone_mid" if x > 40 else "stone")
	put(layers[0], low)
	var up := part()
	rect(up, 21, 58, 22, 8, "mask")
	stone(up, 6, 4, 3)
	for x in range(21, 43):
		px(up, x, 58, "stone_light" if x > 36 else "stone_mid")
		px(up, x, 59, "stone_mid" if x > 36 else "stone")
	put(layers[0], up)
	if broken:
		# Rachadura no pedestal.
		line(layers[0], 38, 60, 36, 63, "stone_dark")
		line(layers[0], 36, 63, 37, 65, "stone_dark")

	# Corpo: pilar afunilando + pirâmide no topo.
	var shaft := part()
	if broken:
		poly(shaft, [Vector2(25, 60), Vector2(26.4, 45), Vector2(28, 47), Vector2(30, 43), Vector2(32, 46),
			Vector2(34, 42), Vector2(36, 45), Vector2(37.6, 44), Vector2(39, 60)], "mask")
	else:
		poly(shaft, [Vector2(25, 60), Vector2(28, 21), Vector2(36, 21), Vector2(39, 60)], "mask")
	ramp(shaft, ["stone_shadow", "stone", "stone", "stone", "stone_mid", "stone_light"])
	# Juntas dos blocos: sulco escuro + aresta clara embaixo, cantos lascados.
	for jy in [33, 47]:
		var s := span(shaft, jy)
		if s.x >= 0 and (not broken or jy > 47):
			for x in range(s.x, s.y + 1):
				px(shaft, x, jy, "stone_shadow" if x < s.y - 1 else "stone")
				px(shaft, x, jy + 1, "stone_mid" if x > s.x + 1 else "stone")
			clear(shaft, s.x, jy)
			clear(shaft, s.y, jy)
	# Desgaste: alguns pixels de pedra mais escura/clara.
	for q in [[27, 52, "stone_shadow"], [36, 40, "stone_light"], [29, 27, "stone_shadow"], [35, 55, "stone_mid"], [28, 43, "stone_shadow"]]:
		if is_on(shaft, q[0], q[1]):
			px(shaft, q[0], q[1], q[2])
	if not broken:
		poly(shaft, [Vector2(28, 21), Vector2(32, 12), Vector2(36, 21)], "stone_mid")
		for y in range(12, 21):
			for x in range(32, 37):
				if is_on(shaft, x, y) and y < 21:
					px(shaft, x, y, "stone_light")
	put(layers[1], shaft)

	# Detalhe: anel de ouro, runa de raio entalhada, cristal flutuante.
	var det := part()
	if not broken:
		for x in range(28, 37):
			px(det, x, 21, "gold_dark" if x < 31 else ("gold" if x < 35 else "gold_light"))
			px(det, x, 22, "gold_dark" if x < 33 else "gold")
	put(layers[2], det, "")
	var rune := part()
	var bolt := [Vector2(33, 26), Vector2(29, 38), Vector2(32, 38), Vector2(31, 49), Vector2(36, 35), Vector2(33, 35), Vector2(35.5, 26)]
	if broken:
		bolt = [Vector2(31, 48), Vector2(29, 52), Vector2(30, 53), Vector2(33, 47)]
	poly(rune, bolt, "mask")
	var rune_key := "gold_dark" if broken else ("yellow_hot" if f == 1 else "yellow")
	ramp(rune, [rune_key])
	if not broken:
		# Sombra do entalhe à esquerda de cada linha.
		for y in range(26, 52):
			var s := span(rune, y)
			if s.x >= 0:
				px(rune, s.x, y, "gold")
	put(layers[2], rune, "")
	if broken:
		# Cacos do cristal apagados no chão + bloco do topo caído.
		var chunk := part()
		poly(chunk, [Vector2(8, 68), Vector2(18, 64), Vector2(20.5, 68.5), Vector2(10, 73)], "mask")
		ramp(chunk, ["stone_shadow", "stone", "stone_mid", "stone_light"])
		poly(chunk, [Vector2(8, 68), Vector2(10, 73), Vector2(2, 72)], "stone_mid")
		line(chunk, 3, 72, 9, 72, "stone_shadow")
		line(chunk, 8, 68, 9, 72, "gold_dark")
		for x in range(9, 18):
			var s_y := 0
			for y in range(62, 75):
				if is_on(chunk, x, y):
					s_y = y
					break
			if s_y > 0:
				px(chunk, x, s_y, "stone_light")
		put(layers[1], chunk)
		var shards := part()
		shard(shards, 46, 70, 1, 2, "gold_dark", "gold")
		shard(shards, 51, 72, 1, 1, "gold_dark", "gold")
		shard(shards, 42, 73, 1, 1, "gold_dark", "gold")
		shard(shards, 24, 72, 1, 1, "gold_dark", "gold")
		put(layers[2], shards)
		return
	var cy := 6 if f != 1 else 5
	var cr := part()
	poly(cr, [Vector2(32, cy - 5), Vector2(36.5, cy + 0.5), Vector2(32, cy + 6), Vector2(27.5, cy + 0.5)], "mask")
	ramp(cr, ["gold", "yellow", "yellow", "yellow_hot"])
	for y in range(cy - 5, cy + 7):
		if is_on(cr, 31, y):
			px(cr, 31, y, "gold")
	put(layers[2], cr)

	# Brilho: faíscas mudando de posição; f1 com o cristal carregado.
	var gl: Image = layers[3]
	match f:
		0:
			spark(gl, 25, 3, "yellow")
			spark(gl, 39, 7, "yellow", true)
		1:
			px(gl, 33, cy - 2, "white")
			px(gl, 33, cy - 1, "white")
			spark(gl, 24, 6, "yellow_hot")
			spark(gl, 40, 1, "yellow_hot", true)
			spark(gl, 38, 10, "yellow", true)
			px(gl, 30, 12, "yellow_hot")
			px(gl, 34, 12, "yellow_hot")
			# Runa carregada: halo dourado em volta do raio.
			for y in range(25, 52):
				var s := span(rune, y)
				if s.x >= 0:
					px(gl, s.x - 1, y, "gold")
					px(gl, s.y + 1, y, "gold")
		2:
			spark(gl, 39, 2, "yellow", true)
			spark(gl, 26, 8, "yellow")
	if f != 1:
		px(gl, 32, 11, "yellow")


func _draw_barricade(layers: Array, f: int) -> void:
	var broken := f == 3
	# Corpo: estacas pontudas (luz da direita, ponta afiada mais clara).
	var tops := [56, 52, 54, 50, 51, 53, 52, 55]
	var btops := [66, 62, -1, 65, 68, 63, -1, 67]
	var stakes := part()
	for i in 8:
		var x := 9 + 6 * i
		var top: int = btops[i] if broken else tops[i]
		if top < 0:
			continue
		for y in range(top, 74):
			var d := y - top
			for c in 5:
				if not broken and ((d == 0 and c != 2) or (d == 1 and (c == 0 or c == 4))):
					continue
				if broken and d == 0 and posmod(c + i, 2) == 1:
					continue
				var k: String = ["wood_dark", "wood", "wood_light", "wood_tip", "wood"][c]
				if d <= 2 and c >= 2:
					k = "wood_pale" if (d == 0 or c == 3) else "wood_tip"
				elif c == 1 and posmod(y * 7 + i * 3, 11) == 0:
					k = "wood_dark"
				px(stakes, x + c, y, k)
	if broken:
		# Estaca caída no chão, ponta afiada pra esquerda.
		poly(stakes, [Vector2(20, 70), Vector2(35, 67), Vector2(36, 70), Vector2(21, 73)], "wood")
		line(stakes, 21, 70, 35, 67, "wood_tip")
		poly(stakes, [Vector2(20, 70), Vector2(21, 73), Vector2(16, 72.5)], "wood_pale")
	put(layers[1], stakes)
	# Travessa na frente das estacas (caída em dois pedaços, se quebrada).
	var beam := part()
	if broken:
		poly(beam, [Vector2(5, 63), Vector2(27, 66), Vector2(27, 69), Vector2(5, 66)], "mask")
		poly(beam, [Vector2(39, 71), Vector2(59, 70), Vector2(59, 73), Vector2(39, 74)], "mask")
	else:
		rect(beam, 6, 59, 52, 3, "mask")
	for y in range(56, 75):
		var s := span(beam, y)
		if s.x < 0:
			continue
		for x in range(s.x, s.y + 1):
			if is_on(beam, x, y):
				var k := "wood"
				if not is_on(beam, x, y - 1):
					k = "wood_tip"
				elif not is_on(beam, x, y + 1):
					k = "wood_dark"
				px(beam, x, y, k)
	if not broken:
		for y in range(59, 62):
			px(beam, 6, y, "wood_light")
			px(beam, 57, y, "wood_pale")
	put(layers[1], beam)

	# Detalhe: uma vinha espinhenta enrolada + gavinhas subindo + rosas.
	var vine := part()
	var vy := func(x: int) -> int: return 66 + roundi(3.0 * sin(x * 0.3 + 0.6)) + (3 if broken else 0)
	for x in range(6, 58):
		if broken and ((x > 17 and x < 38) or x > 53):
			continue
		var ya: int = vy.call(x)
		px(vine, x, ya, "thorn")
		px(vine, x, ya + 1, "thorn_dark")
		if posmod(x, 5) == 0:
			px(vine, x, ya - 1, "thorn_light")
		elif posmod(x, 5) == 3:
			px(vine, x, ya + 2, "thorn")
	if not broken:
		# Gavinhas subindo por duas estacas.
		for v in [[16, 55, 0], [40, 53, 2]]:
			for y in range(v[1], vy.call(v[0])):
				var xx: int = v[0] + (1 if posmod(y + v[2], 4) < 2 else 0)
				px(vine, xx, y, "thorn")
			px(vine, v[0] + 1, v[1] - 1, "thorn_light")
		# Folhas.
		for lx in [11, 27, 44, 53]:
			var ly: int = vy.call(lx) - 2
			px(vine, lx, ly, "thorn_light")
			px(vine, lx + 1, ly, "thorn")
			px(vine, lx + 1, ly - 1, "thorn_light")
		# Gavinhas nas pontas (a ponta balança 1px por frame).
		line(vine, 6, vy.call(6), 4, vy.call(6) - 3, "thorn")
		var tl: Array = [[3, 63], [4, 62], [5, 62]][f]
		px(vine, tl[0], tl[1], "thorn_light")
		line(vine, 57, vy.call(57), 59, vy.call(57) - 2, "thorn")
		var tr: Array = [[60, 59], [60, 58], [59, 58]][f]
		px(vine, tr[0], tr[1], "thorn_light")
	put(layers[2], vine)
	var roses := part()
	var spots := []
	if broken:
		spots = [[12, 68], [44, 70]]
	else:
		for rx in [14, 32, 49]:
			spots.append([rx - 1, vy.call(rx) - 3])
	for r in spots:
		rose(roses, r[0], r[1], broken)
	put(layers[2], roses)

	# Brilho: rosas abrem (miolo claro) e uma pétala cai.
	var gl: Image = layers[3]
	if broken:
		px(gl, 30, 73, "rose_dark")
		px(gl, 24, 66, "rose")
		px(gl, 53, 73, "rose_dark")
		return
	if f == 1:
		for r in spots:
			px(gl, r[0] + 1, r[1] + 1, "rose_light")
	var petal: Array = [[35, 66], [36, 68], [35, 71]][f]
	px(gl, petal[0], petal[1], "rose")


# Rosa 4x4 (luz da direita); murcha = tons escuros.
func rose(im: Image, x: int, y: int, wilted := false) -> void:
	var g := [["", "rose", "rose_light", ""], ["rose_dark", "rose", "rose", "rose_light"],
		["rose_dark", "rose_dark", "rose", "rose"], ["", "rose_dark", "rose_dark", ""]]
	for r in 4:
		for c in 4:
			var k: String = g[r][c]
			if k == "":
				continue
			if wilted:
				k = "rose" if k == "rose_light" else "rose_dark"
			px(im, x + c, y + r, k)


func _draw_banner(layers: Array, f: int) -> void:
	var broken := f == 3
	# Base: pedestal de pedra em dois blocos.
	var low := part()
	rect(low, 23, 68, 19, 7, "mask")
	stone(low, 6, 4, 2)
	for x in range(23, 42):
		px(low, x, 68, "stone_light" if x > 36 else "stone_mid")
		px(low, x, 69, "stone_mid" if x > 36 else "stone")
	put(layers[0], low)
	var up := part()
	rect(up, 26, 62, 13, 6, "mask")
	stone(up, 5, 3, 1)
	for x in range(26, 39):
		px(up, x, 62, "stone_light" if x > 34 else "stone_mid")
	put(layers[0], up)

	# Corpo: mastro, travessa e ponta de lança.
	var pole := part()
	var pole_top := 47 if broken else 6
	for y in range(pole_top, 63):
		px(pole, 31, y, "wood")
		px(pole, 32, y, "wood_light")
	if broken:
		clear(pole, 31, 47)
		px(pole, 31, 48, "wood_tip")
		px(pole, 32, 46, "wood_tip")
	else:
		rect(pole, 21, 10, 23, 1, "wood_light")
		rect(pole, 21, 11, 23, 1, "wood")
		for kx in [19, 44]:
			rect(pole, kx, 10, 2, 2, "gold")
			px(pole, kx + 1, 10, "gold_light")
	put(layers[1], pole)
	if not broken:
		var tip := part()
		poly(tip, [Vector2(31, 0), Vector2(33, 0), Vector2(34.5, 3), Vector2(33, 5), Vector2(31, 5), Vector2(29.5, 3)], "mask")
		ramp(tip, ["gold_dark", "gold", "gold_light"])
		rect(tip, 30, 5, 4, 1, "gold_dark")
		put(layers[1], tip)

	# Detalhe: pano roxo com rabo de andorinha, barra e emblema dourados.
	var cloth := part()
	if broken:
		poly(cloth, [Vector2(33, 67), Vector2(41, 63), Vector2(47, 65), Vector2(52, 62), Vector2(58, 66),
			Vector2(60, 71), Vector2(54, 74), Vector2(47, 72), Vector2(42, 74), Vector2(35, 73)], "mask")
		for y in range(60, 75):
			var s := span(cloth, y)
			for x in range(maxi(s.x, 0), s.y + 1):
				if not is_on(cloth, x, y):
					continue
				var band := posmod(x + y / 2, 6)
				px(cloth, x, y, "purple_dark" if band == 0 else ("purple_mid" if band >= 3 and band <= 4 else "purple"))
		# Barra dourada e meio emblema amassado.
		for x in range(36, 46):
			if is_on(cloth, x, 72 - (x - 36) / 3):
				px(cloth, x, 72 - (x - 36) / 3, "gold_dark")
		ellipse(cloth, 51, 68, 2, 2, "gold")
		px(cloth, 52, 67, "gold_light")
		px(cloth, 50, 69, "gold_dark")
		put(layers[2], cloth)
		# Pedaço de cima do mastro caído, com a ponta de lança.
		var fallen := part()
		line(fallen, 5, 70, 25, 65, "wood_light")
		line(fallen, 5, 71, 25, 66, "wood")
		rect(fallen, 2, 70, 3, 2, "gold")
		px(fallen, 3, 70, "gold_light")
		put(layers[1], fallen)
		return
	for y in range(12, 49):
		for x in range(22, 43):
			var bottom := 40 + roundi(absf(x - 32) * 0.7)
			if y > bottom:
				continue
			var band := posmod(x - 22, 7)
			var k := "purple"
			if band == 0:
				k = "purple_dark"
			elif band >= 4 and band <= 5:
				k = "purple_mid"
			if x >= 41:
				k = "purple_mid"
			if y <= 13:
				k = "gold" if x > 24 else "gold_dark"
				if y == 12 and x > 36:
					k = "gold_light"
			elif y == bottom:
				k = "gold_dark" if x < 32 else "gold"
			elif y == bottom - 1 and y > 38:
				k = "purple_dark"
			px(cloth, x, y, k)
	# Emblema: lua crescente dourada (crepúsculo) + estrela, contorno lilás.
	var moon := part()
	ellipse(moon, 31, 26, 5, 5, "mask")
	var cut := part()
	ellipse(cut, 34, 24, 4, 4, "mask")
	for y in range(19, 33):
		for x in range(24, 40):
			if is_on(moon, x, y) and is_on(cut, x, y):
				clear(moon, x, y)
	ramp(moon, ["gold_dark", "gold", "gold", "gold_light"])
	for y in range(19, 33):
		var s := span(moon, y)
		if s.x >= 0:
			px(moon, s.x, y, "gold_light" if y < 25 else "gold")
	outline(moon, "purple_light")
	cloth.blend_rect(moon, Rect2i(0, 0, W, H), Vector2i.ZERO)
	px(cloth, 36, 24, "gold_light")
	# Ondulação: desloca cada linha por um seno que cresce pra baixo.
	var waved := part()
	for y in H:
		var amp := clampf(float(y - 15) / 28.0, 0.0, 1.0) * 1.7
		var dx := roundi(amp * sin(y * 0.28 - f * TAU / 3.0))
		for x in W:
			var c := cloth.get_pixel(x, y)
			if c.a > 0.0 and x + dx >= 0 and x + dx < W:
				waved.set_pixel(x + dx, y, c)
	put(layers[2], waved)
	# Brilho: reflexo no emblema acompanha a onda.
	var gl: Image = layers[3]
	var gdx := roundi(1.7 * clampf(float(24 - 15) / 28.0, 0.0, 1.0) * sin(24 * 0.28 - f * TAU / 3.0))
	px(gl, 36 + gdx, 24, "white" if f == 1 else "yellow")
	if f == 1:
		for q in [[35, 24], [37, 24], [36, 23], [36, 25]]:
			px(gl, q[0] + gdx, q[1], "gold_light")


func _draw_frost_tower(layers: Array, f: int) -> void:
	var broken := f == 3
	# Base: pedra (com porta) da Torre de Flechas.
	var base := part()
	base.blit_rect(_tower_base, Rect2i(0, 0, W, H), Vector2i.ZERO)
	if broken:
		for q in [[11, 73], [12, 73], [53, 73], [52, 72]]:
			px(base, q[0], q[1], "stone_light")
	put(layers[0], base, "")

	# Corpo: torre de pedra com ameias.
	var body := part()
	var body_top := 38 if broken else 31
	rect(body, 19, body_top, 26, 58 - body_top, "mask")
	if broken:
		# Quebra inclinada e irregular (mais alta à esquerda).
		for x in range(19, 45):
			var cut: int = roundi((x - 19) * 0.42) + [0, 2, 1, 0, 3, 1, 2, 0][posmod(x, 8)]
			for y in range(body_top, body_top + cut):
				clear(body, x, y)
	stone(body, 6, 4, 2)
	if broken:
		for x in range(19, 45):
			var s_y := -1
			for y in range(body_top, 58):
				if is_on(body, x, y):
					s_y = y
					break
			if s_y >= 0:
				px(body, x, s_y, "stone_light" if x > 30 else "stone_mid")
	put(layers[1], body)
	if broken:
		var rubble := part()
		shard(rubble, 10, 72, 2, 1, "stone", "stone_light")
		shard(rubble, 56, 72, 2, 1, "stone_shadow", "stone_mid")
		shard(rubble, 47, 69, 1, 1, "stone", "stone_light")
		put(layers[1], rubble)
	if not broken:
		var ledge := part()
		rect(ledge, 17, 26, 30, 5, "mask")
		rect(ledge, 17, 21, 5, 5, "mask")
		rect(ledge, 42, 21, 5, 5, "mask")
		stone(ledge, 5, 5, 4)
		for x in range(17, 47):
			px(ledge, x, 26, "stone_light" if x > 38 else "stone_mid")
			px(ledge, x, 27, "stone_mid" if x > 38 else "stone")
		for x in range(17, 22):
			px(ledge, x, 21, "stone_mid")
		for x in range(42, 47):
			px(ledge, x, 21, "stone_light")
		put(layers[1], ledge)

	# Detalhe: seteira com brilho de gelo, geada, pingentes e o cristal.
	var det := part()
	if not broken:
		rect(det, 31, 37, 2, 9, "ice_dark")
		rect(det, 31, 39, 2, 4, "ice_deep")
		px(det, 32, 40, "ice")
		px(det, 32, 41, "ice")
		# Neve no topo das ameias.
		for x in range(17, 22):
			px(det, x, 20, "ice_light")
		for x in range(42, 47):
			px(det, x, 20, "ice_light")
		px(det, 21, 21, "ice_light")
		px(det, 42, 21, "ice_light")
		# Pingentes de gelo embaixo da borda.
		for ic in [[20, 2], [24, 3], [39, 2], [43, 3]]:
			for i in ic[1]:
				px(det, ic[0], 31 + i, "ice_light" if i == 0 else "ice")
		# Geada subindo pelos cantos da torre.
		for q in [[19, 31, "ice_light"], [19, 32, "ice"], [20, 31, "ice"], [19, 34, "ice"], [44, 31, "ice_light"],
				[44, 32, "ice_light"], [43, 31, "ice"], [44, 34, "ice"], [19, 50, "ice"], [44, 47, "ice"]]:
			px(det, q[0], q[1], q[2])
	put(layers[2], det, "")
	var crystals := part()
	if broken:
		var stump := part()
		poly(stump, [Vector2(26, 47), Vector2(27, 41), Vector2(29, 43), Vector2(31, 37), Vector2(33, 42),
			Vector2(35, 39), Vector2(37, 47)], "mask")
		ramp(stump, ["ice_dark", "ice_deep", "ice_deep", "ice", "ice_light"])
		put(layers[2], stump)
		var shards := part()
		shard(shards, 14, 70, 1, 3, "ice_deep", "ice")
		shard(shards, 20, 73, 1, 1, "ice_deep", "ice_light")
		shard(shards, 44, 72, 2, 2, "ice_deep", "ice")
		shard(shards, 51, 69, 1, 2, "ice_deep", "ice_light")
		shard(shards, 38, 73, 1, 1, "ice_deep", "ice")
		put(layers[2], shards)
		return
	var side := part()
	poly(side, [Vector2(17, 12), Vector2(24, 18), Vector2(25, 29), Vector2(20, 29), Vector2(16, 20)], "mask")
	poly(side, [Vector2(47, 14), Vector2(48, 21), Vector2(45, 29), Vector2(40, 29), Vector2(40, 19)], "mask")
	ramp(side, ["ice_dark", "ice_deep", "ice_deep", "ice", "ice_light"])
	put(layers[2], side)
	poly(crystals, [Vector2(32, 1), Vector2(39, 9), Vector2(39, 28), Vector2(32, 31), Vector2(25, 28), Vector2(25, 9)], "mask")
	ramp(crystals, ["ice_dark", "ice_deep", "ice_deep", "ice", "ice", "ice", "ice_light", "ice_light"])
	# Aresta entre as facetas da esquerda e do meio.
	for y in range(3, 30):
		if is_on(crystals, 31, y):
			px(crystals, 31, y, "ice_deep" if y > 8 else "ice")
	put(layers[2], crystals)

	# Brilho: ponto de luz correndo pela faceta + estrela + flocos.
	var gl: Image = layers[3]
	var gy: int = [8, 15, 22][f]
	px(gl, 36, gy, "white")
	px(gl, 36, gy + 1, "white")
	px(gl, 37, gy + 1, "ice_light")
	if f == 1:
		for q in [[40, 3], [39, 4], [40, 4], [41, 4], [40, 5]]:
			px(gl, q[0], q[1], "white")
	var flakes := [[[21, 8], [44, 9], [14, 24]], [[21, 9], [44, 10], [14, 25]], [[22, 10], [43, 11], [15, 26]]]
	for q in flakes[f]:
		px(gl, q[0], q[1], "ice_light")


func _draw_fountain(layers: Array, f: int) -> void:
	var broken := f == 3
	# Base: bacia de pedra (parede da frente + borda vista de cima).
	var basin := part()
	ellipse(basin, 32, 63, 22, 7, "mask")
	ellipse(basin, 32, 67, 22, 7, "mask")
	rect(basin, 10, 63, 45, 5, "mask")
	if broken:
		poly(basin, [Vector2(44, 67), Vector2(50, 63), Vector2(56, 66), Vector2(56, 75), Vector2(47, 75)], "mask")
		for y in range(60, 75):
			for x in range(44, 57):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), PackedVector2Array([Vector2(45, 68), Vector2(50, 64.5), Vector2(57, 66), Vector2(57, 75), Vector2(48, 75)])):
					clear(basin, x, y)
	stone(basin, 7, 4, 5)
	var rim := part()
	ellipse(rim, 32, 63, 22, 7, "mask")
	for y in range(56, 71):
		for x in range(9, 56):
			if not is_on(rim, x, y) or not is_on(basin, x, y):
				continue
			px(basin, x, y, "stone_light" if (x > 40 and y > 61) else ("stone_mid" if y > 59 or x > 36 else "stone"))
	ellipse(basin, 32, 63, 18, 5, "stone_shadow")
	for x in range(15, 50):
		if is_on(basin, x, 58):
			px(basin, x, 58, "stone_dark")
	if broken:
		ellipse(basin, 32, 64, 17, 4, "stone_dark")
		line(basin, 22, 64, 26, 66, "stone_shadow")
		line(basin, 36, 62, 40, 64, "stone_dark")
		line(basin, 40, 64, 43, 63, "stone_dark")
		line(basin, 23, 70, 25, 74, "stone_dark")
		line(basin, 25, 70, 23, 67, "stone_dark")
		px(basin, 30, 66, "water_dark")
		px(basin, 31, 66, "water_dark")
		px(basin, 32, 67, "water_dark")
	put(layers[0], basin)

	# Corpo: pilar central e tigela.
	var pillar := part()
	if broken:
		# Toco com quebra inclinada (mais alto à direita).
		rect(pillar, 29, 50, 7, 13, "mask")
		for x in range(29, 36):
			for y in range(50, 50 + [6, 5, 3, 4, 2, 0, 1][x - 29]):
				clear(pillar, x, y)
	else:
		rect(pillar, 29, 42, 7, 21, "mask")
	ramp(pillar, ["stone_shadow", "stone", "stone", "stone", "stone_mid", "stone_light", "stone_light"])
	for x in range(29, 36):
		if is_on(pillar, x, 52):
			px(pillar, x, 52, "stone_light" if x > 31 else "stone_mid")
			px(pillar, x, 53, "stone_shadow")
	put(layers[1], pillar)
	if broken:
		var bowl_f := part()
		ellipse(bowl_f, 13, 70, 7, 3, "mask")
		ramp(bowl_f, ["stone_shadow", "stone", "stone", "stone_mid", "stone_light"])
		ellipse(bowl_f, 11, 69, 4, 1, "stone_dark")
		put(layers[1], bowl_f)
		var rubble := part()
		shard(rubble, 52, 72, 2, 1, "stone", "stone_light")
		shard(rubble, 57, 73, 1, 1, "stone_shadow", "stone_mid")
		shard(rubble, 47, 73, 1, 1, "stone", "stone_light")
		shard(rubble, 25, 73, 1, 1, "stone", "stone_light")
		put(layers[1], rubble)
		return
	var bowl := part()
	ellipse(bowl, 32, 42, 10, 3, "mask")
	ellipse(bowl, 32, 43, 8, 4, "mask")
	ramp(bowl, ["stone_shadow", "stone", "stone", "stone", "stone_mid", "stone_light"])
	ring(bowl, 32, 42, 10, 3, "stone_light")
	for x in range(22, 33):
		if is_on(bowl, x, 42) and x < 26:
			px(bowl, x, 42, "stone_mid")
	put(layers[1], bowl)

	# Detalhe: água da bacia, da tigela, jato e filetes caindo.
	var water := part()
	ellipse(water, 32, 64, 17, 4, "water")
	for x in range(14, 51):
		for y in range(60, 63):
			if is_on(water, x, y) and not is_on(water, x, y - 1):
				px(water, x, y, "water_dark")
	ellipse(water, 32, 42, 8, 2, "water")
	for x in range(24, 41):
		if is_on(water, x, 40):
			px(water, x, 40, "water_dark")
	put(layers[2], water, "")
	var fx := part()
	# Ondinhas onde os filetes caem (abrem e fecham em contrafase).
	ring(fx, 22, 63, 2 + f, 1, "water_light")
	ring(fx, 42, 63, 4 - f, 1, "water_light")
	# Jato no centro da tigela, com gotas abrindo em guarda-chuva.
	var jet_top: int = [35, 34, 36][f]
	for y in range(jet_top, 41):
		px(fx, 32, y, "water_light")
	px(fx, 31, jet_top + 1, "water")
	px(fx, 33, jet_top + 1, "water")
	px(fx, 30, jet_top + 3 - (f % 2), "water_light")
	px(fx, 34, jet_top + 2 + (f % 2), "water_light")
	# Filetes caindo da tigela (tracejado desce 2px por frame).
	for sx in [22, 42]:
		for y in range(43, 62):
			var k := "water_light" if posmod(y - f * 2, 6) < 3 else "water"
			px(fx, sx, y, k)
	put(layers[2], fx, "")

	# Brilho: reflexo na água + um "+" de cura subindo.
	var gl: Image = layers[3]
	var glint: Array = [[27, 65], [37, 66], [30, 63]][f]
	px(gl, glint[0], glint[1], "white")
	px(gl, glint[0] + 1, glint[1], "water_light")
	var plus: Array = [[25, 33], [25, 30], [25, 27]][f]
	for q in [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]:
		px(gl, plus[0] + q[0], plus[1] + q[1], "white" if q == [0, 0] else "water_light")
	var dot: Array = [[39, 29], [39, 26], [39, 32]][f]
	px(gl, dot[0], dot[1], "water_light")


# ---------- Export ----------

func _flatten(layers: Array) -> Image:
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for l in layers:
		out.blend_rect(l, Rect2i(0, 0, W, H), Vector2i.ZERO)
	return out

func _flatten_row(frames: Array) -> Image:
	var row := Image.create(W * 4, H, false, Image.FORMAT_RGBA8)
	for f in 4:
		row.blit_rect(_flatten(frames[f]), Rect2i(0, 0, W, H), Vector2i(W * f, 0))
	return row

func _export(name: String, broken_word: String, frames: Array) -> void:
	var sheet := Image.create(W * 3, H, false, Image.FORMAT_RGBA8)
	for f in 3:
		sheet.blit_rect(_flatten(frames[f]), Rect2i(0, 0, W, H), Vector2i(W * f, 0))
	sheet.save_png(ProjectSettings.globalize_path(OUT_DIR + name + ".png"))
	_flatten(frames[3]).save_png(ProjectSettings.globalize_path(OUT_DIR + name + " " + broken_word + ".png"))
	var err := AsepriteWriter.write(ProjectSettings.globalize_path(OUT_DIR + name + ".aseprite"), W, H, LAYERS, frames,
		[{"name": "idle", "from": 0, "to": 2}, {"name": "quebrada", "from": 3, "to": 3}])
	print(name, " -> ", "OK" if err == OK else "ERRO %d" % err)

func _export_crystal() -> void:
	# Cristal de gelo 8x8: losango com contorno, facetas e brilho que pisca.
	var sheet := Image.create(16, 8, false, Image.FORMAT_RGBA8)
	for f in 2:
		var im := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		for y in 8:
			for x in 8:
				var d := absf(x - 3.5) + absf(y - 3.5)
				if d <= 3.0:
					var k := "ice"
					if x < 3 and y >= 3:
						k = "ice_deep"
					elif x >= 4 and y < 4:
						k = "ice_light"
					im.set_pixel(x, y, col(k))
				elif d <= 4.0:
					im.set_pixel(x, y, col("ice_dark"))
		im.set_pixel(4, 2, col("white") if f == 0 else col("ice_light"))
		im.set_pixel(5, 3, col("white") if f == 1 else col("ice_light"))
		sheet.blit_rect(im, Rect2i(0, 0, 8, 8), Vector2i(8 * f, 0))
	sheet.save_png(ProjectSettings.globalize_path(OUT_DIR + "cristal de gelo.png"))

func _export_review(rows: Array[Image]) -> void:
	# Folha 4x: Torre de Flechas (idle + quebrada) em cima, depois as 5 novas.
	var tower := Image.load_from_file(ProjectSettings.globalize_path("res://assets/estruturas/torre de flechas.png"))
	var tower_broken := Image.load_from_file(ProjectSettings.globalize_path("res://assets/estruturas/torre de flechas quebrada.png"))
	tower.convert(Image.FORMAT_RGBA8)
	tower_broken.convert(Image.FORMAT_RGBA8)
	var sheet := Image.create(W * 4, H * (rows.size() + 1), false, Image.FORMAT_RGBA8)
	sheet.fill(Color.html("1a1030"))
	sheet.blend_rect(tower, Rect2i(0, 0, W * 3, H), Vector2i.ZERO)
	sheet.blend_rect(tower_broken, Rect2i(0, 0, W, H), Vector2i(W * 3, 0))
	for i in rows.size():
		sheet.blend_rect(rows[i], Rect2i(0, 0, W * 4, H), Vector2i(0, H * (i + 1)))
	sheet.resize(sheet.get_width() * 4, sheet.get_height() * 4, Image.INTERPOLATE_NEAREST)
	sheet.save_png(ProjectSettings.globalize_path(REVIEW))
