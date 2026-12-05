extends SceneTree

# Gera a base FEMININA padrão a partir das peças Default masculinas:
#  - corpo: cópia de skin/Default.png mudando só o tronco, em todos os quadros. O
#    sprite é visto de frente, então "busto pra frente / barriga pra trás" vira forma
#    no peito + cintura afinando (variante V1 "silhueta", escolhida pelo Rafa): peito
#    1px mais largo onde a lateral do tronco está livre + cintura 1px mais estreita
#    de cada lado + sutiã branco (ffffff, como a tanga) no peito.
#  - camisa/calça: shirt/legs Default ajustadas ao tronco novo (mesmas cores).
#  - Long_Hair: cabelo Default + mechas compridas atrás dos ombros (mundo, inclusive
#    morte deitada e dash) e franja + cortinas laterais (retrato).
#  - rosto do retrato: sobrancelhas completas, cílios, delineado e íris com brilho.
#  - camisa do retrato: shirt/default.png com ombros mais estreitos.
# Tronco por quadro: px do corpo na cor do peito (f0c6b5) cobertos pela camisa
# masculina; "pra baixo" = do tronco pra tanga (ffffff), o que acompanha a morte
# deitada. Quadros sem tronco (rastros do dash) ficam iguais ao masculino.
# Rodar: Godot_console --headless --path . -s _dev/ferramentas-skin/gerar_skin_feminina.gd
# Falha (exit 1) se sobrar cor de origem sem mapeamento.
const U = preload("res://_dev/ferramentas-skin/skin_gen_util.gd")
const P := "res://assets/player/"
const H := "res://assets/Hud/playerHud/"
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]  # frames por linha (idle..dash)
const CELL := 32
const EYE_REF := Vector2i(15, 13)  # olho de trás no idle frame 0 (âncora)
const EYE := "2a2d48"

# Corpo
const TORSO := "f0c6b5"  # pele do peito/barriga
const EDGE := "d0908e"   # sombra da lateral do tronco
const WHITE := "ffffff"  # tanga (e o sutiã)
const BRA_SH := "e6e1ea" # subtom claro do branco: vão entre os bojos

# Cabelo Default (mundo): f6ddcb base, b4a193 sombra; + 2 tons novos das mechas
const HAIR_LT := "f6ddcb"
const HAIR_MID := "dcc5b3"
const HAIR_SH := "b4a193"
const HAIR_DK := "9a8677"

# Mechas do Long_Hair no idle 0: [x, y0, y1, cor]. Só pintam onde corpo, camisa e
# cabelo Default estão vazios (ficam "atrás" da cabeça/ombros).
const WORLD_STRANDS := [
	[11, 12, 20, HAIR_SH], [10, 14, 19, HAIR_DK],
	[20, 11, 18, HAIR_LT], [21, 13, 20, HAIR_MID],
]
# Quadros sem os 2 olhos (morte deitada e dash): a cabeça não é achada pelo olho,
# então a mecha vai por quadro. "offset" = mechas do idle transladadas (com "every"
# = só 1 linha a cada N, pra ler como rastro); "segs" = traços [x0, x1, y, cor].
const WORLD_STRANDS_BY_FRAME := {
	# deitada, cabeça à direita: cabelo espalhado passando do topo da cabeça e no chão
	Vector2i(6, 3): {"segs": [
		[30, 31, 23, HAIR_MID], [30, 31, 24, HAIR_LT], [30, 31, 25, HAIR_LT],
		[30, 31, 26, HAIR_MID], [30, 31, 27, HAIR_SH], [26, 31, 28, HAIR_SH],
		[19, 31, 29, HAIR_MID], [22, 29, 30, HAIR_DK],
	]},
	# dash: a cabeça borrada fica no lugar do idle (1 px pra direita no 1º quadro)
	Vector2i(7, 0): {"offset": Vector2i(1, 0), "every": 1},
	Vector2i(7, 1): {"offset": Vector2i(0, 0), "every": 2},
	# rastros horizontais: o cabelo vira traço puxado pra trás, como o resto do corpo
	Vector2i(7, 2): {"segs": [[4, 12, 11, HAIR_SH], [6, 13, 13, HAIR_MID], [8, 12, 15, HAIR_DK]]},
	Vector2i(7, 3): {"segs": [[6, 12, 12, HAIR_SH], [8, 14, 14, HAIR_MID], [9, 13, 16, HAIR_DK]]},
}

var errors := 0


func fail_unmapped(label: String, img: Image, allowed: Array) -> void:
	var bad := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0 and not (U.hx(c) in allowed):
				bad[U.hx(c)] = true
	if not bad.is_empty():
		errors += 1
		print("  ERRO ", label, " cores nao mapeadas: ", bad.keys())


# Cores opacas da peça de origem (o resultado só pode usar essas + as novas listadas).
func palette(img: Image) -> Array:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0:
				seen[U.hx(c)] = true
	return seen.keys()


func abs_path(p: String) -> String:
	return ProjectSettings.globalize_path(p)


func load_png(p: String) -> Image:
	return U.load_img(abs_path(p))


func save(im: Image, p: String) -> void:
	var path := abs_path(p)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if U.save_png(im, path) != OK:
		errors += 1


func opaque(img: Image, p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height() and img.get_pixel(p.x, p.y).a > 0


func hx_at(img: Image, p: Vector2i) -> String:
	return U.hx(img.get_pixel(p.x, p.y)) if opaque(img, p) else ""


func dot(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.x + a.y * b.y


func near_opaque(img: Image, cell: Rect2i, p: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := p + Vector2i(dx, dy)
			if cell.has_point(q) and opaque(img, q):
				return true
	return false


# ---------------- mundo: tronco ----------------

# Eixos do tronco no quadro: down (tronco → tanga), across (perpendicular),
# u_waist (camada da cintura, logo acima da tanga) e o conjunto T do peito.
func torso_axes(body: Image, shirt: Image, cell: Rect2i) -> Dictionary:
	var t := {}
	var w: Array[Vector2i] = []
	for y in range(cell.position.y, cell.end.y):
		for x in range(cell.position.x, cell.end.x):
			var p := Vector2i(x, y)
			var h := hx_at(body, p)
			if h == TORSO and opaque(shirt, p):
				t[p] = true
			elif h == WHITE:
				w.append(p)
	if t.size() < 6 or w.is_empty():
		return {}
	var ct := Vector2.ZERO
	for p in t:
		ct += Vector2(p)
	ct /= t.size()
	var cw := Vector2.ZERO
	for p in w:
		cw += Vector2(p)
	cw /= w.size()
	var d := cw - ct
	var down := Vector2i(0, signi(roundi(d.y * 100))) if absf(d.y) >= absf(d.x) else Vector2i(signi(roundi(d.x * 100)), 0)
	if down == Vector2i.ZERO:
		return {}
	var u_white := 1 << 20
	for p in w:
		u_white = mini(u_white, dot(p, down))
	return {"down": down, "across": Vector2i(absi(down.y), absi(down.x)), "u_waist": u_white - 1, "t": t}


# Posições da camada u (linha ou coluna) dentro da célula, em ordem no eixo across.
func layer(cell: Rect2i, ax: Dictionary, u: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var down: Vector2i = ax["down"]
	for y in range(cell.position.y, cell.end.y):
		for x in range(cell.position.x, cell.end.x):
			var p := Vector2i(x, y)
			if dot(p, down) == u:
				out.append(p)
	var across: Vector2i = ax["across"]
	out.sort_custom(func(a, b): return dot(a, across) < dot(b, across))
	return out


# Maior sequência contígua de px do corpo com cor em `colors` na camada (se `t` vier,
# tem que tocar o peito); com `edge`, inclui a sombra lateral (EDGE coberta pela
# camisa) colada em cada ponta.
func find_run(body: Image, shirt: Image, pos: Array[Vector2i], colors: Array, t: Dictionary, edge: bool) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var cur: Array[Vector2i] = []
	for i in pos.size() + 1:
		var ok := i < pos.size() and hx_at(body, pos[i]) in colors
		if ok:
			cur.append(pos[i])
			continue
		var touches := t.is_empty()
		for p in cur:
			if t.has(p):
				touches = true
		if touches and cur.size() > best.size():
			best = cur
		cur = []
	if best.is_empty() or not edge:
		return best
	var i0 := pos.find(best[0])
	var i1 := pos.find(best[-1])
	if i0 > 0 and hx_at(body, pos[i0 - 1]) == EDGE and opaque(shirt, pos[i0 - 1]):
		best.push_front(pos[i0 - 1])
	if i1 < pos.size() - 1 and hx_at(body, pos[i1 + 1]) == EDGE and opaque(shirt, pos[i1 + 1]):
		best.push_back(pos[i1 + 1])
	return best


# Afina a sequência 1 px de cada lado: as pontas somem e a cor de cada ponta
# (sombra/cinto) anda 1 px pra dentro; do miolo fica o centro (fivela do cinto).
func shrink(img: Image, run: Array[Vector2i]) -> void:
	var n := run.size()
	var cols: Array[Color] = []
	for p in run:
		cols.append(img.get_pixel(p.x, p.y))
	var keep: Array[int] = [0]
	for i in n - 4:
		keep.append(2 + i)
	keep.append(n - 1)
	img.set_pixel(run[0].x, run[0].y, Color(0, 0, 0, 0))
	img.set_pixel(run[-1].x, run[-1].y, Color(0, 0, 0, 0))
	for j in n - 2:
		img.set_pixel(run[j + 1].x, run[j + 1].y, cols[keep[j]])


func all_near(img: Image, cell: Rect2i, run: Array[Vector2i]) -> bool:
	for p in run:
		if not near_opaque(img, cell, p):
			return false
	return true


# Cintura: camada do tronco + camada de cima da tanga, 1 px mais estreitas de cada
# lado no corpo, na camisa e na calça.
func waist(body: Image, parts: Array, male_shirt: Image, cell: Rect2i, ax: Dictionary) -> void:
	var u: int = ax["u_waist"]
	var runs := [
		find_run(body, male_shirt, layer(cell, ax, u), [TORSO], ax["t"], true),
		find_run(body, male_shirt, layer(cell, ax, u + 1), [WHITE], {}, false),
	]
	for run in runs:
		if run.size() < 4 or not all_near(male_shirt, cell, run):
			continue
		shrink(body, run)
		for part in parts:
			shrink(part, run)


# V1: nas 2 camadas do busto, o tronco cresce 1 px pra cada lado que estiver livre
# (lateral não coberta por braço). A borda anda pra fora e a camisa acompanha.
func bust_silhouette(body: Image, shirt: Image, male_shirt: Image, cell: Rect2i, ax: Dictionary) -> int:
	var grown := 0
	var across: Vector2i = ax["across"]
	for k in [3, 2]:
		# só o peito (sem a sombra lateral, que às vezes é o braço): cresce onde o
		# peito encosta direto no vazio
		var run := find_run(body, male_shirt, layer(cell, ax, int(ax["u_waist"]) - k), [TORSO], ax["t"], false)
		if run.size() < 3:
			continue
		for side in [-1, 1]:
			var end: Vector2i = run[0] if side < 0 else run[-1]
			var inner: Vector2i = run[1] if side < 0 else run[-2]
			var o: Vector2i = end + across * side
			if not cell.has_point(o) or opaque(body, o) or not near_opaque(male_shirt, cell, o):
				continue
			body.set_pixel(o.x, o.y, body.get_pixel(end.x, end.y))
			body.set_pixel(end.x, end.y, body.get_pixel(inner.x, inner.y))
			var sp := end if opaque(shirt, end) else inner
			shirt.set_pixel(o.x, o.y, shirt.get_pixel(sp.x, sp.y))
			grown += 1
	return grown


# Sutiã: branco como a tanga nas 2 camadas do busto e na faixa logo abaixo,
# dentro do peito coberto pela camisa. Um subtom claro separa os bojos.
func bra(body: Image, male_shirt: Image, cell: Rect2i, ax: Dictionary) -> int:
	var painted := 0
	for k in [3, 2, 1]:
		var run := find_run(body, male_shirt, layer(cell, ax, int(ax["u_waist"]) - k), [TORSO], ax["t"], false)
		if run.size() < 2:
			continue
		for i in run.size():
			var p: Vector2i = run[i]
			if not opaque(male_shirt, p):
				continue
			var gap: bool = k == 2 and run.size() >= 4 and i == run.size() / 2
			body.set_pixel(p.x, p.y, U.col(BRA_SH if gap else WHITE))
			painted += 1
	return painted


func make_body() -> Dictionary:
	var male := load_png(P + "skin/Default.png")
	var male_shirt := load_png(P + "shirt/Default.png")
	var male_legs := load_png(P + "legs/Default.png")
	var fem := {"skin": male.duplicate(), "shirt": male_shirt.duplicate(), "legs": male_legs.duplicate()}
	var frames := 0
	var grown := 0
	var bra_px := 0
	for r in 8:
		for c in ROWS[r]:
			var cell := Rect2i(c * CELL, r * CELL, CELL, CELL)
			var ax := torso_axes(male, male_shirt, cell)
			if ax.is_empty():
				print("  quadro (%d,%d): sem tronco, igual ao masculino" % [r, c])
				continue
			frames += 1
			# morte/dash (linhas 6-7): o tronco é de lado/borrado e o px a mais vira
			# calombo nas costas ou barra no rastro; ali o sutiã segue o contorno existente
			if r < 6:
				grown += bust_silhouette(fem["skin"], fem["shirt"], male_shirt, cell, ax)
			bra_px += bra(fem["skin"], male_shirt, cell, ax)
			waist(fem["skin"], [fem["shirt"], fem["legs"]], male_shirt, cell, ax)
	print("  tronco em %d quadros; busto cresceu %d px; sutiã %d px" % [frames, grown, bra_px])
	fail_unmapped("skin", fem["skin"], palette(male) + [BRA_SH])
	fail_unmapped("shirt", fem["shirt"], palette(male_shirt))
	fail_unmapped("legs", fem["legs"], palette(male_legs))
	return fem


func paint_hair_pixel(hair: Image, body: Image, shirt: Image, cell: Rect2i, q: Vector2i, color: Color) -> void:
	var p := cell.position + q
	if cell.has_point(p) and not opaque(body, p) and not opaque(shirt, p) and not opaque(hair, p):
		hair.set_pixel(p.x, p.y, color)


func make_world_hair(body: Image, fem: Dictionary) -> Image:
	var base := load_png(P + "hair/Default.png")
	var im := base.duplicate()
	for r in 8:
		for c in ROWS[r]:
			var cell := Rect2i(c * CELL, r * CELL, CELL, CELL)
			var pose: Dictionary = WORLD_STRANDS_BY_FRAME.get(Vector2i(r, c), {})
			if pose.has("segs"):
				for s in pose["segs"]:
					var color := U.col(s[3])
					for x in range(int(s[0]), int(s[1]) + 1):
						paint_hair_pixel(im, fem["skin"], fem["shirt"], cell, Vector2i(x, int(s[2])), color)
				continue
			var off: Variant = pose["offset"] if pose.has("offset") else U.eye_offset(body, r, c, EYE, EYE_REF)
			if off == null:
				continue
			var every: int = pose.get("every", 1)
			for s in WORLD_STRANDS:
				var color := U.col(s[3])
				for y in range(int(s[1]), int(s[2]) + 1, every):
					var q: Vector2i = Vector2i(int(s[0]), y) + (off as Vector2i)
					paint_hair_pixel(im, fem["skin"], fem["shirt"], cell, q, color)
	fail_unmapped("hair", im, palette(base) + [HAIR_MID, HAIR_DK])
	return im


# ---------------- HUD (13 frames 66×66) ----------------
const HUD_W := 66
const HUD_FRAMES := 13

# Pele do retrato
const H_SKIN := "f6cdba"
const H_SHADE := "e5b1af"
const H_LID := "d0908e"
const H_CLOSED := "a76f6d"
const H_WHITE := "f8dbff"
const H_WHITE_SH := "e6c5ed"
const H_IRIS := "646a9a"
const H_PUPIL := "2a2d48"
const LASH := "4a2a36"  # cílio/delineado: subtom bem escuro da pele
const BLUSH := "f1b2aa" # rubor nas bochechas (traço curto, sem pontilhado)
const H_BROW := "996f65"
const H_BROW_DARK := "80594f"
# Silhueta descoberta, da coroa às têmporas. Cada linha indica a borda
# esquerda, o início da pele iluminada e a borda direita, inclusive.
const SCALP_ROWS := [
	[29, 33, 36], [25, 29, 40], [23, 27, 42], [21, 25, 44],
	[19, 24, 46], [18, 23, 47], [17, 22, 48], [16, 22, 49],
	[15, 21, 50], [15, 21, 51], [14, 21, 51], [14, 20, 52],
	[13, 20, 52], [13, 20, 53], [13, 20, 53], [12, 20, 53],
	[12, 20, 53], [12, 21, 53], [12, 21, 53], [12, 22, 53],
	[12, 23, 53], [12, 23, 53], [12, 23, 53], [13, 23, 53],
	[13, 22, 53], [14, 21, 53],
]
# A cauda é fina, o arco ganha espessura perto do nariz. A sombra da pele
# continua sob cada arco; a pálpebra e os cílios são animados por cima.
const BROW_TONES := {"b": H_BROW, "d": H_BROW_DARK, "a": H_SHADE, "c": H_LID}
const BROW_LEFT := [
	".....bbba.......", "...bbdddbba.....", ".bbbaaaabddba...",
	"baaa....aabddba.", "..c.aa.a..aabbda", "...caacaaaaa.aaa",
]
const BROW_RIGHT := [
	".........bb.", ".......bbddb", ".....bbddabb",
	"...bbdda..aa", ".bdda...aaca", ".aa..aaacaac",
]

# O ciclo tem três poses dos olhos: abertos, fechados e reabrindo no quadro 8.
# As origens abaixo são relativas ao rosto na posição alta.
# Chaves: L cílio, l pálpebra escura, c pálpebra, W branco, w branco sombra,
# I íris, P pupila, * brilho, s pele, a sombra leve, k rubor. '.' = não mexe.
const EYE_COLORS := {
	"L": LASH, "l": H_CLOSED, "c": H_LID, "W": H_WHITE, "w": H_WHITE_SH,
	"I": H_IRIS, "P": H_PUPIL, "*": H_WHITE, "s": H_SKIN, "a": H_SHADE, "k": BLUSH,
}
# Olho esquerdo (o de fora fica à esquerda), origem (24, 26).
const OPEN_LEFT_ORIGIN := Vector2i(24, 26)
const OPEN_LEFT := [
	"L.............",  # 26
	".LLL..........",  # 27
	"..LLLLLLLLL...",  # 28
	"...LWWIP*Ic...",  # 29
	"...cwwIPPIwwc.",  # 30
	"....ccwIIwccs.",  # 31
	"...ssacccaass.",  # 32
	"...sssssssss..",  # 33
	"....sskkksss..",  # 34
]
# Olho direito (o de fora fica à direita), origem (41, 26).
const OPEN_RIGHT_ORIGIN := Vector2i(41, 26)
const OPEN_RIGHT := [
	"............L.",  # 26
	"..........LLL.",  # 27
	".....LLLLLLL..",  # 28
	"..cccLLLLLLc..",  # 29
	"..cwWIP*IWWc..",  # 30
	"..cwwIPPIwcc..",  # 31
	"..ccacwIIwcs..",  # 32
	"..cssaccass...",  # 33
	"..cssskkksss..",  # 34
]
# Piscando: linha do olho fechado vira cílio, com 2 cílios caindo no canto de fora.
const CLOSED_LEFT := [
	"..............",  # 26
	"..............",  # 27
	"..............",  # 28
	"..............",  # 29
	"..LLLLLLLLLL..",  # 30
	"..L.L...cc....",  # 31
	"...ssssssss...",  # 32
	"...sssssssss..",  # 33
	"....sskkksss..",  # 34
]
const CLOSED_RIGHT := [
	"..............",  # 26
	"..............",  # 27
	"..............",  # 28
	"..............",  # 29
	"..............",  # 30
	"...LLLLLLLLLL.",  # 31
	"...cc....L.L..",  # 32
	"..cssssssss...",  # 33
	"..cssskkksss..",  # 34
]

# Na reabertura cada olho mostra uma faixa contínua da íris abaixo dos cílios.
const REOPEN_LEFT := [
	"..............", "..............", ".Lccccc.......",
	"..LLLLLLLLc...", "...cwWIPIwwcc.", "....ccaaacccs.",
	"...ssacccaass.", "...sssssssss..", "....sskkksss..",
]
const REOPEN_RIGHT := [
	"..............", "..............", "...........cL.",
	".....ccccLLc..", "..cccLLLLLLL..", "..cwWIPIwwcc..",
	"..ccaaaacccs..", "..cssaccass...", "..cssskkksss..",
]


func hud_cell_opaque(img: Image, f: int, p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < HUD_W and p.y < HUD_W and img.get_pixel(f * HUD_W + p.x, p.y).a > 0


func hud_px(img: Image, f: int, p: Vector2i) -> Color:
	return img.get_pixel(f * HUD_W + p.x, p.y)


# Melhor (modelo, offset) pro quadro f: o quadro f é o modelo t transladado.
func hud_match(head: Image, f: int) -> Array:
	var best := [0, Vector2i.ZERO]
	var best_d := 1 << 30
	for t in [0, 2]:
		for oy in range(-4, 5):
			for ox in range(-4, 5):
				var o := Vector2i(ox, oy)
				var d := 0
				for y in range(20, 40):
					for x in range(10, 56):
						var a := Vector2i(x, y)
						var b := a + o
						var ca := hud_px(head, t, a) if hud_cell_opaque(head, t, a) else Color(0, 0, 0, 0)
						var cb := hud_px(head, f, b) if hud_cell_opaque(head, f, b) else Color(0, 0, 0, 0)
						if ca != cb:
							d += 1
				if d < best_d:
					best_d = d
					best = [t, o]
	return best


func stamp_eye(out: Image, src: Image, f: int, t: int, o: Vector2i, art: Array, origin: Vector2i) -> void:
	for ay in art.size():
		var line: String = art[ay]
		for ax in line.length():
			if not EYE_COLORS.has(line[ax]):
				continue
			var a := origin + Vector2i(ax, ay)  # px no modelo
			var b := a + o                       # px no quadro f
			if not hud_cell_opaque(out, f, b):
				continue
			if hud_px(src, t, a) != hud_px(src, f, b):
				continue
			out.set_pixel(f * HUD_W + b.x, b.y, U.col(EYE_COLORS[line[ax]]))


func draw_forehead(head: Image, origin: Vector2i) -> void:
	for row in SCALP_ROWS.size():
		var span: Array = SCALP_ROWS[row]
		var y := row + 4
		for x in range(span[0], span[2] + 1):
			var at := origin + Vector2i(x, y)
			# Conserva a orelha e os pixels da pose original dos olhos.
			if y >= 26 and head.get_pixelv(at).a > 0:
				continue
			var shade: bool = x < span[1] or (y >= 13 and x == span[2])
			# Transição de um pixel entre a têmpora em sombra e a testa iluminada.
			if y >= 9 and y <= 24 and x >= span[1] - 1 and x <= span[1] + 1:
				shade = (x + y) % 2 == 0
			head.set_pixelv(at, U.col(H_SHADE if shade else H_SKIN))
	draw_brow(head, origin + Vector2i(22, 22), BROW_LEFT)
	draw_brow(head, origin + Vector2i(42, 22), BROW_RIGHT)


func draw_brow(head: Image, start: Vector2i, rows: Array) -> void:
	for y in rows.size():
		var line: String = rows[y]
		for x in line.length():
			if line[x] != ".":
				head.set_pixelv(start + Vector2i(x, y), U.col(BROW_TONES[line[x]]))


func make_hud_head() -> Image:
	var src := load_png(H + "head/default.png")
	var im := src.duplicate()
	for f in HUD_FRAMES:
		var m := hud_match(src, f)
		var t: int = m[0]
		var o: Vector2i = m[1]
		draw_forehead(im, Vector2i(f * HUD_W, 0) + o)
		if f == 8:
			# Usa a própria pose como referência: aqui a pálpebra do atlas
			# original difere tanto do modelo aberto quanto do fechado.
			stamp_eye(im, src, f, f, Vector2i.ZERO, REOPEN_LEFT, OPEN_LEFT_ORIGIN + o)
			stamp_eye(im, src, f, f, Vector2i.ZERO, REOPEN_RIGHT, OPEN_RIGHT_ORIGIN + o)
		elif t == 0:
			stamp_eye(im, src, f, t, o, OPEN_LEFT, OPEN_LEFT_ORIGIN)
			stamp_eye(im, src, f, t, o, OPEN_RIGHT, OPEN_RIGHT_ORIGIN)
		else:
			stamp_eye(im, src, f, t, o, CLOSED_LEFT, OPEN_LEFT_ORIGIN)
			stamp_eye(im, src, f, t, o, CLOSED_RIGHT, OPEN_RIGHT_ORIGIN)
		print("  retrato quadro %d: modelo %d offset %s" % [f, t, o])
	fail_unmapped("hud head", im, palette(src) + [LASH, BLUSH, H_BROW, H_BROW_DARK])
	return im


# Camisa do retrato: ombros 1 px mais estreitos (2 px nas 3 linhas de baixo) do lado
# de fora; a borda de fora anda pra dentro com a mesma cor.
const HUD_CX := 33


func make_hud_shirt() -> Image:
	var src := load_png(H + "shirt/default.png")
	var im := src.duplicate()
	for f in HUD_FRAMES:
		for y in HUD_W:
			var trim := 2 if y >= HUD_W - 4 else 1
			for side in [-1, 1]:
				# px de fora da linha nesse lado
				var xs: Array[int] = []
				for x in HUD_W:
					if (x - HUD_CX) * side > 0 and hud_cell_opaque(src, f, Vector2i(x, y)):
						xs.append(x)
				if xs.size() <= trim + 1:
					continue
				xs.sort()
				if side > 0:
					xs.reverse()
				var outer := hud_px(src, f, Vector2i(xs[0], y))
				for i in trim:
					im.set_pixel(f * HUD_W + xs[i], y, Color(0, 0, 0, 0))
				im.set_pixel(f * HUD_W + xs[trim], y, outer)
	fail_unmapped("hud shirt", im, palette(src))
	return im


# Retrato do Long_Hair (quadro 0, depois transladado pelo offset da cabeça).
const HC_A := "f6ddcb"  # base clara
const HC_B := "f2d2ba"  # textura
const HC_C := "9a8677"  # sombra funda
const HC_D := "b4a193"  # sombra
const HC_E := "cfb098"  # meio-tom (pontas da franja)
# Franja: última linha por coluna (x: y).
const BANG_BOTTOM := {
	24: 25, 25: 26, 26: 26, 27: 26, 28: 26, 29: 27, 30: 27, 31: 27, 32: 27, 33: 27,
	34: 28, 35: 28, 36: 29, 37: 29, 38: 28, 39: 29, 40: 29, 41: 28, 42: 29, 43: 29,
	44: 29, 45: 29, 46: 28, 47: 28, 48: 28, 49: 28, 50: 27, 51: 27, 52: 27, 53: 26,
}
const BANG_TOP := 12
# Pontas espetadas do cabelo Default que saem pra fora (topo mais liso no Long_Hair):
# [x_min, x_max, y_max] no quadro 0.
const SPIKES := [[58, 65, 21], [0, 6, 14]]


# Franja em mechas verticais (ciclo de 3 colunas), pontas mais escuras embaixo.
func bang_color(x: int, y: int, bottom: int) -> String:
	var s := x % 3
	if y == bottom:
		return HC_E if s == 0 else HC_B
	if y >= bottom - 5:
		return [HC_E, HC_B, HC_A][s]
	return HC_B if s == 0 else HC_A


# Cortinas: vão [x_de_fora, x_de_dentro] na linha y, no quadro 0. Esquerda desce da
# linha 10, direita da 6 (encostando no topo do cabelo); abrem um pouco embaixo.
func curtain_span(side: int, y: int) -> Vector2i:
	if side < 0:
		var t := clampf(float(y - 10) / 55.0, 0.0, 1.0)
		return Vector2i(roundi(lerpf(7.0, 2.0, sqrt(t))), 14)
	var u := clampf(float(y - 6) / 59.0, 0.0, 1.0)
	return Vector2i(52, roundi(lerpf(58.0, 64.0, sqrt(u))))


# Mecha da coluna: ondula de leve com a altura; a beirada colada no rosto/máscara
# fica na sombra.
func curtain_color(side: int, x: int, y: int, inner: bool) -> String:
	var k := posmod(x + roundi(1.4 * sin(float(y) / 8.0)), 4)
	if side < 0:
		return HC_C if inner else [HC_D, HC_E, HC_D, HC_C][k]
	return HC_D if inner else [HC_A, HC_B, HC_E, HC_B][k]


func make_hud_hair(head: Image) -> Image:
	var base := load_png(H + "hair/default.png")
	var shirt := load_png(H + "shirt/default.png")
	var cape := load_png(H + "cape/default.png")
	var im := base.duplicate()
	for f in HUD_FRAMES:
		var o := hud_match(head, f)[1] as Vector2i
		# topo mais liso: tira as pontas espetadas de fora
		for s in SPIKES:
			for y in range(0, int(s[2]) + 1):
				for x in range(int(s[0]), int(s[1]) + 1):
					var q := Vector2i(x, y) + o
					if q.x >= 0 and q.y >= 0 and q.x < HUD_W and q.y < HUD_W:
						im.set_pixel(f * HUD_W + q.x, q.y, Color(0, 0, 0, 0))
		var top: Image = im.get_region(Rect2i(f * HUD_W, 0, HUD_W, HUD_W))
		# franja: pinta testa e sobrancelha até a borda de baixo; o topo do cabelo fica
		for x in BANG_BOTTOM:
			var bottom: int = BANG_BOTTOM[x]
			for y in range(BANG_TOP, bottom + 1):
				var p := Vector2i(x, y) + o
				var on_head := hud_cell_opaque(head, f, p)
				var on_hair := hud_cell_opaque(base, f, p)
				if not on_head and not on_hair:
					continue
				if on_hair and U.hx(hud_px(base, f, p)) in [HC_A, HC_B]:
					continue
				im.set_pixel(f * HUD_W + p.x, p.y, U.col(bang_color(x, y, bottom)))
		# cortinas laterais atrás do rosto/máscara/ombros, pontas desencontradas embaixo
		var blocked := func(p: Vector2i) -> bool:
			return hud_cell_opaque(head, f, p) or hud_cell_opaque(shirt, f, p) or hud_cell_opaque(cape, f, p)
		for side in [-1, 1]:
			for y in range(6, HUD_W):
				var span := curtain_span(side, y)
				for x in range(span.x, span.y + 1):
					if y > HUD_W - 1 - posmod(x * 7, 3):
						continue
					var p := Vector2i(x, y) + o
					if p.x < 0 or p.y < 0 or p.x >= HUD_W or p.y >= HUD_W:
						continue
					if blocked.call(p) or top.get_pixel(p.x, p.y).a > 0:
						continue
					var inner: bool = blocked.call(p - Vector2i(side, 0))
					im.set_pixel(f * HUD_W + p.x, p.y, U.col(curtain_color(side, x, y, inner)))
	fail_unmapped("hud hair", im, palette(base))
	return im


func _init() -> void:
	print("== mundo ==")
	var fem := make_body()
	save(fem["skin"], P + "fem/skin/Default.png")
	save(fem["shirt"], P + "fem/shirt/Default.png")
	save(fem["legs"], P + "fem/legs/Default.png")
	save(make_world_hair(load_png(P + "skin/Default.png"), fem), P + "hair/Long_Hair.png")
	print("== HUD ==")
	var head := load_png(H + "head/default.png")
	save(make_hud_head(), H + "fem/head/default.png")
	save(make_hud_shirt(), H + "fem/shirt/default.png")
	save(make_hud_hair(head), H + "hair/long_hair.png")
	print("erros: ", errors)
	quit(1 if errors > 0 else 0)
