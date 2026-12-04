extends SceneTree

# Gera a skin CONDE (vampiro): pele pálida fria + olho vermelho, cabelo preto-azulado
# penteado pra trás com bico de viúva, gola preta erguida cobrindo a boca (forro
# vinho na borda + pontas subindo dos lados da cabeça), colete escuro com babado
# marfim e broche-morcego dourado, calça preta, arco preto c/ pontas douradas,
# aljava vinho c/ boca dourada. Bases: corpo/cabeça Default, cabelo/pernas Skeleton,
# capa Sputnik_Warrior, camisa Gingerale, arco/aljava Red_Velvet.
# Rodar: Godot_console --headless --path . -s _dev/ferramentas-skin/gerar_skin_conde.gd
# Falha (exit 1) se sobrar cor de origem sem mapeamento.
const U = preload("res://_dev/ferramentas-skin/skin_gen_util.gd")
const NAME := "Conde"
const P := "assets/player/"
const H := "assets/Hud/playerHud/"
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]  # frames por linha (idle..dash)
const EYE_REF := Vector2i(15, 13)  # olho de trás no idle frame 0 (âncora)
const EYE := "c8283a"
const EYE_SRC := "2a2d48"

# Paleta
const BK0 := "0e0d16"
const BK1 := "1c1a2a"
const BK2 := "2e2b44"
const WINE0 := "3a0e1e"
const WINE1 := "5e1630"
const WINE2 := "8a2440"
const GOLD := "b8862e"
const GOLD_LT := "e8c066"
const IVORY := "d8d0c0"
const VEST := "2a2638"
const VEST_DK := "14121e"

const RAMP_SKIN := ["a59cb0", "d2ccd8", "e4e0e8"]
const RAMP_HUD_SKIN := ["8a8096", "a59cb0", "c4bccc", "d8d2de", "ece8f0"]
const RAMP_HAIR := [BK0, BK1, BK2, "3e3a5a"]
const RAMP_LEGS := [BK0, BK1, BK2]
const HUD_IRIS := {"2a2d48": "5a0f1a", "646a9a": EYE}
const HUD_EYE_WHITE := ["e6c5ed", "f8dbff"]

# Capa Sputnik_Warrior: 630f0f = frente da gola (máscara), 4e0a0a/450707 = lado
# na sombra + capa atrás. Gola preta; a borda de cima da gola (sobre o rosto)
# vira o forro vinho.
const CAPE_MAP := {"630f0f": BK1, "4e0a0a": BK0, "450707": BK0}
const CAPE_RIM := {"630f0f": WINE1, "4e0a0a": WINE0, "450707": WINE0}
const HUD_CAPE_MAP := {"4e0a0a": BK0, "560d0d": BK0, "630f0f": BK1, "701616": BK2}
const HUD_CAPE_RIM := {"4e0a0a": WINE0, "560d0d": WINE0, "630f0f": WINE1, "701616": WINE1}

# Pontas da gola (idle frame 0): uma coluna de cada lado da cabeça (x=11 e x=20),
# preto, com a ponta vinho abrindo 1 px pra fora em y=12 (x=10 e x=21). O brief
# pedia x=11/20 em y=11..14, mas o cabelo cobre y=11..12 nessas colunas e a ponta
# vinho sumia; abrindo pra fora ela aparece e lê como gola de Drácula.
const TIPS_ORIGIN := Vector2i(10, 12)
const TIPS_ART := [
	"w..........w",  # y12
	".k........K.",  # y13
	".k........K.",  # y14
]
const TIPS_COLORS := {"w": WINE2, "k": BK0, "K": BK1}

# Bico de viúva no cabelo (idle 0): fecha a testa no centro e desce 1 px.
const PEAK_ORIGIN := Vector2i(15, 10)
const PEAK_ART := [
	"hh",  # y10
	".h",  # y11
]
const PEAK_COLORS := {"h": BK2}

# Peito (idle 0): broche-morcego dourado (brief) + babado marfim descendo.
const CHEST_ORIGIN := Vector2i(14, 18)
const CHEST_ART := [
	"g.g",  # y18
	".Gi",  # y19
	".ii",  # y20
	"..i",  # y21
]
const CHEST_COLORS := {"g": GOLD, "G": GOLD_LT, "i": IVORY}

var errors := 0


func fail_unmapped(label: String, unmapped: PackedStringArray) -> void:
	if not unmapped.is_empty():
		errors += 1
		print("  ERRO ", label, " cores nao mapeadas: ", unmapped)


# ramp_map só sobre as cores que não estão em `skip` (olho/branco do olho/tanga).
func ramp_except(img: Image, skip: Array, ramp: Array) -> Dictionary:
	var tmp := img.duplicate()
	for y in tmp.get_height():
		for x in tmp.get_width():
			if U.hx(tmp.get_pixel(x, y)) in skip:
				tmp.set_pixel(x, y, Color(0, 0, 0, 0))
	return U.ramp_map(tmp, PackedStringArray(ramp))


func opaque(img: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0


# ---------------- mundo ----------------

func make_body() -> Image:
	var im := U.load_img(P + "skin/Default.png")
	var m := ramp_except(im, [EYE_SRC], RAMP_SKIN)
	m[EYE_SRC] = EYE
	m["ffffff"] = BK1  # tanga
	fail_unmapped("skin", U.recolor(im, m))
	return im


func make_hair(body: Image) -> Image:
	var im := U.load_img(P + "hair/Skeleton.png")
	fail_unmapped("hair", U.recolor(im, U.ramp_map(im, PackedStringArray(RAMP_HAIR))))
	for r in 8:
		for c in ROWS[r]:
			var off: Variant = U.eye_offset(body, r, c, EYE, EYE_REF)
			if off != null:
				U.stamp(im, r, c, PEAK_ART, PEAK_COLORS, PEAK_ORIGIN, off)
	return im


func make_cape(body: Image) -> Image:
	var src := U.load_img(P + "cape/Sputnik_Warrior.png")
	var im := src.duplicate()
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if c.a <= 0:
				continue
			var k := U.hx(c)
			if not CAPE_MAP.has(k):
				errors += 1
				print("  ERRO cape cor nao mapeada ", k)
				continue
			# borda de cima da gola: px sobre o rosto sem capa acima (mesma célula)
			var rim := opaque(body, x, y) and (y % 32 == 0 or src.get_pixel(x, y - 1).a <= 0)
			im.set_pixel(x, y, U.col(CAPE_RIM[k] if rim else CAPE_MAP[k], c.a))
	for r in 8:
		for c in ROWS[r]:
			var off: Variant = U.eye_offset(body, r, c, EYE, EYE_REF)
			if off != null:
				U.stamp(im, r, c, TIPS_ART, TIPS_COLORS, TIPS_ORIGIN, off)
	return im


func make_shirt(body: Image) -> Image:
	var im := U.load_img(P + "shirt/Gingerale.png")
	var m := U.ramp_map(im, PackedStringArray([VEST_DK, VEST, IVORY]))
	fail_unmapped("shirt", U.recolor(im, m))
	for r in 8:
		for c in ROWS[r]:
			var off: Variant = U.eye_offset(body, r, c, EYE, EYE_REF)
			for y in 32:
				for x in 32:
					var px := im.get_pixel(c * 32 + x, r * 32 + y)
					# laço branco da Gingerale: vira colete onde o babado é carimbado,
					# marfim nos quadros sem cabeça (deitado/dash)
					if px.a > 0 and U.is_white(px):
						im.set_pixel(c * 32 + x, r * 32 + y, U.col(VEST if off != null else IVORY, px.a))
			if off == null:
				continue
			# broche/babado só sobre o peito (px opaco da camisa)
			for ay in CHEST_ART.size():
				var line: String = CHEST_ART[ay]
				for ax in line.length():
					if not CHEST_COLORS.has(line[ax]):
						continue
					var q: Vector2i = CHEST_ORIGIN + Vector2i(ax, ay) + (off as Vector2i)
					if q.x >= 0 and q.y >= 0 and q.x < 32 and q.y < 32 and im.get_pixel(c * 32 + q.x, r * 32 + q.y).a > 0:
						im.set_pixel(c * 32 + q.x, r * 32 + q.y, U.col(CHEST_COLORS[line[ax]]))
	return im


func make_legs() -> Image:
	var im := U.load_img(P + "legs/Skeleton.png")
	fail_unmapped("legs", U.recolor(im, U.ramp_map(im, PackedStringArray(RAMP_LEGS))))
	return im


# Componentes 8-conexos de px opacos não-brancos numa célula.
func components(im: Image, cell: Rect2i) -> Array:
	var seen := {}
	var out: Array = []
	for y in range(cell.position.y, cell.end.y):
		for x in range(cell.position.x, cell.end.x):
			var p := Vector2i(x, y)
			if seen.has(p) or not opaque(im, x, y) or U.is_white(im.get_pixel(x, y)):
				continue
			var comp: Array[Vector2i] = []
			var stack: Array[Vector2i] = [p]
			seen[p] = true
			while not stack.is_empty():
				var q: Vector2i = stack.pop_back()
				comp.append(q)
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var n := q + Vector2i(dx, dy)
						if seen.has(n) or not cell.has_point(n) or not opaque(im, n.x, n.y) or U.is_white(im.get_pixel(n.x, n.y)):
							continue
						seen[n] = true
						stack.append(n)
			out.append(comp)
	return out


# Arco: contorno ed3535 → preto, miolo ff9c9c → vinho escuro; as 2 linhas (ou
# colunas, se o arco está deitado) de cada ponta ficam douradas.
func make_bow(side: String) -> Image:
	var src := U.load_img(P + "bow/Red_Velvet_" + side.capitalize() + ".png")
	var im := src.duplicate()
	var base := {"ed3535": BK1, "ff9c9c": "5a1a2a"}
	var tip := {"ed3535": GOLD, "ff9c9c": GOLD_LT}
	for cy in im.get_height() / 32:
		for cx in im.get_width() / 32:
			for comp in components(src, Rect2i(cx * 32, cy * 32, 32, 32)):
				var lo := Vector2i(1 << 20, 1 << 20)
				var hi := Vector2i(-1, -1)
				for p in comp:
					lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
					hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
				var vertical := (hi.y - lo.y) >= (hi.x - lo.x)
				for p in comp:
					var k := U.hx(src.get_pixel(p.x, p.y))
					if not base.has(k):
						errors += 1
						print("  ERRO bow ", side, " cor nao mapeada ", k)
						continue
					var t: int = p.y if vertical else p.x
					var a: int = lo.y if vertical else lo.x
					var b: int = hi.y if vertical else hi.x
					var is_tip: bool = comp.size() >= 6 and (t <= a + 1 or t >= b - 1)
					im.set_pixel(p.x, p.y, U.col(tip[k] if is_tip else base[k], src.get_pixel(p.x, p.y).a))
	return im


# Aljava: corpo vinho, borda vinho escuro, boca (linha de cima do corpo) dourada.
func make_quiver() -> Image:
	var src := U.load_img(P + "quiver/Red_Velvet.png")
	var im := src.duplicate()
	var base := {"ff9c9c": "7a1e3a", "ed3535": "4a1428"}
	for cy in im.get_height() / 32:
		for cx in im.get_width() / 32:
			for comp in components(src, Rect2i(cx * 32, cy * 32, 32, 32)):
				var top := 1 << 20
				for p in comp:
					top = mini(top, p.y)
				for p in comp:
					var k := U.hx(src.get_pixel(p.x, p.y))
					if not base.has(k):
						errors += 1
						print("  ERRO quiver cor nao mapeada ", k)
						continue
					var h: String = GOLD if (p.y == top and comp.size() >= 4) else base[k]
					im.set_pixel(p.x, p.y, U.col(h, src.get_pixel(p.x, p.y).a))
	return im


# ---------------- HUD (13 frames 66×66) ----------------
const HUD_W := 66
const HUD_FRAMES := 13


# Offset da cabeça no frame f relativo ao frame 0: translação que melhor casa a
# silhueta do rosto (mesma ideia do gerar_skin_pirata).
func hud_offset(head: Image, f: int) -> Vector2i:
	var best := Vector2i.ZERO
	var best_d := 1 << 30
	for oy in range(-4, 5):
		for ox in range(-4, 5):
			var d := 0
			for y in range(0, HUD_W, 2):
				for x in range(0, HUD_W, 2):
					var a := head.get_pixel(x, y).a > 0
					var q := Vector2i(x + ox, y + oy)
					var b := q.x >= 0 and q.y >= 0 and q.x < HUD_W and q.y < HUD_W and head.get_pixel(f * HUD_W + q.x, q.y).a > 0
					if a != b:
						d += 1
			if d < best_d:
				best_d = d
				best = Vector2i(ox, oy)
	return best


func hud_put(out: Image, f: int, p: Vector2i, h: String) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < HUD_W and p.y < HUD_W:
		out.set_pixel(f * HUD_W + p.x, p.y, U.col(h))


func hud_opaque(img: Image, f: int, p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < HUD_W and p.y < HUD_W and img.get_pixel(f * HUD_W + p.x, p.y).a > 0


func make_hud_head() -> Image:
	var im := U.load_img(H + "head/default.png")
	var m := ramp_except(im, HUD_IRIS.keys() + HUD_EYE_WHITE, RAMP_HUD_SKIN)
	for k in HUD_IRIS:
		m[k] = HUD_IRIS[k]
	for k in HUD_EYE_WHITE:
		m[k] = k  # branco do olho fica
	fail_unmapped("hud head", U.recolor(im, m))
	return im


# Bico de viúva (frame 0): V de cabelo descendo da linha do cabelo na testa. [x0, x1, y].
# A franja varrida da Skeleton já cobre a testa à direita do centro; o bico desce no
# ponto livre mais baixo da linha (acima do canto de dentro do olho de trás).
const HUD_PEAK := [[32, 36, 19], [33, 36, 20], [34, 35, 21], [35, 35, 22]]


func make_hud_hair(head: Image) -> Image:
	var im := U.load_img(H + "hair/skeleton.png")
	var m := U.ramp_map(im, PackedStringArray(RAMP_HAIR))
	fail_unmapped("hud hair", U.recolor(im, m))
	for f in HUD_FRAMES:
		var off := hud_offset(head, f)
		for row in HUD_PEAK:
			for x in range(row[0], row[1] + 1):
				var p := Vector2i(x, row[2]) + off
				if hud_opaque(head, f, p) and not hud_opaque(im, f, p):
					hud_put(im, f, p, "3e3a5a")
	return im


# Pontas da gola na HUD (frame 0): triângulo da base (y=BASE_Y, x de xo a xi) até o
# ápice. Lado de fora preto, face de dentro com o forro vinho; nunca pinta por cima
# do rosto (a gola fica atrás da cabeça).
const HUD_TIP_BASE_Y := 41
const HUD_TIPS := [
	{"apex": Vector2(5, 20), "outer": 5, "inner": 15, "dark": BK0},
	{"apex": Vector2(61, 20), "outer": 61, "inner": 51, "dark": BK1},
]


# Lateral de baixo da gola (frame 0, pedido do Rafa): liga a base de cada ponta à
# máscara. Contorno de fora sai de x=top na base da ponta e curva até x=bottom na
# última linha; dir = sentido pra dentro. Borda num subtom mais claro (luz de
# contorno, não contorno escuro) com dither de 1 px pro corpo do tecido.
const HUD_CX := 33
const HUD_WRAP := [
	{"top": 5, "bottom": 21, "dir": 1, "edge": BK1, "body": BK0},
	{"top": 61, "bottom": 39, "dir": -1, "edge": BK2, "body": BK1},
]


func tip_color(tip: Dictionary, x: int, y: int) -> String:
	# t: 0 na borda de fora → 1 na de dentro, na altura y
	var apex: Vector2 = tip["apex"]
	var k := clampf((float(y) - apex.y) / float(HUD_TIP_BASE_Y - apex.y), 0.0, 1.0)
	var xo := roundi(lerpf(apex.x, float(tip["outer"]), k))
	var xi := roundi(lerpf(apex.x, float(tip["inner"]), k))
	if (x - xo) * (x - xi) > 0:
		return ""  # fora do vão [xo, xi] da linha
	if xo == xi:
		return tip["dark"]
	var t := float(x - xo) / float(xi - xo)
	if t < 0.4:
		return tip["dark"]
	if t > 0.85:
		return WINE2
	return WINE1 if t > 0.6 else WINE0


func make_hud_cape(head: Image) -> Image:
	var src := U.load_img(H + "cape/sputnik_warrior.png")
	var im := src.duplicate()
	for y in HUD_W:
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if c.a <= 0:
				continue
			var k := U.hx(c)
			if not HUD_CAPE_MAP.has(k):
				errors += 1
				print("  ERRO hud cape cor nao mapeada ", k)
				continue
			var rim := y == 0 or src.get_pixel(x, y - 1).a <= 0
			im.set_pixel(x, y, U.col(HUD_CAPE_RIM[k] if rim else HUD_CAPE_MAP[k], c.a))
	for f in HUD_FRAMES:
		var off := hud_offset(head, f)
		for tip in HUD_TIPS:
			for y in range(int(tip["apex"].y), HUD_TIP_BASE_Y + 1):
				for x in range(0, HUD_W):
					var h := tip_color(tip, x, y)
					if h == "":
						continue
					var p := Vector2i(x, y) + off
					if hud_opaque(head, f, p) or hud_opaque(src, f, p):
						continue
					hud_put(im, f, p, h)
		# gola em peça só: abaixo da base de cada ponta, o contorno de fora desce
		# curvando até embaixo da máscara e o vão até a lateral dela vira tecido
		for wrap in HUD_WRAP:
			var dir: int = wrap["dir"]
			for y in range(HUD_TIP_BASE_Y + 1, HUD_W - 1):
				var u := float(y - HUD_TIP_BASE_Y) / float(HUD_W - 2 - HUD_TIP_BASE_Y)
				var xo := roundi(lerpf(float(wrap["top"]), float(wrap["bottom"]), u * u))
				var x := xo
				while x >= 0 and x < HUD_W and (x - HUD_CX) * dir < 0:
					var p := Vector2i(x, y) + off
					if hud_opaque(src, f, p):
						break
					var d := absi(x - xo)
					var h: String = wrap["body"]
					if d == 0 or (d == 1 and (x + y) % 2 == 0):
						h = wrap["edge"]
					hud_put(im, f, p, h)
					x += dir
		# broche-morcego dourado na frente da gola
		for ay in HUD_BROOCH.size():
			var line: String = HUD_BROOCH[ay]
			for ax in line.length():
				if HUD_BROOCH_COLORS.has(line[ax]):
					hud_put(im, f, HUD_BROOCH_ORIGIN + Vector2i(ax, ay) + off, HUD_BROOCH_COLORS[line[ax]])
	return im


const HUD_BROOCH_ORIGIN := Vector2i(28, 55)
const HUD_BROOCH := [
	"g...g",
	"gGGGg",
	".gGg.",
	"..g..",
]
const HUD_BROOCH_COLORS := {"g": GOLD, "G": GOLD_LT}


func make_hud_shirt() -> Image:
	var im := U.load_img(H + "shirt/gingerale.png")
	# só 2 tons (ombros): ramp de 3 jogaria o tom claro no marfim → colete nos dois
	fail_unmapped("hud shirt", U.recolor(im, {"090909": VEST_DK, "1f1f1f": VEST}))
	return im


func save(im: Image, path: String) -> void:
	if U.save_png(im, path) != OK:
		errors += 1


func _init() -> void:
	print("== mundo ==")
	var body := make_body()
	save(body, P + "skin/" + NAME + ".png")
	var parts := {
		"hair": make_hair(body),
		"cape": make_cape(body),
		"shirt": make_shirt(body),
		"legs": make_legs(),
		"quiver": make_quiver(),
	}
	for slot in parts:
		var im: Image = parts[slot]
		U.strip_body_dupes(im, body)
		save(im, P + slot + "/" + NAME + ".png")
	save(make_bow("back"), P + "bow/" + NAME + "_back.png")
	save(make_bow("front"), P + "bow/" + NAME + "_front.png")
	print("== HUD ==")
	var head := U.load_img(H + "head/default.png")
	save(make_hud_head(), H + "head/conde.png")
	save(make_hud_hair(head), H + "hair/conde.png")
	save(make_hud_cape(head), H + "cape/conde.png")
	save(make_hud_shirt(), H + "shirt/conde.png")
	print("erros: ", errors)
	quit(1 if errors > 0 else 0)
