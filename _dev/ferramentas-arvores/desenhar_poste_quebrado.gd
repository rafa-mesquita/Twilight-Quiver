extends SceneTree

# Gera o poste quebrado (32x64, mesmo enquadramento do poste.png: offset
# -16,-64). Mantém a base do poste original (linhas 49-63), quebra o topo em
# lascas com madeira exposta e espalha cacos da lâmpada e lascas no chão.
#   G --headless --path . -s _dev/ferramentas-arvores/desenhar_poste_quebrado.gd -- <pasta_previa>

const SRC := "res://assets/obecjts map/poste.png"
const OUT := "res://assets/obecjts map/poste quebrado.png"
const KEEP_FROM := 49
const PAL := {
	"A": Color("4b1f17"), "B": Color("3e1d17"), "C": Color("28120e"),
	"L": Color("8b5a3c"), "M": Color("6a3d28"),
	"E": Color("e2cbbb"), "F": Color("fff2c0"), "G": Color("7c595c"),
}
# Topo quebrado + destroços, x/y absolutos no frame 32x64.
const ROWS := {
	44: [[8, "B"]],
	45: [[7, "BA"], [12, "L"]],
	46: [[7, "BAL"], [11, "MA"]],
	47: [[7, "BLMLLA"]],
	48: [[7, "BMLLMA"]],
	57: [[20, "G"]],
	58: [[21, "G"]],
	59: [[19, "E"], [22, "G"]],
	60: [[16, "F"], [23, "E"]],
	61: [[17, "EF"], [21, "F"]],
	62: [[3, "AB"], [19, "E"], [24, "F"]],
	63: [[2, "B"], [15, "E"], [18, "F"]],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	src.convert(Image.FORMAT_RGBA8)
	var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.blit_rect(src, Rect2i(0, KEEP_FROM, 32, 64 - KEEP_FROM), Vector2i(0, KEEP_FROM))
	for y in ROWS:
		for seg in ROWS[y]:
			var s: String = seg[1]
			for i in s.length():
				img.set_pixel(int(seg[0]) + i, y, PAL[s[i]])
	img.save_png(ProjectSettings.globalize_path(OUT))
	print("salvo ", OUT)
	if args.size() > 0:
		var Z := 8
		var out := Image.create(64 * Z + 16, 64 * Z, false, Image.FORMAT_RGBA8)
		out.fill(Color("3b4a3a"))
		for k in 2:
			var im: Image = (src if k == 0 else img).duplicate()
			im.resize(32 * Z, 64 * Z, Image.INTERPOLATE_NEAREST)
			out.blend_rect(im, Rect2i(0, 0, 32 * Z, 64 * Z), Vector2i(k * (32 * Z + 16), 0))
		out.save_png(String(args[0]).path_join("previa_poste.png"))
	quit()
