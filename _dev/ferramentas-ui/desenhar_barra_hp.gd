extends SceneTree

# Barra de HP de vinha (opção B aprovada pelo Rafa em 2026-12-03). Gera as 3
# camadas em assets/Hud/barra_hp/, todas 160×60 nas coordenadas 1× do HudFrame
# (o hexágono do contador fica em x 12..41, y 25..46):
#   vinha fundo.png   moldura: forro escuro, vinhas das bordas, espinhos, folhas,
#                     cacho da ponta e os trechos da gavinha que passam por trás
#   vinha frente.png  o que fica POR CIMA do sangue: gavinha da frente + nós
#   vinha garras.png  gavinhas agarrando o hexágono (só aparecem com o contador)
# O sangue é desenhado em runtime entre fundo e frente (scripts/ui/hp_vine_bar.gd),
# no retângulo BLOOD_X0..BLOOD_X1 × BLOOD_Y0..BLOOD_Y1.
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-ui/desenhar_barra_hp.gd" [-- semente]
# Depois: "$G" --headless --path . --import

const W := 160
const H := 60
const OUT_DIR := "res://assets/Hud/barra_hp/"
const SEED := 7

const C_LIGHT := Color("a5a4ca")
const C_MID := Color("3c3b5c")
const C_DARK := Color("171b35")

const BLOOD_X0 := 45
const BLOOD_X1 := 145
const BLOOD_Y0 := 31
const BLOOD_Y1 := 40
const LABEL_CENTER_X := 95  # meio do sangue: a gavinha passa por trás aqui (não tapa o número)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_: int = int(args[0]) if args.size() > 0 else SEED
	var layers := build(seed_)
	layers.merge(build_cd(seed_ + 101))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for name in layers.keys():
		(layers[name] as Image).save_png(ProjectSettings.globalize_path(OUT_DIR + name + ".png"))
	print("barra de hp gerada (semente %d)" % seed_)
	quit()


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_px(img, x, y, c)


static func _pts(img: Image, pts: Array, c: Color) -> void:
	for p in pts:
		_px(img, p[0], p[1], c)


# Traço de vinha: claro na borda de fora, médio no meio, escuro na de dentro
# (mesmo degradê da vinha do tubo).
static func _strand(img: Image, x: int, y_out: int, y_in: int, light: bool) -> void:
	var step: int = 1 if y_in >= y_out else -1
	var n: int = absi(y_in - y_out) + 1
	for i in n:
		var c := C_MID
		if i == 0 and light:
			c = C_LIGHT
		elif i == n - 1 and n >= 3:
			c = C_DARK
		_px(img, x, y_out + i * step, c)


static func build(seed_: int) -> Dictionary:
	var back := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var front := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var grips := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var s1 := rng.randf() * TAU
	var s2 := rng.randf() * TAU
	var s3 := rng.randf() * TAU
	# Forro escuro (o sangue vazio é essa cor).
	_rect(back, 42, 30, 146, 41, C_DARK)
	# Gavinha que dá voltas na barra.
	var period := rng.randf_range(38.0, 44.0)
	var ph := rng.randf() * TAU
	var wrap: Array = []
	for x in range(43, 147):
		var a: float = float(x - 43) * TAU / period + ph
		wrap.append([x, 35.5 + 9.0 * sin(a), cos(a) > 0.0 and absi(x - LABEL_CENTER_X) > 14])
	for w in wrap:
		if not w[2]:
			var y: int = int(round(w[1]))
			if y <= 27 or y >= 44:
				_rect(back, w[0], y - 1, w[0], y + 1, C_MID)
	# Vinhas das bordas: 2..5px, calombos, reflexo claro em trechos.
	var top_y: Dictionary = {}
	var bot_y: Dictionary = {}
	for x in range(40, 148):
		var n1: float = sin(x * 0.23 + s1) * 0.9 + sin(x * 0.61 + s2) * 0.6 + sin(x * 1.37 + s3) * 0.3
		var n2: float = sin(x * 0.27 + s2) * 0.9 + sin(x * 0.57 + s3) * 0.6 + sin(x * 1.21 + s1) * 0.3
		var tt: int = clampi(3 + int(round(n1)), 2, 5)
		var tb: int = clampi(3 + int(round(n2)), 2, 5)
		top_y[x] = 30 - tt
		bot_y[x] = 41 + tb
		_strand(back, x, 30 - tt, 29, sin(x * 0.41 + s3) > -0.2)
		_strand(back, x, 41 + tb, 42, sin(x * 0.37 + s1) > 0.4)
	# Nós que avançam sobre o sangue (frente).
	for i in 4:
		var k: int = rng.randi_range(50, 138)
		if absi(k - LABEL_CENTER_X) < 12:
			k += 26
		if i % 2 == 0:
			_pts(front, [[k, 30], [k + 1, 30], [k + 2, 30], [k + 3, 30], [k + 1, 31], [k + 2, 31], [k + 1, 32]], C_MID)
			_pts(front, [[k + 2, 32], [k + 3, 31]], C_DARK)
			_pts(front, [[k, 29], [k + 1, 29]], C_LIGHT)
		else:
			_pts(front, [[k, 41], [k + 1, 41], [k + 2, 41], [k + 3, 41], [k + 1, 40], [k + 2, 40], [k + 2, 39]], C_MID)
			_pts(front, [[k + 3, 40], [k + 1, 39]], C_DARK)
			_pts(front, [[k + 2, 42], [k + 3, 42]], C_LIGHT)
	# Gavinha da frente: faixa de 3px por cima do sangue.
	var prev: int = -999
	for w in wrap:
		if not w[2]:
			prev = -999
			continue
		var x: int = w[0]
		var y: int = int(round(w[1]))
		var ya: int = y if prev == -999 else mini(y, prev)
		var yb: int = y if prev == -999 else maxi(y, prev)
		_rect(front, x, ya - 1, x, yb + 1, C_MID)
		_px(front, x, ya - 1, C_LIGHT)
		_px(front, x, yb + 2, C_DARK)
		prev = y
	# Espinhos em gancho.
	var tx: int = 46 + rng.randi_range(0, 5)
	while tx < 142:
		var dir: int = 1 if rng.randf() < 0.5 else -1
		var ty: int = int(top_y.get(tx, 27))
		var tall: bool = rng.randf() < 0.45
		_pts(back, [[tx, ty - 1], [tx + 1, ty - 1], [tx, ty - 2]], C_MID)
		if tall:
			_px(back, tx, ty - 3, C_MID)
			_px(back, tx + dir, ty - 4, C_LIGHT)
		else:
			_px(back, tx + dir, ty - 3, C_LIGHT)
		tx += rng.randi_range(8, 14)
	var bx: int = 50 + rng.randi_range(0, 6)
	while bx < 142:
		var dir2: int = 1 if rng.randf() < 0.5 else -1
		var by: int = int(bot_y.get(bx, 44))
		_pts(back, [[bx, by + 1], [bx + 1, by + 1], [bx, by + 2]], C_MID)
		_px(back, bx + dir2, by + 3, C_LIGHT)
		bx += rng.randi_range(9, 15)
	# Folhas (borda clara, corpo médio, nervura escura).
	var leaf_body := [[0, 0], [1, 0], [1, -1], [2, -1], [3, -1], [2, -2], [3, -2], [4, -2], [5, -2], [3, -3], [4, -3], [5, -3], [6, -3], [5, -4], [6, -4], [7, -4], [7, -5]]
	var leaf_edge := [[2, -2], [3, -3], [5, -4], [6, -4], [7, -5]]
	var leaf_vein := [[1, -1], [3, -2], [5, -3]]
	for spec in [[rng.randi_range(56, 70), true, 1], [rng.randi_range(108, 124), false, -1], [rng.randi_range(124, 134), true, -1]]:
		var lx: int = spec[0]
		var up: bool = spec[1]
		var sx: int = spec[2]
		var ly: int = int(top_y.get(lx, 27)) if up else int(bot_y.get(lx, 44))
		var sy: int = 1 if up else -1
		for p in leaf_body:
			_px(back, lx + p[0] * sx, ly + p[1] * sy, C_MID)
		for p in leaf_edge:
			_px(back, lx + p[0] * sx, ly + (p[1] - 1) * sy, C_LIGHT)
		for p in leaf_vein:
			_px(back, lx + p[0] * sx, ly + p[1] * sy, C_DARK)
	# Ponta: nó grosso + cacho enrolado.
	_rect(back, 146, 28, 149, 43, C_MID)
	_pts(back, [[149, 30], [149, 31], [149, 32], [148, 41]], C_LIGHT)
	_pts(back, [[146, 33], [146, 34], [146, 38]], C_DARK)
	_pts(back, [[150, 28], [151, 27], [152, 26], [153, 26], [154, 27], [154, 28], [153, 29], [152, 29], [152, 28], [150, 29], [151, 28]], C_MID)
	_pts(back, [[152, 25], [153, 25], [155, 27]], C_LIGHT)
	_pts(back, [[150, 43], [150, 44], [151, 45], [152, 46], [153, 46], [154, 45], [151, 44]], C_MID)
	_pts(back, [[153, 47], [155, 45]], C_LIGHT)
	# Gavinhas agarrando o hexágono.
	_pts(grips, [[42, 27], [41, 26], [40, 25], [39, 24], [38, 23], [37, 23], [36, 24], [41, 27], [40, 26], [39, 25]], C_MID)
	_pts(grips, [[38, 22], [37, 22], [36, 23]], C_LIGHT)
	_pts(grips, [[42, 44], [41, 45], [40, 46], [39, 47], [38, 48], [37, 48], [36, 47], [41, 44], [40, 45], [39, 46]], C_MID)
	_pts(grips, [[38, 49], [37, 49]], C_LIGHT)
	return {"vinha fundo": back, "vinha frente": front, "vinha garras": grips}


# Barra de recarga do espaço: vinha fina pendurada embaixo da de HP (duas
# gavinhas sobem até a vinha de cima). Textura 160×30 posta em y=CD_ORIGIN_Y do
# HudFrame; o enchimento azul (x 45..145, linhas locais 12..18) é desenhado em
# runtime (scripts/ui/dash_vine_bar.gd).
const CD_ORIGIN_Y := 44


static func build_cd(seed_: int) -> Dictionary:
	var back := Image.create(W, 30, false, Image.FORMAT_RGBA8)
	var front := Image.create(W, 30, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var s1 := rng.randf() * TAU
	var s2 := rng.randf() * TAU
	# Gavinhas que prendem na vinha de HP (sobem até a linha 0 = y 44 do quadro).
	for base_x in [44, 143]:
		var path := [[0, 9], [0, 8], [-1, 7], [-1, 6], [0, 5], [0, 4], [-1, 3], [-1, 2], [0, 1], [0, 0]]
		for i in path.size():
			var p: Array = path[i]
			_px(back, base_x + p[0], p[1], C_MID)
			_px(back, base_x + p[0] + 1, p[1], C_DARK if i % 3 == 0 else C_MID)
			if i % 3 == 1:
				_px(back, base_x + p[0] - 1, p[1], C_LIGHT)
	# Forro.
	_rect(back, 43, 11, 147, 19, C_DARK)
	# Vinhas finas das bordas.
	var top_y: Dictionary = {}
	var bot_y: Dictionary = {}
	for x in range(41, 149):
		var n1: float = sin(x * 0.31 + s1) * 0.8 + sin(x * 0.9 + s2) * 0.4
		var n2: float = sin(x * 0.35 + s2) * 0.8 + sin(x * 0.83 + s1) * 0.4
		var tt: int = clampi(2 + int(round(n1 * 0.8)), 1, 3)
		var tb: int = clampi(2 + int(round(n2 * 0.8)), 1, 3)
		top_y[x] = 11 - tt
		bot_y[x] = 19 + tb
		_strand(back, x, 11 - tt, 10, sin(x * 0.45 + s2) > -0.1)
		_strand(back, x, 19 + tb, 20, sin(x * 0.39 + s1) > 0.45)
	# Espinhos pequenos.
	var tx: int = 50 + rng.randi_range(0, 6)
	while tx < 140:
		_px(back, tx, int(top_y.get(tx, 9)) - 1, C_MID)
		_px(back, tx + (1 if rng.randf() < 0.5 else -1), int(top_y.get(tx, 9)) - 2, C_LIGHT)
		tx += rng.randi_range(14, 22)
	var bx: int = 56 + rng.randi_range(0, 6)
	while bx < 140:
		_px(back, bx, int(bot_y.get(bx, 21)) + 1, C_MID)
		_px(back, bx + (1 if rng.randf() < 0.5 else -1), int(bot_y.get(bx, 21)) + 2, C_LIGHT)
		bx += rng.randi_range(15, 23)
	# Folhinha embaixo.
	var lx: int = rng.randi_range(112, 128)
	var ly: int = int(bot_y.get(lx, 21)) + 1
	_pts(back, [[lx, ly], [lx + 1, ly], [lx + 1, ly + 1], [lx + 2, ly + 1], [lx + 3, ly + 2], [lx + 2, ly + 2]], C_MID)
	_pts(back, [[lx + 3, ly + 3], [lx + 1, ly + 2]], C_LIGHT)
	# Pontas: nós fechando a barra.
	_rect(back, 41, 10, 43, 20, C_MID)
	_pts(back, [[41, 11], [41, 12], [42, 19]], C_LIGHT)
	_rect(back, 146, 10, 148, 20, C_MID)
	_pts(back, [[148, 11], [148, 12], [148, 13], [147, 19]], C_LIGHT)
	_pts(back, [[149, 10], [150, 9], [151, 9], [151, 10]], C_MID)
	_px(back, 151, 8, C_LIGHT)
	# Frente: dois nós que avançam um pouco sobre o enchimento.
	var k: int = rng.randi_range(58, 78)
	_pts(front, [[k, 11], [k + 1, 11], [k + 2, 11], [k + 1, 12]], C_MID)
	_pts(front, [[k, 10], [k + 1, 10]], C_LIGHT)
	var k2: int = rng.randi_range(112, 132)
	_pts(front, [[k2, 19], [k2 + 1, 19], [k2 + 2, 19], [k2 + 1, 18]], C_MID)
	_px(front, k2 + 2, 20, C_LIGHT)
	return {"recarga fundo": back, "recarga frente": front}
