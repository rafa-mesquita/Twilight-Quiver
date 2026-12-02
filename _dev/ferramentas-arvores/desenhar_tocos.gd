extends SceneTree

# Gera os tocos das árvores quebradas (48x17, mesmo enquadramento do Trunk:
# offset -24,-11 na cena). Os dois tipos têm o mesmo tronco; muda só a cor das
# folhas caídas (cor da copa). Saída: assets/props/arvore toco.png e
# arvore 2 toco.png + prévia em user-dir passado como 1º arg (opcional).
#   G --headless --path . -s _dev/ferramentas-arvores/desenhar_tocos.gd -- <pasta_previa>

const W := 48
const H := 17
const BARK := Color("3e1d17")
const BARK_LIT := Color("4b1f17")
const WOOD := Color("8b5a3c")
const WOOD_RING := Color("6a3d28")

const VARIANTS := [
	{"out": "res://assets/props/arvore toco.png", "src": "res://assets/props/arvore idle-Sheet.png",
		"leaf_dark": Color("45283c"), "leaf": Color("5c3851")},
	{"out": "res://assets/props/arvore 2 toco.png", "src": "res://assets/props/arvore 2 idle-Sheet.png",
		"leaf_dark": Color("1a1a36"), "leaf": Color("31304f")},
]

# Linhas do toco, x absoluto (0..47) e y do frame (0..16). C=casca, D=casca clara,
# L=madeira exposta, M=anel da madeira, A=folha escura, B=folha clara.
const ROWS := {
	2: [[22, "D"]],
	3: [[22, "DC"], [26, "L"]],
	4: [[22, "DLMLLD"]],
	5: [[22, "DMLLMLD"]],
	6: [[22, "DCCCCCC"]],
	7: [[21, "DDCDDCDC"]],
	8: [[21, "DDCCCCDC"]],
	9: [[15, "BA"], [20, "DDDCCCDDC"]],
	10: [[14, "ABA"], [20, "DDCCCDDDCC"], [32, "B"]],
	11: [[15, "A"], [18, "CCCCC"], [24, "CCDDDCCC"], [33, "BA"]],
	12: [[13, "D"], [16, "CCCDCC"], [24, "CCD"], [28, "B"], [31, "CC"], [34, "A"]],
	13: [[19, "DC"], [22, "BA"], [25, "CC"], [30, "D"]],
	14: [[25, "D"]],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var preview_dir: String = args[0] if args.size() > 0 else ""
	var stumps: Array = []
	for v in VARIANTS:
		var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var pal := {"C": BARK, "D": BARK_LIT, "L": WOOD, "M": WOOD_RING, "A": v["leaf_dark"], "B": v["leaf"]}
		for y in ROWS:
			for seg in ROWS[y]:
				var x0: int = seg[0]
				var s: String = seg[1]
				for i in s.length():
					img.set_pixel(x0 + i, y, pal[s[i]])
		img.save_png(ProjectSettings.globalize_path(v["out"]))
		print("salvo ", v["out"])
		stumps.append(img)
	if preview_dir != "":
		_preview(stumps, preview_dir)
	quit()


# Prévia: por tipo, árvore inteira vs toco, nas escalas 1.0 / 1.3 / 1.69, ampliado 4x.
func _preview(stumps: Array, dir: String) -> void:
	const Z := 4
	var scales := [1.0, 1.3, 1.69]
	var cell_w := 90
	var cell_h := 110
	var out := Image.create(cell_w * 6 * Z, cell_h * 2 * Z, false, Image.FORMAT_RGBA8)
	out.fill(Color("3b4a3a"))
	for vi in VARIANTS.size():
		var sheet := Image.load_from_file(ProjectSettings.globalize_path(VARIANTS[vi]["src"]))
		var tree := Image.create(48, 64, false, Image.FORMAT_RGBA8)
		tree.blit_rect(sheet, Rect2i(0, 0, 48, 64), Vector2i.ZERO)
		# Origem da árvore no frame 48x64: trunk row 11 (y=58), x=24. Toco: y=11, x=24.
		for si in scales.size():
			var sc: float = scales[si]
			for k in 2:
				var src: Image = tree if k == 0 else stumps[vi]
				var oy: int = 58 if k == 0 else 11
				var cx := (si * 2 + k) * cell_w + cell_w / 2
				var cy := vi * cell_h + cell_h - 15
				var dst := src.duplicate() as Image
				dst.resize(int(round(src.get_width() * sc)), int(round(src.get_height() * sc)), Image.INTERPOLATE_NEAREST)
				var px := cx - int(round(24 * sc))
				var py := cy - int(round(oy * sc))
				var big := dst.duplicate() as Image
				big.resize(dst.get_width() * Z, dst.get_height() * Z, Image.INTERPOLATE_NEAREST)
				out.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i(px * Z, py * Z))
	out.save_png(dir.path_join("previa_tocos.png"))
	print("previa ", dir.path_join("previa_tocos.png"))
