extends SceneTree

# Carta de Múltiplas Flechas / Flechas Duplas (as duas usam multi_arrow.png,
# 4 quadros 38×47, um por nível). Mantém o marrom, a faixa do título e as vinhas
# que crescem por nível; desenha flechas SUAVES (tom sobre tom) só por cima do
# fundo marrom, pra não brigar com o texto. Quantidade de flechas cresce com o nível.
#   A leque   — flechas abrindo em leque a partir da base (a "salva")
#   B revoada — flechinhas voando na diagonal espalhadas pela carta
#   C trio    — flechas longas paralelas cruzando a carta na diagonal
# Rodar (prévia): "$G" --headless --path . -s "$PWD/_dev/ferramentas-ui/desenhar_carta_flechas.gd" -- previa <saida.png>
# Rodar (gravar): ... -- gravar A   (A = leque, escolhida pelo Rafa em 2026-12-03)
# Chuva de Flechas: ... -- chuva  (grava arrow_rain.png a partir do multi_arrow.png + prévia 6× em _dev/ferramentas-ui/carta_chuva_previa.png; nunca toca o multi_arrow.png)
# ⚠ "gravar" lê o PNG atual como base: rodar de novo empilha flechas — restaure antes (git checkout).

const SRC := "res://assets/Hud/shop/upgrade/multi_arrow.png"
const FW := 38
const FH := 47

const BG := Color("8f563b")   # fundo da carta (só pinta por cima dele)
const SHAFT := Color("7e4a33")
const HEAD := Color("6f3f2c")
const FLETCH := Color("a7694b")


static func build(mode: String) -> Image:
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	src.convert(Image.FORMAT_RGBA8)
	var out := src.duplicate() as Image
	if mode == "chuva":
		return _build_chuva(src, out)
	for lv in range(1, 5):
		var frame := src.get_region(Rect2i((lv - 1) * FW, 0, FW, FH))
		_banner(frame)
		out.blit_rect(frame, Rect2i(0, 0, FW, FH), Vector2i((lv - 1) * FW, 0))
		var layer := Image.create(FW, FH, false, Image.FORMAT_RGBA8)
		match mode:
			"A":
				_fan(layer, lv)
			"B":
				_flock(layer, lv)
			"C":
				_trio(layer, lv)
		for y in FH:
			for x in FW:
				var c := layer.get_pixel(x, y)
				if c.a > 0.1 and frame.get_pixel(x, y).is_equal_approx(BG):
					out.set_pixel((lv - 1) * FW + x, y, c)
	return out


const MID := Color("663931")
const DARK := Color("452830")


## Faixa do título vira uma flecha: penas (rabo de andorinha) na esquerda,
## ponta na direita. Só mexe na faixa antiga e na flechinha escura da direita;
## vinhas dos níveis 3–4 ficam intactas.
static func _banner(fr: Image) -> void:
	for y in range(5, 11):
		for x in range(4, 34):
			var c := fr.get_pixel(x, y)
			if c.is_equal_approx(MID) or (c.is_equal_approx(DARK) and x >= 22 and y >= 7):
				fr.set_pixel(x, y, BG)
	var put := func(x: int, y: int, c: Color) -> void:
		if fr.get_pixel(x, y).is_equal_approx(BG):
			fr.set_pixel(x, y, c)
	# haste larga (onde fica o título)
	for y in range(5, 11):
		for x in range(7, 27):
			put.call(x, y, MID)
	# ponta
	var head := [[27, 3, 12], [28, 4, 11], [29, 5, 10], [30, 6, 9], [31, 7, 8]]
	for h in head:
		for y in range(h[1], h[2] + 1):
			var edge: bool = y == h[1] or y == h[2] or h[0] == 31
			put.call(h[0], y, DARK if edge else MID)
	# penas (rabo de andorinha)
	var tail := {3: [3, 12], 4: [3, 4, 11, 12], 5: [4, 5, 10, 11], 6: [4, 5, 6, 9, 10, 11]}
	for x in tail.keys():
		for y in tail[x]:
			put.call(x, y, MID)
	for y in range(5, 11):
		if y < 7 or y > 8:
			put.call(6, y, MID)
	# risquinhos das penas
	for p in [[4, 4], [5, 5], [4, 11], [5, 10]]:
		if fr.get_pixel(p[0], p[1]).is_equal_approx(MID):
			fr.set_pixel(p[0], p[1], DARK)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < FW and y < FH and img.get_pixel(x, y).a < 0.1:
		img.set_pixel(x, y, c)


## Flecha da cauda `a` até a ponta `b` (coords 1×), com ponta e penas.
static func _arrow(img: Image, a: Vector2, b: Vector2, head: bool = true, fletch: bool = true) -> void:
	var d := (b - a)
	var n: int = int(ceil(d.length()))
	var dir := d.normalized()
	var perp := Vector2(-dir.y, dir.x)
	if head:
		# ponta: bico + dois ombros
		var tip: Vector2 = b.round()
		_px(img, int(tip.x), int(tip.y), HEAD)
		for s in [-1.0, 1.0]:
			var p: Vector2 = (b - dir * 1.6 + perp * s * 1.3).round()
			_px(img, int(p.x), int(p.y), HEAD)
		var m: Vector2 = (b - dir * 1.0).round()
		_px(img, int(m.x), int(m.y), HEAD)
	for i in n + 1:
		var p: Vector2 = (a + dir * float(i)).round()
		_px(img, int(p.x), int(p.y), SHAFT)
	if fletch:
		for k in 2:
			for s in [-1.0, 1.0]:
				var p: Vector2 = (a + dir * (float(k) + 0.5) + perp * s * 1.2 - dir * 0.8).round()
				_px(img, int(p.x), int(p.y), FLETCH)


static func _fan(img: Image, lv: int) -> void:
	var n: int = [3, 5, 5, 7][lv - 1]
	var spread: float = [22.0, 15.0, 15.0, 11.0][lv - 1]
	var origin := Vector2(18.5, 44.0)
	for i in n:
		var ang: float = deg_to_rad(-90.0 + (float(i) - float(n - 1) / 2.0) * spread)
		var dir := Vector2(cos(ang), sin(ang))
		var r1: float = 33.0 if i == (n - 1) / 2 else 30.0 - absf(float(i) - float(n - 1) / 2.0) * 1.5
		_arrow(img, origin + dir * 9.0, origin + dir * r1)


static func _flock(img: Image, lv: int) -> void:
	var spots := [[10, 33], [24, 19], [17, 26], [27, 34], [9, 18], [30, 26], [13, 39], [21, 13], [6, 27]]
	var n: int = [3, 5, 7, 9][lv - 1]
	var dir := Vector2(1.0, -0.7).normalized()
	for i in n:
		var c := Vector2(spots[i][0], spots[i][1])
		_arrow(img, c - dir * 3.5, c + dir * 3.5)


static func _trio(img: Image, lv: int) -> void:
	var dir := Vector2(1.0, -0.78).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var center := Vector2(18.5, 26.0)
	var offs: Array = [[0.0], [-3.5, 3.5], [-6.0, 0.0, 6.0], [-6.0, 0.0, 6.0]][lv - 1]
	for o in offs:
		var c: Vector2 = center + perp * float(o)
		var half: float = 14.0 - absf(float(o)) * 0.6
		_arrow(img, c - dir * half, c + dir * half)
	if lv == 4:
		# rastros de velocidade atrás das penas
		for o in [-9.0, -3.0, 3.0, 9.0]:
			var c: Vector2 = center + perp * float(o) - dir * 17.0
			for i in 3:
				var p: Vector2 = (c - dir * float(i)).round()
				img.set_pixel(clampi(int(p.x), 0, FW - 1), clampi(int(p.y), 0, FH - 1), FLETCH)


## Carta da Chuva de Flechas: parte do multi_arrow.png ATUAL (faixa-flecha do título
## já está nele), apaga as flechas do leque (viram fundo) e desenha flechas suaves
## CAINDO (apontando pra baixo, curtas, colunas escalonadas): 3/5/7/9 por nível.
const RAIN_DST := "res://assets/Hud/shop/upgrade/arrow_rain.png"

static func _build_chuva(src: Image, out: Image) -> Image:
	var spots := [[9, 18], [28, 22], [18, 15], [5, 29], [24, 30], [14, 27], [32, 14], [30, 32], [20, 25]]
	for lv in range(1, 5):
		var frame := src.get_region(Rect2i((lv - 1) * FW, 0, FW, FH))
		for y in FH:
			for x in FW:
				var c := frame.get_pixel(x, y)
				if c.is_equal_approx(SHAFT) or c.is_equal_approx(HEAD) or c.is_equal_approx(FLETCH):
					frame.set_pixel(x, y, BG)
		var layer := Image.create(FW, FH, false, Image.FORMAT_RGBA8)
		var n: int = [3, 5, 7, 9][lv - 1]
		for i in n:
			var top := Vector2(spots[i][0], spots[i][1])
			_arrow(layer, top, top + Vector2(0, 8))
		for y in FH:
			for x in FW:
				var c := layer.get_pixel(x, y)
				if c.a > 0.1 and frame.get_pixel(x, y).is_equal_approx(BG):
					frame.set_pixel(x, y, c)
		out.blit_rect(frame, Rect2i(0, 0, FW, FH), Vector2i((lv - 1) * FW, 0))
	return out


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3 and args[0] == "salvar":
		build(args[1]).save_png(args[2])
		quit()
		return
	if args.size() >= 1 and args[0] == "chuva":
		var img := build("chuva")
		var sheet := Image.create(FW * 4 * 6 + 3 * 12, FH * 6, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("201b26"))
		for lv in 4:
			var f := img.get_region(Rect2i(lv * FW, 0, FW, FH))
			f.resize(FW * 6, FH * 6, Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(f, Rect2i(0, 0, FW * 6, FH * 6), Vector2i(lv * (FW * 6 + 12), 0))
		sheet.save_png(ProjectSettings.globalize_path("res://_dev/ferramentas-ui/carta_chuva_previa.png"))
		img.save_png(ProjectSettings.globalize_path(RAIN_DST))
		print("carta da chuva gravada em ", RAIN_DST)
		quit()
		return
	if args.size() >= 2 and args[0] == "gravar":
		var img := build(args[1])
		img.save_png(ProjectSettings.globalize_path(SRC))
		print("carta gravada (modo %s)" % args[1])
		quit()
		return
	# prévia: original + A/B/C, cada uma com os 4 níveis ampliados 6×
	var z := 6
	var rows := ["orig", "A", "B", "C"]
	var sheet := Image.create(FW * 4 * z + 3 * 12, rows.size() * (FH * z + 16), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("201b26"))
	for r in rows.size():
		var img: Image
		if rows[r] == "orig":
			img = Image.load_from_file(ProjectSettings.globalize_path(SRC))
			img.convert(Image.FORMAT_RGBA8)
		else:
			img = build(rows[r])
		for lv in 4:
			var f := img.get_region(Rect2i(lv * FW, 0, FW, FH))
			f.resize(FW * z, FH * z, Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(f, Rect2i(0, 0, FW * z, FH * z), Vector2i(lv * (FW * z + 12), r * (FH * z + 16)))
	sheet.save_png(args[1] if args.size() >= 2 else "user://previa_carta_flechas.png")
	quit()
