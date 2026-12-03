extends SceneTree

# Cogumelo venenoso da Capivara Joe.
# Gera:
#   assets/aliados/Capivara Joe/miasma do cogumelo.png   fumaça do Totem recolorida em roxo
#   assets/aliados/Capivara Joe/cogumelo venenoso.png     3 quadros 32x32 (opção escolhida)
# O cogumelo venenoso parte dos quadros do cogumelo normal (mesma silhueta, mesmo
# caule), troca o vermelho do chapéu por roxo e apaga as bolinhas creme, pintando
# outro padrão por cima (só dentro do chapéu).
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-ui/desenhar_cogumelo_venenoso.gd" -- [opcao A|B|C] [previa.png]
#   sem opção: gera as 3 numa folha de prévia (não mexe no asset do cogumelo).

const SHEET := "res://assets/aliados/Capivara Joe/Sprite-capivara-joe-Sheet.png"
const MIASMA_SRC := "res://assets/estruturas/miasma do totem.png"
const OUT_DIR := "res://assets/aliados/Capivara Joe/"
const ROW_Y := 64
const FRAMES := 3

# Miasma verde do Totem -> roxo do veneno.
const MIASMA_RECOLOR := {"4f8a3c": "8a3fc0", "8cc95a": "b877ea", "c6eda0": "e6c4ff"}

# Cores originais do cogumelo.
const C_OUT := "803244"   # contorno/sombra do chapéu
const C_CAP := "a34157"   # chapéu
const C_SPOT_A := "f6decd" # bolinha (sombra)
const C_SPOT_B := "ffede4" # bolinha
const C_STEM := "a3948c"
const C_STEM_L := "cab5aa"
const C_STEM_SH := "58232f"

const OPTIONS := {
	# A: bolinhas tóxicas verde-limão, menores e espalhadas.
	"A": {
		"out": "3e1b5e", "cap": "6a3496", "sheen": "8e5cc0",
		"stem": "8e8299", "stem_l": "bdb0c8", "stem_sh": "2a1838",
		"spots": [
			# [x, y, cor] em coordenadas do quadro 0
			[15, 16, "a6e25a"], [16, 16, "a6e25a"], [15, 17, "a6e25a"], [16, 17, "6fa83c"], [15, 15, "e6ffb8"],
			[11, 18, "a6e25a"], [11, 19, "6fa83c"],
			[20, 17, "a6e25a"], [21, 17, "a6e25a"], [20, 18, "6fa83c"],
			[18, 20, "a6e25a"], [13, 20, "a6e25a"], [19, 14, "a6e25a"], [8, 20, "a6e25a"],
		],
	},
	# B (escolhida): anéis lilás, nas cores da roupa do mago (mage-Sheet.png).
	"B": {
		"out": "3d2f4e", "cap": "5b407b", "sheen": "745895",
		"stem": "8e8299", "stem_l": "bdb0c8", "stem_sh": "392a4b",
		"spots": [
			[15, 16, "dfc5e5"], [16, 16, "dfc5e5"], [17, 16, "dfc5e5"], [14, 17, "dfc5e5"], [18, 17, "dfc5e5"],
			[15, 18, "dfc5e5"], [16, 18, "dfc5e5"], [17, 18, "dfc5e5"], [16, 17, "e4b1f6"],
			[9, 19, "dfc5e5"], [10, 18, "dfc5e5"], [11, 19, "dfc5e5"], [10, 20, "dfc5e5"],
			[21, 15, "dfc5e5"], [20, 16, "dfc5e5"], [22, 16, "dfc5e5"], [21, 17, "dfc5e5"],
			[20, 20, "dfc5e5"], [13, 14, "dfc5e5"],
		],
	},
	# C: listras diagonais escuras + 3 gotas verde-ácido, chapéu magenta-roxo.
	"C": {
		"out": "3f1650", "cap": "7a2f8f", "sheen": "9c55b0",
		"stem": "8e8299", "stem_l": "bdb0c8", "stem_sh": "2a1838",
		"stripes": "571f6c",
		"spots": [
			[16, 16, "9fe36a"], [16, 17, "5f9e3a"],
			[11, 19, "9fe36a"], [11, 20, "5f9e3a"],
			[20, 15, "9fe36a"], [20, 16, "5f9e3a"],
		],
	},
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var sheet: Image = (load(SHEET) as Texture2D).get_image()
	sheet.decompress()
	_save(_recolor_miasma(), "miasma do cogumelo.png")
	if args.size() > 0 and OPTIONS.has(args[0]):
		var strip := _poison_strip(sheet, OPTIONS[args[0]])
		_save(strip, "cogumelo venenoso.png")
		if args.size() > 1:
			_preview(sheet, [strip], args[1])
		print("cogumelo venenoso gerado (opção ", args[0], ")")
	else:
		var strips: Array = []
		for k in ["A", "B", "C"]:
			strips.append(_poison_strip(sheet, OPTIONS[k]))
		if args.size() > 0:
			_preview(sheet, strips, args[args.size() - 1])
		print("prévia das opções gerada")
	quit()


func _save(img: Image, name: String) -> void:
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + name))


func _recolor_miasma() -> Image:
	var src: Image = (load(MIASMA_SRC) as Texture2D).get_image()
	src.decompress()
	var out := src.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var key := c.to_html(false)
			if MIASMA_RECOLOR.has(key):
				var n := Color.html(MIASMA_RECOLOR[key])
				n.a = c.a
				out.set_pixel(x, y, n)
	return out


func _poison_strip(sheet: Image, opt: Dictionary) -> Image:
	var strip := Image.create(32 * FRAMES, 32, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		var fr := sheet.get_region(Rect2i(f * 32, ROW_Y, 32, 32))
		fr.convert(Image.FORMAT_RGBA8)
		_paint_frame(fr, opt)
		strip.blit_rect(fr, Rect2i(0, 0, 32, 32), Vector2i(f * 32, 0))
	return strip


func _paint_frame(fr: Image, opt: Dictionary) -> void:
	# Topo do chapéu (1ª linha com pixel) — o padrão acompanha a respiração.
	var top: int = 0
	for y in 32:
		var found := false
		for x in 32:
			if fr.get_pixel(x, y).a > 0.1:
				found = true
				break
		if found:
			top = y
			break
	var dy: int = top - 12
	# Máscara do miolo do chapéu (onde pode pintar padrão): chapéu + bolinhas.
	var inside := {}
	for y in 32:
		for x in 32:
			var c := fr.get_pixel(x, y)
			if c.a < 0.1:
				continue
			var k := c.to_html(false)
			if k == C_CAP or k == C_SPOT_A or k == C_SPOT_B:
				inside[Vector2i(x, y)] = true
	# Recolore: contorno, chapéu, caule; bolinhas viram chapéu (brilho no alto-esquerda).
	for y in 32:
		for x in 32:
			var c := fr.get_pixel(x, y)
			if c.a < 0.1:
				continue
			var k := c.to_html(false)
			var n := ""
			match k:
				C_OUT: n = opt["out"]
				C_CAP: n = opt["cap"]
				C_SPOT_A, C_SPOT_B:
					n = opt["sheen"] if (x <= 14 and y <= top + 3) else opt["cap"]
				C_STEM: n = opt["stem"]
				C_STEM_L: n = opt["stem_l"]
				C_STEM_SH: n = opt["stem_sh"]
			if n != "":
				fr.set_pixel(x, y, Color.html(n))
	if opt.has("stripes"):
		for p in inside:
			var v: Vector2i = p
			if posmod(v.x + v.y - dy, 4) == 0:
				fr.set_pixelv(v, Color.html(opt["stripes"]))
	for s in opt["spots"]:
		var v := Vector2i(int(s[0]), int(s[1]) + dy)
		if inside.has(v):
			fr.set_pixelv(v, Color.html(String(s[2])))


# Folha de prévia 6x: cogumelo normal, o roxo de hoje (filtro) e as opções.
func _preview(sheet: Image, strips: Array, out_path: String) -> void:
	const Z := 6
	var bg := Color("4f7a3c")
	var cols: int = 2 + strips.size()
	var img := Image.create(cols * 32 * Z, FRAMES * 32 * Z, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	var normal := Image.create(32 * FRAMES, 32, false, Image.FORMAT_RGBA8)
	normal.blit_rect(sheet, Rect2i(0, ROW_Y, 32 * FRAMES, 32), Vector2i.ZERO)
	normal.convert(Image.FORMAT_RGBA8)
	var tinted := normal.duplicate() as Image
	var tint := Color(0.78, 0.45, 0.95, 1.0)
	for y in tinted.get_height():
		for x in tinted.get_width():
			var c := tinted.get_pixel(x, y)
			tinted.set_pixel(x, y, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a))
	var all: Array = [normal, tinted] + strips
	for ci in all.size():
		var st: Image = all[ci]
		for f in FRAMES:
			for y in 32:
				for x in 32:
					var c := st.get_pixel(f * 32 + x, y)
					if c.a < 0.1:
						continue
					for yy in Z:
						for xx in Z:
							img.set_pixel((ci * 32 + x) * Z + xx, (f * 32 + y) * Z + yy, c)
	img.save_png(out_path)
