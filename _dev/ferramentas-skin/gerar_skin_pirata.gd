extends SceneTree

# Gera a skin PIRATA (tricórnio preto c/ aba dourada, bandana vermelha na testa,
# tapa-olho, barba no lugar da máscara, casaco vermelho c/ camisa branca).
# Parte das sheets Default: recolore por mapa de cor e CARIMBA o chapéu/bandana/
# tapa-olho no slot hair, ancorado na posição do olho do corpo em cada quadro.
# Rodar: Godot_console --headless --path . -s _dev/ferramentas-skin/gerar_skin_pirata.gd
# Falha (exit 1) se sobrar cor da Default sem mapeamento.
# ⚠ O retrato da HUD (hair/pirata.png) foi REDESENHADO À MÃO pelo Rafa no
# assets/Hud/playerHud/Pirata.aseprite — se esse .aseprite existe, o gerador NÃO
# regrava o cabelo da HUD (só com "-- force"). Retoque do retrato: edite o
# .aseprite e rode pirata_hud_pos_edicao.gd.

const ROOT := "C:/Users/rafam/Desktop/Rpositórios Github - claude/Pessoal/Twilight-Quiver/"
const NAME := "Pirata"
const P := "assets/player/"
const H := "assets/Hud/playerHud/"
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]  # frames por linha (idle..dash)
const EYE_REF := Vector2i(15, 13)  # olho de trás no idle frame 0 (âncora)

# Paleta
const HAT := "342e3e"
const HAT_LT := "524a60"
const GOLD := "e3a83e"
const GOLD_DK := "a86f2a"
const RED := "cf3a3f"
const RED_DK := "8f2231"
const PATCH := "2c2733"
const PATCH_LT := "4a4352"
const PATCH_DK := "1d1a22"
const PATCH_SPEC := "625a6e"
const HAIR_BR := "4a2e1f"
const HAIR_BR_DK := "33201a"
const COAT := "b8323a"
const COAT_DK := "7a1f2a"
const COAT_DKK := "5c1820"
const SHIRT_W := "eee6d8"
const LEATHER := "7a4a2a"
const LEATHER_DK := "5a3a26"
const PANTS := "2b2531"
const PANTS_DK := "1c1822"
const BOOT := "6b3f22"
const BOOT_DK := "4a2a16"
const CAPE := "1e1a24"
const CAPE_LT := "36303f"
const BEARD := "5a3722"
const BEARD_DK := "3a2318"

# Chapéu + bandana + tapa-olho no idle frame 0. Origem (8,3) da célula.
# K chapéu, L brilho do chapéu, G/g dourado, R/r vermelho, P tapa-olho.
const HAT_ORIGIN := Vector2i(8, 3)
const HAT_ART := [
	"................",  # y3
	".....LLLLLL.....",  # y4
	"....LKKKKKKL....",  # y5
	"GL.LKKKKKKKKL.LG",  # y6
	"GKKKKKKKKKKKKKKG",  # y7
	".GKKKKKKKKKKKKG.",  # y8
	"..GGGggggggGGG..",  # y9
	".rRRRRRRRRRRRr..",  # y10 bandana (x9..21)
	"rR.......P......",  # y11 ponta do nó atrás + alça do tapa-olho
	"r.........QP....",  # y12 tapa-olho (x18..19)
	"..........PP....",  # y13
]
const ART_COLORS := {"K": HAT, "L": HAT_LT, "G": GOLD, "g": GOLD_DK, "R": RED, "r": RED_DK, "P": PATCH, "Q": PATCH_LT}

# Camisa branca aparecendo no peito (relativo ao idle frame 0).
const SHIRT_V := [Vector2i(15, 18), Vector2i(16, 18), Vector2i(15, 19)]

const WORLD_MAPS := {
	"shirt": {"2a2d48": COAT, "1f2239": COAT_DK, "171b35": COAT_DKK, "9e737e": LEATHER},
	"legs": {"1f2239": PANTS, "171b35": PANTS_DK, "101430": PANTS_DK, "2a2d48": PANTS_DK, "463341": LEATHER_DK, "9e737e": LEATHER, "dfc5e5": GOLD},
	"quiver": {"dfc5e5": "9a6238", "c492cf": "6e4224"},
}
const BOW := {"c492cf": "5e3b24", "dfc5e5": "c98f3a", "2a2d48": "3a2418"}
const HAIR_FALLBACK := {"f6ddcb": HAT, "b4a193": RED_DK, "ffffff": GOLD}
const HAIR_BROWN := {"f6ddcb": HAIR_BR, "b4a193": HAIR_BR_DK, "ffffff": HAIR_BR}

var errors := 0


func L(p: String) -> Image:
	var i := Image.load_from_file(ROOT + p)
	i.convert(Image.FORMAT_RGBA8)
	return i


func hx(c: Color) -> String:
	return c.to_html(false)


func col(h: String, a := 1.0) -> Color:
	var c := Color.html(h)
	c.a = a
	return c


func recolor(im: Image, m: Dictionary, label: String) -> void:
	var unmapped := {}
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			if c.a <= 0:
				continue
			var k := hx(c)
			if m.has(k):
				im.set_pixel(x, y, col(m[k], c.a))
			elif not k in m.values() and k != "ffffff":
				unmapped[k] = int(unmapped.get(k, 0)) + 1
	if not unmapped.is_empty():
		errors += 1
		print("  ERRO ", label, " cores nao mapeadas: ", unmapped)


func save(im: Image, p: String) -> void:
	var err := im.save_png(ROOT + p)
	if err != OK:
		errors += 1
	print("  ", p, " ", "OK" if err == OK else "ERRO %d" % err)


# Offset da cabeça no quadro (r,c) relativo ao idle frame 0, pelo olho do corpo.
# null quando o quadro não tem os 2 olhos (deitado/dash) → sem carimbo.
func eye_offset(body: Image, r: int, c: int) -> Variant:
	var eyes: Array[Vector2i] = []
	for y in 20:
		for x in 32:
			if hx(body.get_pixel(c * 32 + x, r * 32 + y)) == "2a2d48" and body.get_pixel(c * 32 + x, r * 32 + y).a > 0:
				eyes.append(Vector2i(x, y))
	if eyes.size() != 2:
		return null
	eyes.sort()
	return eyes[0] - EYE_REF


func make_hair(body: Image) -> Image:
	var src := L(P + "hair/Default.png")
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for r in 8:
		for c in ROWS[r]:
			var off: Variant = eye_offset(body, r, c)
			var base := Vector2i(c * 32, r * 32)
			# cabelo original que sobra: castanho (carimbo) ou chapéu (fallback)
			var m: Dictionary = HAIR_BROWN if off != null else HAIR_FALLBACK
			for y in 32:
				for x in 32:
					var px := src.get_pixel(base.x + x, base.y + y)
					if px.a > 0:
						out.set_pixel(base.x + x, base.y + y, col(m.get(hx(px), HAT), px.a))
			if off == null:
				continue
			for ay in HAT_ART.size():
				var line: String = HAT_ART[ay]
				for ax in line.length():
					var ch := line[ax]
					if not ART_COLORS.has(ch):
						continue
					var q: Vector2i = HAT_ORIGIN + Vector2i(ax, ay) + off
					if q.x >= 0 and q.y >= 0 and q.x < 32 and q.y < 32:
						out.set_pixel(base.x + q.x, base.y + q.y, col(ART_COLORS[ch]))
	return out


func make_shirt(body: Image) -> Image:
	var im := L(P + "shirt/Default.png")
	recolor(im, WORLD_MAPS["shirt"], "shirt")
	for r in 8:
		for c in ROWS[r]:
			var off: Variant = eye_offset(body, r, c)
			if off == null:
				continue
			for v in SHIRT_V:
				var q: Vector2i = v + off + Vector2i(c * 32, r * 32)
				if im.get_pixel(q.x, q.y).a > 0 and hx(im.get_pixel(q.x, q.y)) == COAT:
					im.set_pixel(q.x, q.y, col(SHIRT_W))
	return im


# Botas: 2 px de baixo de cada coluna da perna. Quadros sem pé no chão (morte
# deitado / dash) ficam só com a calça.
func make_legs(body: Image) -> Image:
	var src := L(P + "legs/Default.png")
	var im := src.duplicate()
	recolor(im, WORLD_MAPS["legs"], "legs")
	for r in 8:
		for c in ROWS[r]:
			if eye_offset(body, r, c) == null:
				continue
			for x in 32:
				var bottom := -1
				for y in 32:
					var k := hx(src.get_pixel(c * 32 + x, r * 32 + y))
					if src.get_pixel(c * 32 + x, r * 32 + y).a > 0 and k in ["1f2239", "171b35", "101430", "2a2d48"]:
						bottom = y
				if bottom < 0:
					continue
				for y in range(bottom - 1, bottom + 1):
					var sp := src.get_pixel(c * 32 + x, r * 32 + y)
					if sp.a > 0 and hx(sp) in ["1f2239", "171b35", "101430", "2a2d48"]:
						im.set_pixel(c * 32 + x, r * 32 + y, col(BOOT if hx(sp) == "1f2239" else BOOT_DK, sp.a))
	return im


func is_face(c: Color) -> bool:
	return c.a > 0 and hx(c) in ["f6cdba", "f0c6b5", "d0908e"]


# Capa preta + barba no lugar da máscara. Mesma separação da Ghostly: o escuro
# 381f3e é sombra da máscara quando tem rosto embaixo e máscara (71497b) a <=2px.
func make_cape(body: Image) -> Image:
	var src := L(P + "cape/Default.png")
	var out := src.duplicate()
	var w := src.get_width()
	var h := src.get_height()
	var near_mask := func(x: int, y: int) -> bool:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var qx := x + dx
				var qy := y + dy
				if qx >= 0 and qy >= 0 and qx < w and qy < h and qx / 32 == x / 32 and qy / 32 == y / 32:
					if hx(src.get_pixel(qx, qy)) == "71497b" and src.get_pixel(qx, qy).a > 0:
						return true
		return false
	var shadow := {}
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a > 0 and hx(c) == "381f3e" and is_face(body.get_pixel(x, y)) and near_mask.call(x, y):
				shadow[Vector2i(x, y)] = true
	var grow := {}
	for p in shadow:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and not shadow.has(q) and q.x / 32 == p.x / 32 and q.y / 32 == p.y / 32:
				if hx(src.get_pixel(q.x, q.y)) == "381f3e" and src.get_pixel(q.x, q.y).a > 0 and body.get_pixel(q.x, q.y).a <= 0 and near_mask.call(q.x, q.y):
					grow[q] = true
	for q in grow:
		shadow[q] = true
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a <= 0:
				continue
			var k := hx(c)
			var n := ""
			match k:
				"381f3e": n = BEARD_DK if shadow.has(Vector2i(x, y)) else CAPE
				"71497b": n = BEARD
				"c492cf": n = CAPE_LT
				_:
					errors += 1
					print("  ERRO cape cor nao mapeada ", k)
					continue
			out.set_pixel(x, y, col(n, c.a))
	print("  capa: sombra da barba=", shadow.size(), "px")
	return out


# Zera px das peças idênticos ao corpo embaixo (anti pixel-solto no card).
func strip_body_dupes(im: Image, body: Image) -> void:
	for y in mini(im.get_height(), body.get_height()):
		for x in im.get_width():
			var a := im.get_pixel(x, y)
			var b := body.get_pixel(x, y)
			if a.a > 0 and b.a > 0 and hx(a) == hx(b):
				im.set_pixel(x, y, Color(0, 0, 0, 0))


# ---------- HUD (retrato da loja, 13 frames 66×66) ----------
const HUD_W := 66
const HUD_FRAMES := 13
const HUD_HAIR_BROWN := {"f6ddcb": "5a3926", "f2d2ba": "6b4530", "cfb098": "4a2e1f", "b4a193": "3d2619", "9a8677": "33201a", "b09581": "3a2418"}
const HUD_CX := 33
const HUD_CAPE := {"71497b": BEARD, "381f3e": BEARD_DK, "513558": "4a2c1b", "7d5288": "74492e"}
const HUD_SHIRT := {"171b35": COAT, "03082c": COAT_DK}


# Offset da cabeça no frame f do HUD relativo ao frame 0: translação que melhor
# casa a silhueta do rosto (olho não serve — some nos frames de piscada).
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


func brim_bottom(x: int) -> int:
	var u := float(x - HUD_CX) / 31.0
	return int(round(20.0 - 8.0 * u * u))


func brim_top(x: int) -> int:
	var u := float(x - HUD_CX) / 31.0
	return int(round(float(brim_bottom(x)) - 4.0 - 3.0 * u * u))


# Copa no formato que o Rafa desenhou: laterais quase retas abrindo levemente
# pra cima, topo reto na linha 2 e cantos arredondados. Retorna [xl, xr] da copa
# na linha y (vazio se a linha está acima da copa).
const CROWN_TOP := 2
const CROWN_R := 5.0


func crown_span(y: int) -> Array:
	if y < CROWN_TOP:
		return []
	var flare := clampf((15.0 - float(y)) / 13.0, 0.0, 1.0) * 1.5
	var xl := 17.5 - flare
	var xr := 50.5 + flare
	var cy := float(CROWN_TOP) + CROWN_R
	if float(y) + 0.5 < cy:
		var dy := cy - (float(y) + 0.5)
		var inset := CROWN_R - sqrt(maxf(CROWN_R * CROWN_R - dy * dy, 0.0))
		xl += inset
		xr -= inset
	return [xl, xr]


func in_crown(x: int, y: int) -> bool:
	var s := crown_span(y)
	return not s.is_empty() and float(x) >= s[0] and float(x) <= s[1]


func hud_put(out: Image, f: int, p: Vector2i, h: String) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < HUD_W and p.y < HUD_W:
		out.set_pixel(f * HUD_W + p.x, p.y, col(h))


func hud_line(out: Image, f: int, a: Vector2i, b: Vector2i, h: String, thick := 2) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in n + 1:
		var t := float(i) / float(maxi(n, 1))
		var p := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
		for k in thick:
			hud_put(out, f, p + Vector2i(0, k), h)


func make_hud_hair(head: Image) -> Image:
	var src := L(H + "hair/default.png")
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for f in HUD_FRAMES:
		var off := hud_offset(head, f)
		# 1. cabelo original vira castanho (escapa por baixo da bandana)
		for y in HUD_W:
			for x in HUD_W:
				var c := src.get_pixel(f * HUD_W + x, y)
				# cabelo acima da borda da aba fica DENTRO do chapéu (não escapa)
				if c.a > 0 and y - off.y <= brim_bottom(x - off.x):
					continue
				if c.a > 0:
					var k := hx(c)
					if not HUD_HAIR_BROWN.has(k):
						errors += 1
						print("  ERRO hud hair cor ", k)
					out.set_pixel(f * HUD_W + x, y, col(HUD_HAIR_BROWN.get(k, HAIR_BR), c.a))
		# 2. bandana: 4 linhas logo abaixo da aba, onde tem cabeça/cabelo
		for x in range(3, 63):
			var b := brim_bottom(x)
			for dy in range(1, 5):
				var p := Vector2i(x, b + dy) + off
				if p.x < 0 or p.y < 0 or p.x >= HUD_W or p.y >= HUD_W:
					continue
				var has_head := head.get_pixel(f * HUD_W + p.x, p.y).a > 0 or src.get_pixel(f * HUD_W + p.x, p.y).a > 0
				if has_head:
					hud_put(out, f, p, RED_DK if dy == 4 else ("e0565a" if dy == 1 else RED))
		# ponta do nó caindo atrás (lado esquerdo)
		for i in 12:
			hud_put(out, f, Vector2i(5 - i / 3, 22 + i) + off, RED if i < 10 else RED_DK)
			hud_put(out, f, Vector2i(6 - i / 3, 22 + i) + off, RED_DK)
			if i < 9:
				hud_put(out, f, Vector2i(9 - i / 2, 23 + i) + off, RED)
				hud_put(out, f, Vector2i(10 - i / 2, 23 + i) + off, RED_DK)
		# 3. chapéu (copa + aba virada pra cima nas laterais)
		for x in range(1, 65):
			var b := brim_bottom(x)
			var t := brim_top(x)
			var crown_col := in_crown(x, t - 1)
			for y in range(CROWN_TOP, b + 1):
				var h := ""
				if y >= b - 1:
					h = GOLD if y == b - 1 else GOLD_DK  # filete dourado na borda da aba
				elif y > t:
					h = HAT  # aba
				elif y == t:
					h = "241f2c" if crown_col else GOLD  # vinco copa/aba ou borda das pontas
				elif in_crown(x, y):
					var s := crown_span(y)
					if not in_crown(x, y - 1) or float(x) < s[0] + 5.0:
						h = HAT_LT  # topo e lado esquerdo iluminados
					elif float(x) > s[1] - 2.0:
						h = "29232f"  # lado direito na sombra
					else:
						h = HAT
				if h != "":
					hud_put(out, f, Vector2i(x, y) + off, h)
		# 4. tapa-olho no olho da frente: oval inclinado (lado direito mais alto),
		# cinza-carvão com brilho na borda de cima e sombra embaixo; só a alça da
		# esquerda (sobe até a bandana) e nada passa da borda do rosto.
		hud_line(out, f, Vector2i(44, 28) + off, Vector2i(35, brim_bottom(35) + 4) + off, PATCH)
		var ang := -0.32
		for y in range(23, 38):
			for x in range(40, 60):
				var rx := float(x) - 47.5
				var ry := float(y) - 30.0
				var lx := (rx * cos(ang) + ry * sin(ang)) / 6.0
				var ly := (-rx * sin(ang) + ry * cos(ang)) / 4.3
				var d := lx * lx + ly * ly
				if d > 1.0:
					continue
				var p := Vector2i(x, y) + off
				if p.x < 0 or p.y < 0 or p.x >= HUD_W or p.y >= HUD_W or head.get_pixel(f * HUD_W + p.x, p.y).a <= 0:
					continue
				var h := PATCH
				if d > 0.55 and ly < -0.2:
					h = PATCH_LT
				elif ly > 0.45:
					h = PATCH_DK
				if absf(lx + 0.35) < 0.12 and absf(ly + 0.35) < 0.2:
					h = PATCH_SPEC
				hud_put(out, f, p, h)
	return out


func make_hud_simple(dir: String, m: Dictionary) -> Image:
	var im := L(H + dir + "/default.png")
	recolor(im, m, "hud " + dir)
	return im


func _init() -> void:
	print("== HUD ==")
	var head := L(H + "head/default.png")
	if FileAccess.file_exists(ROOT + H + "Pirata.aseprite") and not OS.get_cmdline_user_args().has("force"):
		print("  ", H, "hair/pirata.png PULADO (desenho à mão no Pirata.aseprite; use -- force)")
	else:
		save(make_hud_hair(head), H + "hair/pirata.png")
	save(make_hud_simple("cape", HUD_CAPE), H + "cape/pirata.png")
	save(make_hud_simple("shirt", HUD_SHIRT), H + "shirt/pirata.png")
	print("== mundo ==")
	var body := L(P + "skin/Default.png")
	var parts := {
		"hair": make_hair(body),
		"shirt": make_shirt(body),
		"legs": make_legs(body),
		"cape": make_cape(body),
	}
	var q := L(P + "quiver/Default.png")
	recolor(q, WORLD_MAPS["quiver"], "quiver")
	parts["quiver"] = q
	for slot in parts:
		var im: Image = parts[slot]
		strip_body_dupes(im, body)
		save(im, P + slot + "/" + NAME + ".png")
	for side in ["back", "front"]:
		var bim := L(P + "bow/Default_" + side + ".png")
		recolor(bim, BOW, "bow " + side)
		save(bim, P + "bow/" + NAME + "_" + side + ".png")
	print("erros: ", errors)
	quit(1 if errors > 0 else 0)
