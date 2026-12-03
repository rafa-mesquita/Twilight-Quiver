extends SceneTree

# Nuvem de tempestade do raio duplo do player (Cadeia de Raios L3+).
# Gera em assets/effects/raio duplo/:
#   raio duplo-Sheet.png   17 quadros 33x64: 0-6 golpe, 7-13 nuvem parada, 14-16 sumindo
#   raio duplo brilho.png   7 quadros 33x64: brilho (somado) dos quadros do golpe
# O raio em si é o mesmo desenho do raio do Mago Elétrico (só os pixels amarelos
# do sheet do mago, deslocados 4px pro centro do quadro maior). A nuvem é nova:
# tempestade azul-ardósia, borda de cima iluminada, barriga num subtom mais
# escuro da própria nuvem (sem contorno escuro uniforme) e clarões amarelos.
#
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-ui/desenhar_nuvem_raio.gd" -- <nuvem> <brilho> [previa.png]
#   nuvem:  v1 (chapéu achatado com vincos; ESCOLHIDA) | gomos (gomos redondos sombreados)
#   brilho: nenhum | sutil (ESCOLHIDO) | forte
#   "-- comparar previa.png" só salva a folha comparando as combinações (não mexe no asset).

const SRC := "res://assets/enemies/mage/electric_power/eletric mage power-Sheet-export.png"
const OUT_DIR := "res://assets/effects/raio duplo/"
const SRC_W := 25
const W := 33
const H := 64
const SHIFT_X := 4

const RIM := Color("d7def0")
const HI := Color("aab4d2")
const MID := Color("7d86ab")
const LOW := Color("5a5f86")
const BELLY := Color("474a70")
const ZAP := Color("f6e27a")
const ZAP_CORE := Color("fff7c2")
const GLOW := Color("ffe680")
const BG := Color("2b3326")

# Lóbulos [cx, cy, r] por estilo.
const LOBES_V1 := [
	[16.5, 9.0, 6.2], [9.5, 9.0, 4.6], [15.5, 5.8, 5.2], [22.0, 5.6, 4.4],
	[26.5, 8.6, 4.2], [5.5, 10.4, 3.2], [29.5, 11.0, 2.6],
]
const CREASE_V1 := [1, 2, 3]
const LOBES_GOMOS := [
	[16.5, 6.0, 5.5], [10.5, 7.5, 4.3], [22.5, 7.0, 4.5],
	[7.0, 10.6, 3.6], [13.5, 10.6, 4.0], [20.0, 10.9, 4.0], [26.0, 10.4, 3.6],
]

# Clarões dentro da nuvem parada (quadro -> pixels acesos).
const IDLE_FLICKER := {
	1: [[13, 8], [14, 9], [14, 10]],
	3: [[21, 7], [20, 8], [21, 9], [22, 9]],
	5: [[9, 10], [10, 9], [11, 10]],
}
# Quanto a barriga acende em cada quadro do golpe.
const STRIKE_BELLY := [0.0, 0.55, 0.85, 0.85, 1.0, 0.7, 0.3]

var _style: String = "gomos"


func _lobes() -> Array:
	return LOBES_V1 if _style == "v1" else LOBES_GOMOS


func _bottom(x: int) -> int:
	if _style == "v1":
		return 13 if x >= 4 and x <= 29 else 12
	return 14


func _inside_raw(x: int, y: int) -> bool:
	if x < 0 or x >= W or y < 0 or y > _bottom(x):
		return false
	var p := Vector2(x + 0.5, y + 0.5)
	for l in _lobes():
		if p.distance_to(Vector2(l[0], l[1])) <= float(l[2]):
			return true
	return false


func _inside(x: int, y: int) -> bool:
	if not _inside_raw(x, y):
		return false
	if _style == "v1":
		return true
	# Pixel solto na borda (só 1 vizinho) vira ruído: fora.
	var n: int = 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _inside_raw(x + d.x, y + d.y):
			n += 1
	return n >= 2


func _cloud_color(x: int, y: int) -> Color:
	return _color_v1(x, y) if _style == "v1" else _color_gomos(x, y)


func _color_v1(x: int, y: int) -> Color:
	if not _inside(x, y - 1):
		return RIM
	if not _inside(x, y + 1):
		return BELLY
	if not _inside(x, y - 2):
		return HI
	if not _inside(x, y + 2):
		return LOW
	if not _inside(x + 1, y):
		return LOW
	if not _inside(x - 1, y):
		return MID
	var p := Vector2(x + 0.5, y + 0.5)
	for i in CREASE_V1:
		var l: Array = LOBES_V1[i]
		var d: float = p.distance_to(Vector2(l[0], l[1]))
		if d <= float(l[2]) and d >= float(l[2]) - 1.0 and p.y > float(l[1]) + 0.5:
			return LOW
	return HI if y <= 6 else MID


func _color_gomos(x: int, y: int) -> Color:
	# Cada gomo tem volume próprio, luz de cima-esquerda. A dobra entre gomos
	# aparece sozinha: topo claro do gomo da frente sobre a parte escura do de trás.
	var p := Vector2(x + 0.5, y + 0.5)
	var l: Array = []
	for cand in LOBES_GOMOS:
		if p.distance_to(Vector2(cand[0], cand[1])) <= float(cand[2]):
			if l.is_empty() or float(cand[1]) > float(l[1]):
				l = cand
	var r: float = float(l[2])
	var dx: float = (p.x - float(l[0])) / r
	var dy: float = (p.y - float(l[1])) / r
	var light: float = -(dy * 0.9 + dx * 0.25)
	if light > 0.25 and not _inside(x, y - 1):
		return RIM
	if not _inside(x, y + 1):
		return BELLY
	if light > 0.35:
		return HI
	if light > -0.3:
		return MID
	return LOW


func _draw_cloud(img: Image, ox: int, belly_glow: float, flicker: Array, erase: float, lift: int) -> void:
	for y in 16:
		for x in W:
			if not _inside(x, y):
				continue
			if erase > 0.0 and _bayer(x, y) < erase:
				continue
			var c: Color = _cloud_color(x, y)
			if belly_glow > 0.0:
				c = _belly_lit(c, x, y, belly_glow)
			if erase > 0.0:
				c = c.lerp(RIM, erase * 0.6)
				c.a = 1.0
			if y - lift >= 0:
				img.set_pixel(ox + x, y - lift, c)
	for f in flicker:
		img.set_pixel(ox + int(f[0]), int(f[1]), ZAP_CORE if f == flicker[0] else ZAP)


func _belly_lit(c: Color, x: int, y: int, k: float) -> Color:
	if _style == "v1":
		# v1: as 4 linhas de baixo puxam pro amarelo.
		if y >= _bottom(x) - 3:
			var t: float = k * (0.25 + 0.2 * float(y - (_bottom(x) - 3)))
			return c.lerp(ZAP, clampf(t, 0.0, 0.85))
		return c
	# gomos: a borda de baixo pisca amarela (pixel sim, pixel não).
	if k >= 0.5 and not _inside(x, y + 1) and (x + int(k * 10.0)) % 2 == 0:
		return ZAP if k >= 0.8 else ZAP.lerp(BELLY, 0.35)
	if k >= 0.8 and not _inside(x, y + 2) and (x % 3) == 0:
		return LOW.lerp(ZAP, 0.45)
	return c


func _bayer(x: int, y: int) -> float:
	const M := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	return (float(M[(y % 4) * 4 + (x % 4)]) + 0.5) / 16.0


func _is_bolt(c: Color) -> bool:
	return c.a > 0.5 and c.r - c.b > 0.12


func _bolt_pixels(src: Image, frame: int) -> Array:
	var out: Array = []
	for y in H:
		for x in SRC_W:
			var c: Color = src.get_pixel(frame * SRC_W + x, y)
			if y >= 11 and _is_bolt(c):
				out.append([x + SHIFT_X, y, c])
	return out


func _build(src: Image, glow_mode: String) -> Array:
	var sheet := Image.create(W * 17, H, false, Image.FORMAT_RGBA8)
	var glow := Image.create(W * 7, H, false, Image.FORMAT_RGBA8)
	# Golpe (0-6): nuvem + barriga acesa + raio por cima.
	for f in 7:
		var ox: int = f * W
		_draw_cloud(sheet, ox, STRIKE_BELLY[f], [], 0.0, 0)
		var bolt: Array = _bolt_pixels(src, f)
		for b in bolt:
			sheet.set_pixel(ox + int(b[0]), int(b[1]), b[2])
		_draw_glow(glow, ox, bolt, STRIKE_BELLY[f], f >= 5, glow_mode)
	# Parada (7-13): só os clarões piscando dentro.
	for i in 7:
		var flick: Array = IDLE_FLICKER.get(i, [])
		_draw_cloud(sheet, (7 + i) * W, 0.18 if not flick.is_empty() else 0.0, flick, 0.0, 0)
	# Sumindo (14-16): pontilhado comendo a nuvem enquanto ela sobe 1px por quadro.
	for i in 3:
		_draw_cloud(sheet, (14 + i) * W, 0.0, [], 0.3 + 0.25 * float(i), i + 1)
	return [sheet, glow]


func _draw_glow(img: Image, ox: int, bolt: Array, belly: float, impact: bool, mode: String) -> void:
	if mode == "nenhum":
		return
	var strong: bool = mode == "forte"
	# Brilho em degraus (pixel art) em volta do raio. Sutil: só 1-2px fracos,
	# sem luz debaixo da nuvem e um clarão pequeno no chão.
	for y in H:
		for x in W:
			var best: float = 99.0
			for b in bolt:
				var d: float = Vector2(x - int(b[0]), y - int(b[1])).length()
				if d < best:
					best = d
			var a: float = 0.0
			if strong:
				if best <= 1.0:
					a = 0.42
				elif best <= 2.0:
					a = 0.22
				elif best <= 3.2:
					a = 0.1
				var eb: float = Vector2((x + 0.5 - 16.5) / 12.0, (y + 0.5 - 13.0) / 3.5).length()
				if belly > 0.0 and eb <= 1.0:
					a = maxf(a, (0.26 if eb <= 0.55 else 0.13) * belly)
			else:
				if best <= 1.0:
					a = 0.2
				elif best <= 2.0:
					a = 0.08
			if impact:
				var eg: float = Vector2((x + 0.5 - 16.5) / (13.0 if strong else 9.0), (y + 0.5 - 60.0) / (4.5 if strong else 3.0)).length()
				if eg <= 0.5:
					a = maxf(a, 0.4 if strong else 0.16)
				elif eg <= 1.0:
					a = maxf(a, 0.2 if strong else 0.07)
			if a > 0.0:
				img.set_pixel(ox + x, y, Color(GLOW.r, GLOW.g, GLOW.b, a))


func _initialize() -> void:
	var src := Image.load_from_file(SRC)
	if src == null:
		push_error("sheet do mago não encontrado")
		quit(1)
		return
	src.convert(Image.FORMAT_RGBA8)
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "comparar":
		_save_comparison(src, args[1])
		quit(0)
		return
	_style = args[0] if args.size() > 0 else "v1"
	var glow_mode: String = args[1] if args.size() > 1 else "sutil"
	var built: Array = _build(src, glow_mode)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	(built[0] as Image).save_png(OUT_DIR + "raio duplo-Sheet.png")
	(built[1] as Image).save_png(OUT_DIR + "raio duplo brilho.png")
	print("ok: ", OUT_DIR, " nuvem=", _style, " brilho=", glow_mode)
	quit(0)


func _composite(sheet: Image, glow: Image) -> Image:
	# 7 quadros do golpe + 1 da nuvem parada, com o brilho somado, sobre o chão.
	var row := Image.create(W * 8 + 4, H, false, Image.FORMAT_RGBA8)
	row.fill(BG)
	row.blend_rect(sheet, Rect2i(0, 0, W * 7, H), Vector2i.ZERO)
	row.blend_rect(sheet, Rect2i(W * 10, 0, W, H), Vector2i(W * 7 + 4, 0))
	for y in H:
		for x in W * 7:
			var g: Color = glow.get_pixel(x, y)
			if g.a <= 0.0:
				continue
			var c: Color = row.get_pixel(x, y)
			c.r = minf(c.r + g.r * g.a, 1.0)
			c.g = minf(c.g + g.g * g.a, 1.0)
			c.b = minf(c.b + g.b * g.a, 1.0)
			row.set_pixel(x, y, c)
	return row


func _save_comparison(src: Image, path: String) -> void:
	# Linhas: v1 sem brilho | v1 brilho sutil | gomos sem brilho | gomos brilho sutil.
	var combos := [["v1", "nenhum"], ["v1", "sutil"], ["gomos", "nenhum"], ["gomos", "sutil"]]
	var rw: int = W * 8 + 4
	var prev := Image.create(rw + 8, (H + 4) * combos.size() + 4, false, Image.FORMAT_RGBA8)
	prev.fill(Color("1d231a"))
	for i in combos.size():
		_style = combos[i][0]
		var built: Array = _build(src, combos[i][1])
		var row: Image = _composite(built[0], built[1])
		prev.blit_rect(row, Rect2i(0, 0, rw, H), Vector2i(4, 4 + i * (H + 4)))
	prev.resize(prev.get_width() * 5, prev.get_height() * 5, Image.INTERPOLATE_NEAREST)
	prev.save_png(path)
	print("previa: ", path)
