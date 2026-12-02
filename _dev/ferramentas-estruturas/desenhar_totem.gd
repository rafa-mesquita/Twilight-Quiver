extends "res://_dev/ferramentas-estruturas/desenhar_estruturas.gd"

# Totem Pantanoso (crânio com chifres num cajado de cipó, numa poça de lama).
# Reaproveita as primitivas do desenhar_estruturas.gd, com o contorno escolhido
# pelo Rafa: subtom leve SÓ no lado da sombra (esquerda/baixo), nada no lado da luz.
# Exporta (só o totem — não redesenha as outras estruturas):
#   assets/estruturas/totem do pantano.png (+ quebrado, + .aseprite)  idle 3 quadros
#   assets/estruturas/totem do pantano olhos.png   brilho dos olhos (overlay da carga)
#   assets/estruturas/miasma do totem.png           fumaça da Duskrose recolorida em verde
# e uma folha de revisão 4x no caminho passado como argumento (opcional).
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/desenhar_totem.gd" -- [revisao.png]

const NAME := "totem do pantano"
const SWAMP := {
	"mud_dark": "231c14", "mud": "3b2f20", "mud_mid": "52412b", "mud_light": "6b5536", "mud_dry": "5e4c33",
	"moss_dark": "1f2e1c", "moss": "36502a", "moss_mid": "4f6e35", "moss_light": "76944a",
	"reed": "5d6b30", "reed_light": "8a9a48",
	"bone_dark": "8a7d63", "bone": "c2b591", "bone_light": "e6dcbd",
	"eye_off": "2a3a22", "eye": "9fe36a", "eye_hot": "e8ffc2",
	"gas_dark": "4f7a3a", "gas": "79a957", "gas_light": "a9d87e",
	"feather": "6e2f4f", "feather_light": "a5527a",
}
# Fumaça da Duskrose (3 tons rosa) -> verde do pântano.
const SMOKE_RECOLOR := {"ad54a0": "4f8a3c", "f69ae9": "8cc95a", "f6c1ef": "c6eda0"}
const OUTLINE_SHADOW_DARKEN := 0.22
# Olhos (2px cada) dentro das órbitas rect(27,18,4,4) e rect(34,18,4,4).
const EYES := [Vector2i(28, 19), Vector2i(35, 19)]


func _initialize() -> void:
	var frames: Array = []
	for f in 4:
		var layers: Array = []
		for l in LAYERS.size():
			layers.append(part())
		if f < 3:
			_draw_totem(layers, f)
		else:
			_draw_broken(layers)
		frames.append(layers)
	_export(NAME, "quebrado", frames)
	var eyes := _eyes_overlay()
	eyes.save_png(ProjectSettings.globalize_path(OUT_DIR + NAME + " olhos.png"))
	var smoke := _recolored_smoke()
	smoke.save_png(ProjectSettings.globalize_path(OUT_DIR + "miasma do totem.png"))
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_review_sheet(frames, eyes, smoke, args[0])
	print("totem gerado")
	quit()


func col(key: String) -> Color:
	return Color.html(SWAMP[key]) if SWAMP.has(key) else super.col(key)


# Contorno em subtom só no lado da sombra: pinta o pixel vazio quando a peça está
# à direita dele (borda esquerda da peça) ou acima dele (borda de baixo).
func outline(im: Image, key := "outline") -> void:
	if key != "outline":
		super.outline(im, key)
		return
	var src := im.duplicate() as Image
	for y in H:
		for x in W:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H and src.get_pixel(q.x, q.y).a > 0.0:
					var c := src.get_pixel(q.x, q.y).darkened(OUTLINE_SHADOW_DARKEN)
					c.a = 1.0
					im.set_pixel(x, y, c)
					break


# ---------- Peças ----------

# Poça de lama com musgo na borda e juncos. `dry` = versão do escombro (sem bolhas).
func _puddle(layer: Image, f: int, dry := false) -> void:
	var mud := part()
	ellipse(mud, 32, 67, 21, 6, "mud_dry" if dry else "mud")
	ellipse(mud, 32, 67, 16, 4, "mud" if dry else "mud_dark")
	ellipse(mud, 29, 66, 9, 2, "mud_light" if dry else "mud_mid")
	_speckle(mud, {"mud": ["mud_mid", "mud_dark"], "mud_dark": ["mud", "mud_dark"], "mud_mid": ["mud_light", "mud"],
		"mud_dry": ["mud_light", "mud"], "mud_light": ["mud_dry", "mud_mid"]})
	if not dry:
		# Reflexos de lama molhada (luz da direita).
		for r in [[35, 38, 66], [39, 40, 68], [24, 26, 69]]:
			for x in range(r[0], r[1] + 1):
				px(mud, x, r[2], "mud_light")
	put(layer, mud)
	# Pedrinhas na borda da poça.
	var stones := part()
	for s in [[14, 66], [46, 69], [20, 70], [42, 63], [51, 66]]:
		px(stones, s[0], s[1], "stone")
		px(stones, s[0] + 1, s[1], "stone_light")
		px(stones, s[0], s[1] + 1, "stone_dark")
		px(stones, s[0] + 1, s[1] + 1, "stone_shadow")
	put(layer, stones)
	var moss := part()
	for x in range(11, 54):
		if hsh(x, 3, 7) % 3 != 0:
			px(moss, x, 62 + (hsh(x, 1, 2) % 2), "moss" if x < 40 else "moss_mid")
		if hsh(x, 9, 4) % 4 == 0:
			px(moss, x, 72, "moss_dark")
	put(layer, moss, "")
	if not dry:
		# Bolhas da lama (sobem e estouram por quadro).
		var bub := part()
		var bx: Array = [[22, 69], [40, 68], [26, 68]][f]
		ring(bub, bx[0], bx[1], 1, 1, "mud_light")
		put(layer, bub, "")
	var reeds := part()
	for r in [[12, 58, 66], [15, 55, 65], [50, 57, 66], [53, 60, 67]]:
		# Juncos balançam junto com as penas (o topo vai 1px pro lado no quadro 1).
		var top_dx: int = (1 if f == 1 else 0) if not dry else (2 if r[0] > 32 else -2)
		line(reeds, r[0] + top_dx, r[1], r[0] + (1 if r[0] > 32 else -1), r[2], "reed")
		px(reeds, r[0] + top_dx, r[1], "reed_light")
		px(reeds, r[0] + top_dx, r[1] - 1, "mud_light")
	put(layer, reeds)


# Textura salpicada: troca alguns pixels (por hash, estável entre quadros) por um
# tom mais claro ou mais escuro do mesmo material. `swaps` = {key: [claro, escuro]}.
func _speckle(im: Image, swaps: Dictionary) -> void:
	for y in H:
		for x in W:
			var c := im.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			for key in swaps:
				if c.is_equal_approx(col(key)):
					if hsh(x, y, 13) % 7 == 0:
						px(im, x, y, swaps[key][0])
					elif hsh(x, y, 29) % 9 == 0:
						px(im, x, y, swaps[key][1])
					break


# Veios da madeira (riscos verticais de 2-3px, mais escuros no lado da sombra,
# mais claros no da luz), dois nós e entalhes.
func _wood_grain(im: Image) -> void:
	for y in range(24, 66):
		for x in range(30, 35):
			if im.get_pixel(x, y).a <= 0.0:
				continue
			var h := hsh(x, y / 3, 5)
			if h % 5 == 0:
				px(im, x, y, "wood_dark" if x <= 32 else "wood")
			elif h % 11 == 0 and x >= 32:
				px(im, x, y, "wood_pale" if x == 34 else "wood_tip")
	for k in [Vector2i(32, 45), Vector2i(31, 56)]:
		px(im, k.x, k.y, "wood_dark")
		px(im, k.x + 1, k.y, "wood_dark")
		px(im, k.x, k.y - 1, "wood")
		px(im, k.x + 1, k.y + 1, "wood_tip")
	for y in [38, 52, 60]:
		px(im, 31, y, "wood_dark")
		px(im, 32, y, "wood")


# Crânio com chifres curvos, centrado em (cx, cy) (cy = centro da caixa craniana).
func _skull(cx: int, cy: int, both_horns := true) -> Image:
	var skull := part()
	ellipse(skull, cx, cy, 9, 8, "mask")
	rect(skull, cx - 5, cy + 4, 11, 5, "mask")
	poly(skull, [Vector2(cx - 8, cy - 4), Vector2(cx - 16, cy - 8), Vector2(cx - 18, cy - 15), Vector2(cx - 13, cy - 10), Vector2(cx - 7, cy - 7)], "mask")
	if both_horns:
		poly(skull, [Vector2(cx + 8, cy - 4), Vector2(cx + 16, cy - 8), Vector2(cx + 18, cy - 15), Vector2(cx + 13, cy - 10), Vector2(cx + 7, cy - 7)], "mask")
	ramp(skull, ["bone_dark", "bone", "bone", "bone_light"])
	return skull


# Órbitas, narinas (2 furinhos, como o Rafa marcou) e dentes.
func _face(det: Image, cx: int, cy: int, eye_key: String) -> void:
	rect(det, cx - 5, cy - 2, 4, 4, "mud_dark")
	rect(det, cx + 2, cy - 2, 4, 4, "mud_dark")
	px(det, cx - 1, cy + 3, "mud_dark")
	px(det, cx + 2, cy + 3, "mud_dark")
	for x in range(cx - 4, cx + 5, 2):
		px(det, x, cy + 8, "bone_dark")
	for e in [Vector2i(cx - 4, cy - 1), Vector2i(cx + 3, cy - 1)]:
		px(det, e.x, e.y, eye_key)
		px(det, e.x + 1, e.y, eye_key)


func _draw_totem(layers: Array, f: int) -> void:
	_puddle(layers[0], f)
	# Raízes do cajado abrindo na lama.
	var roots := part()
	line(roots, 30, 62, 25, 67, "wood")
	line(roots, 31, 63, 28, 69, "wood_dark")
	line(roots, 34, 62, 39, 67, "wood_light")
	line(roots, 33, 63, 36, 69, "wood")
	put(layers[1], roots)
	var stick := part()
	rect(stick, 30, 24, 5, 42, "mask")
	px(stick, 29, 40, "mask")
	px(stick, 35, 50, "mask")
	ramp(stick, ["wood_dark", "wood", "wood_light", "wood_tip"])
	_wood_grain(stick)
	put(layers[1], stick)
	put(layers[1], _skull(32, 20))
	var det := part()
	_face(det, 32, 20, "eye_off")
	# Amarração de fibra prendendo o crânio no cajado.
	for x in range(29, 36):
		px(det, x, 30, "reed" if x % 2 == 0 else "reed_light")
		px(det, x, 31, "moss_dark" if x % 2 == 0 else "reed")
	# Cipós enrolando o cajado.
	for y in range(30, 64, 4):
		px(det, 30, y, "moss_mid")
		px(det, 31, y + 1, "moss_light")
		px(det, 34, y + 2, "moss")
	# Penas penduradas balançando (a ponta vai 1px pro lado no quadro 1).
	var sway: int = 1 if f == 1 else 0
	line(det, 24, 26, 22 + sway, 36, "feather")
	px(det, 22 + sway, 37, "feather_light")
	line(det, 41, 26, 43 + sway, 35, "feather")
	px(det, 43 + sway, 36, "feather_light")
	put(layers[2], det, "")
	# Fiapo de miasma subindo do topo do crânio (sobe 1px por quadro).
	var wisp := part()
	var wy: int = 9 - f
	px(wisp, 31, wy + 2, "gas")
	px(wisp, 32, wy, "gas_light")
	px(wisp, 31 + (f % 2), wy - 2, "gas")
	for y in H:
		for x in W:
			var c := wisp.get_pixel(x, y)
			if c.a > 0.0:
				c.a = 0.55
				wisp.set_pixel(x, y, c)
	put(layers[3], wisp, "")


# Escombro: cajado partido, crânio caído na lama sem um chifre, penas no chão.
func _draw_broken(layers: Array) -> void:
	_puddle(layers[0], 0, true)
	var stick := part()
	rect(stick, 30, 46, 5, 20, "mask")
	# Topo lascado.
	clear(stick, 30, 46)
	clear(stick, 31, 46)
	clear(stick, 30, 47)
	clear(stick, 34, 46)
	ramp(stick, ["wood_dark", "wood", "wood_light", "wood_tip"])
	put(layers[1], stick)
	# Pedaço do cajado caído atrás, inclinado.
	var piece := part()
	line(piece, 38, 63, 48, 57, "wood")
	line(piece, 38, 64, 48, 58, "wood_dark")
	put(layers[1], piece)
	var skull := _skull(20, 59, false)
	put(layers[2], skull)
	var det := part()
	_face(det, 20, 59, "mud_dark")
	# Rachadura no crânio.
	line(det, 23, 52, 25, 56, "bone_dark")
	px(det, 26, 57, "bone_dark")
	# Chifre partido largado do outro lado e penas na lama.
	line(det, 44, 66, 49, 63, "bone")
	px(det, 50, 62, "bone_dark")
	line(det, 12, 66, 16, 68, "feather")
	line(det, 39, 69, 43, 70, "feather")
	px(det, 44, 70, "feather_light")
	put(layers[3], det, "")


# Só os olhos acesos (o jogo sobe o alpha disto conforme o totem carrega).
func _eyes_overlay() -> Image:
	var im := part()
	for e in EYES:
		# 2px por olho (o Rafa achou 2x2 grande demais).
		px(im, e.x, e.y, "eye")
		px(im, e.x + 1, e.y, "eye_hot")
	return im


func _recolored_smoke() -> Image:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://assets/enemies/duskrose/duskrose-Sheet.png"))
	sheet.convert(Image.FORMAT_RGBA8)
	var out := sheet.get_region(Rect2i(80, 0, 120, 40))
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var key: String = c.to_html(false)
			if SMOKE_RECOLOR.has(key):
				var n := Color.html(SMOKE_RECOLOR[key])
				n.a = c.a
				out.set_pixel(x, y, n)
	return out


func _review_sheet(frames: Array, eyes: Image, smoke: Image, path: String) -> void:
	# Linha 1: idle 0..2 + quebrado; linha 2: idle com olhos acesos + miasma por cima.
	var sheet := Image.create(W * 4, H * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.html("5a4b5e"))
	for f in 4:
		sheet.blend_rect(_flatten(frames[f]), Rect2i(0, 0, W, H), Vector2i(W * f, 0))
	for f in 3:
		sheet.blend_rect(_flatten(frames[f]), Rect2i(0, 0, W, H), Vector2i(W * f, H))
		sheet.blend_rect(eyes, Rect2i(0, 0, W, H), Vector2i(W * f, H))
	var puff := smoke.get_region(Rect2i(0, 0, 40, 40))
	for y in 40:
		for x in 40:
			var c := puff.get_pixel(x, y)
			c.a *= 0.55
			puff.set_pixel(x, y, c)
	sheet.blend_rect(puff, Rect2i(0, 0, 40, 40), Vector2i(W * 3 + 12, H + 30))
	sheet.resize(sheet.get_width() * 4, sheet.get_height() * 4, Image.INTERPOLATE_NEAREST)
	sheet.save_png(path)
