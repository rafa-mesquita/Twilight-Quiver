extends SceneTree
# Gera assets/Hud/maps/runevault_teaser.png (286x179, exibida 2x) — teaser do
# Runevault (mapa 2, covil de pedra) enquanto a arte final nao existe — e o
# cadeado assets/Hud/maps/lock.png (12x13). Pixel art sem contorno escuro: cada
# bloco usa subtom claro em cima/esquerda e escuro embaixo/direita.
#   "$G" --headless --path . -s "$PWD/_dev/ferramentas-mapas/gen_runevault_teaser.gd"
const W := 286
const H := 179
var img: Image
var rng := RandomNumberGenerator.new()

func px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)

func rect(x0: int, y0: int, w: int, h: int, c: Color) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			px(x, y, c)

func stone_block(x0: int, y0: int, w: int, h: int, base: Color) -> void:
	var v: float = rng.randf_range(-0.03, 0.03)
	var c := Color(base.r + v, base.g + v, base.b + v)
	rect(x0, y0, w, h, c)
	# topo/esquerda: subtom claro; base/direita: subtom escuro (sem preto)
	for x in range(x0, x0 + w):
		px(x, y0, c.lightened(0.18))
		px(x, y0 + h - 1, c.darkened(0.35))
	for y in range(y0, y0 + h):
		px(x0, y, c.lightened(0.08))
		px(x0 + w - 1, y, c.darkened(0.3))
	# pintinhas de textura
	for i in int(w * h / 40):
		var sx := rng.randi_range(x0 + 1, x0 + w - 2)
		var sy := rng.randi_range(y0 + 1, y0 + h - 2)
		px(sx, sy, c.darkened(0.15) if rng.randf() < 0.6 else c.lightened(0.1))

const RUNES := [
	["..#..", ".###.", "#.#.#", "..#..", "..#..", ".#.#.", "#...#"],
	["#...#", "##.##", "#.#.#", "#...#", "#.#.#", "##.##", "#...#"],
	[".###.", "#....", "#.##.", "#..#.", "#.##.", "#....", ".###."],
	["#.#.#", ".###.", "..#..", "..#..", "..#..", ".###.", "#.#.#"],
	["..#..", ".#.#.", "#...#", "#####", "#...#", ".#.#.", "..#.."],
	["###..", "#..#.", "###..", "#.#..", "#..#.", "#...#", "....#"],
]

func rune(x0: int, y0: int, idx: int, col: Color) -> void:
	var g: Array = RUNES[idx % RUNES.size()]
	var glow := Color(col.r, col.g, col.b, 1.0)
	# brilho suave em volta
	for y in 7:
		for x in 5:
			if g[y][x] == "#":
				for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
					var gx: int = x0 + x + d.x
					var gy: int = y0 + y + d.y
					if gx >= 0 and gy >= 0 and gx < W and gy < H:
						var bc: Color = img.get_pixel(gx, gy)
						img.set_pixel(gx, gy, bc.lerp(glow, 0.35))
	for y in 7:
		for x in 5:
			if g[y][x] == "#":
				px(x0 + x, y0 + y, col)

func _initialize() -> void:
	rng.seed = 7
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	var wall := Color(0.27, 0.22, 0.37)
	var floor_c := Color(0.33, 0.27, 0.42)
	var floor_y := 132
	# parede de blocos
	var y := 0
	while y < floor_y:
		var bh := rng.randi_range(11, 15)
		var x := -rng.randi_range(0, 20)
		while x < W:
			var bw := rng.randi_range(18, 34)
			stone_block(x, y, bw, mini(bh, floor_y - y), wall)
			x += bw
		y += bh
	# chão de lajes (fileiras crescendo pra baixo = perspectiva)
	y = floor_y
	var rh := 7
	while y < H:
		var x2 := -rng.randi_range(0, 25)
		while x2 < W:
			var bw2 := rng.randi_range(26, 44)
			stone_block(x2, y, bw2, rh, floor_c)
			x2 += bw2
		y += rh
		rh += 3
	var cx := 143
	# pilares
	for px0 in [82, 188]:
		rect(px0 - 4, 24, 24, 6, wall.lightened(0.12))
		for py in range(30, floor_y, 17):
			stone_block(px0, py, 16, mini(17, floor_y - py), wall.lightened(0.1))
		rect(px0 - 4, floor_y - 6, 24, 6, wall.lightened(0.05))
	# moldura do arco (aduelas) + interior escuro
	var r_out := 42
	var r_in := 34
	var top_rect := 62
	for yy in range(top_rect - r_out, floor_y):
		for xx in range(cx - r_out, cx + r_out + 1):
			var dx := float(xx - cx)
			var inside_out: bool
			var inside_in: bool
			if yy < top_rect:
				var dy := float(top_rect - yy)
				inside_out = dx * dx + dy * dy <= r_out * r_out
				inside_in = dx * dx + dy * dy <= r_in * r_in
			else:
				inside_out = absf(dx) <= r_out
				inside_in = absf(dx) <= r_in
			if inside_in:
				var t := clampf(float(yy - (top_rect - r_in)) / float(floor_y - (top_rect - r_in)), 0.0, 1.0)
				var c := Color(0.06, 0.04, 0.1).lerp(Color(0.13, 0.08, 0.2), t)
				# brilho violeta no fundo da porta
				var gd := Vector2(dx / 26.0, float(yy - 108) / 18.0).length()
				if gd < 1.0:
					c = c.lerp(Color(0.32, 0.18, 0.5), (1.0 - gd) * 0.55)
				px(xx, yy, c)
			elif inside_out:
				var ang := atan2(float(top_rect - yy), dx)
				var seg := int(floor(ang / 0.33)) if yy < top_rect else int(yy / 12) + 100
				var shade := 0.06 + 0.05 * float(seg % 3)
				var c2 := wall.lightened(shade)
				px(xx, yy, c2)
	# juntas das aduelas (subtom escuro)
	for a in range(0, 10):
		var ang2 := float(a) * 0.33
		for rr in range(r_in, r_out + 1):
			px(cx + int(round(cos(ang2) * rr)), top_rect - int(round(sin(ang2) * rr)), wall.darkened(0.2))
	# degraus
	stone_block(cx - 44, floor_y, 88, 5, floor_c.lightened(0.1))
	stone_block(cx - 52, floor_y + 5, 104, 6, floor_c.lightened(0.05))
	# entulho
	for i in 9:
		var rx := rng.randi_range(10, W - 14)
		var ry := rng.randi_range(floor_y + 14, H - 8)
		if absi(rx - cx) < 56:
			continue
		var rw := rng.randi_range(4, 8)
		stone_block(rx, ry, rw, rng.randi_range(3, 5), floor_c.lightened(0.08))
	# escurece tudo (vinheta + noite)
	for yy2 in H:
		for xx2 in W:
			var c3: Color = img.get_pixel(xx2, yy2)
			var v := Vector2((xx2 - W * 0.5) / (W * 0.5), (yy2 - H * 0.45) / (H * 0.6)).length()
			var k := clampf(0.78 - v * 0.38, 0.25, 0.8)
			img.set_pixel(xx2, yy2, Color(c3.r * k, c3.g * k, c3.b * k * 1.05, 1.0))
	# runas acesas (depois de escurecer, pra brilharem)
	var rc := Color(0.55, 0.92, 1.0)
	var ri := 0
	for px1 in [87, 193]:
		for ry2 in [40, 62, 84, 106]:
			rune(px1 + 1, ry2, ri, rc)
			ri += 1
	rune(cx - 2, top_rect - r_out + 2, 4, Color(0.8, 0.6, 1.0))
	img.save_png(ProjectSettings.globalize_path("res://assets/Hud/maps/runevault_teaser.png"))
	save_lock()
	quit()

func save_lock() -> void:
	var rows := [
		"....aaaa....",
		"...a....a...",
		"..a......a..",
		"..a......a..",
		"..a......a..",
		"bbbbbbbbbbbb",
		"bccccccccccb",
		"bcccddddcccb",
		"bcccddddcccb",
		"bccccddccccb",
		"bccccddccccb",
		"bccccccccccb",
		"bbbbbbbbbbbb",
	]
	var cols := {"a": Color(0.62, 0.52, 0.75), "b": Color(0.55, 0.42, 0.7), "c": Color(0.72, 0.6, 0.88), "d": Color(0.3, 0.22, 0.42)}
	var lock := Image.create(12, 13, false, Image.FORMAT_RGBA8)
	lock.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		for x in 12:
			var ch: String = rows[y][x]
			if cols.has(ch):
				lock.set_pixel(x, y, cols[ch])
	lock.save_png(ProjectSettings.globalize_path("res://assets/Hud/maps/lock.png"))
