extends SceneTree

# Desenha as cartas da loja (65x17) das estruturas novas no molde da carta da
# Torre de Flechas (estrutura card placeholder.png): moldura de 2 anéis na cor
# escura do tema, fundo claro, ícone-silhueta à esquerda em 2 tons do tema e um
# "pip" embaixo. Cada carta é monocromática (sem contorno preto — regra de arte do
# jogo). Exporta PNG (o que a loja carrega) + .aseprite (camadas Fundo/Ícone).
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/desenhar_cartas.gd"

const AsepriteWriter = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const OUT_DIR := "res://assets/Hud/shop/estrutura/"
const REVIEW := "res://_dev/ferramentas-estruturas/revisao_cartas.png"
const W := 65
const H := 17

# Tema = [a (mais escuro: anel externo, ícone e texto), b (anel interno),
#         c (fundo), d (tom do ícone, entre c e a)]. A Torre de Flechas (placeholder)
# usa 392c0e / 5c481a / 8a6f30 / 80621e.
const THEMES := {
	"lightning_obelisk": ["3a3216", "7a6820", "d6bd55", "b39a38"],
	"thorn_barricade": ["1e3822", "3b6634", "79a35a", "5c8846"],
	"war_banner": ["2a163f", "4d2b70", "9474c2", "7353a3"],
	"frost_tower": ["173c5e", "3478a6", "a7e0f2", "73bfe0"],
	"healing_fountain": ["143d69", "2d68a8", "6fa6df", "5089c8"],
	"swamp_totem": ["2b3318", "56602a", "a3ad5e", "7d8a3e"],
}

# Ícones 12x12 (canto sup. esq. em (4, 3)). "a" = tom escuro, "d" = tom do ícone.
const ICONS := {
	"lightning_obelisk": [
		"......d.....",
		".....ddd....",
		"......d.....",
		".....aaa....",
		".....ada....",
		".....aaa....",
		"....aadaa...",
		"....aaaaa...",
		"....aadaa...",
		"....aaaaa...",
		"...aaaaaaa..",
		"..aaaaaaaaa.",
	],
	"thorn_barricade": [
		"............",
		"..d....d....",
		".a........a.",
		".aaa..aaadad",
		".aaa.daaaaaa",
		"daaadaaaaaaa",
		"aaaaaaaadaaa",
		"aadaaaaaaaaa",
		"aaaaaaaaaaaa",
		"aaaaadaaaaaa",
		"aaaaaaaaaaaa",
		"aaaaaaaaaaaa",
	],
	"war_banner": [
		"...d........",
		"..aaaaaaaa..",
		"...aaaaaaa..",
		"...aadddaa..",
		"...aaddaaa..",
		"...aadddaa..",
		"...aaaaaaa..",
		"...aaa.aaa..",
		"...a........",
		"...a........",
		"..aaa.......",
		".aaaaa......",
	],
	"frost_tower": [
		".....d......",
		"....dad.....",
		"..d.dad.d...",
		".dadaaadad..",
		".daaaaaaad..",
		".aaaaaaaaa..",
		"..aaaaaaa...",
		"..adaadaa...",
		"..aaaaaaa...",
		"..aadadaa...",
		".aaaaaaaaa..",
		"aaaaaaaaaaa.",
	],
	"healing_fountain": [
		".....d......",
		"....d.d.....",
		"...aaaaa....",
		"....aaa.....",
		"..d..a..d...",
		"..d..a..d...",
		"..d.aaa.d...",
		"aaaaaaaaaaa.",
		".a........a.",
		"aaaaaaaaaaa.",
		".aaaaaaaaa..",
		"............",
	],
	"swamp_totem": [
		"a..........a",
		".a........a.",
		"..aa.aa.aa..",
		"...aaaaaa...",
		"..aa.aa.aa..",
		"..aaaaaaaa..",
		"...aaaaaa...",
		"....aaaa....",
		".....dd.....",
		".....dd.....",
		"..d..dd..d..",
		".aaaaaaaaaa.",
	],
}

const ICON_ORIGIN := Vector2i(4, 3)
const PIP := Vector2i(35, 12)  # marquinha do nível, igual ao placeholder


func _initialize() -> void:
	var rows: Array[Image] = []
	# Com ids como argumento (-- swamp_totem), gera só essas (não sobrescreve as retocadas).
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for id in THEMES:
		if not only.is_empty() and not only.has(id):
			continue
		var theme: Array = THEMES[id]
		var bg := _frame(theme)
		var icon := _icon(id, theme)
		var flat := bg.duplicate() as Image
		flat.blend_rect(icon, Rect2i(0, 0, W, H), Vector2i.ZERO)
		flat.save_png(ProjectSettings.globalize_path(OUT_DIR + id + ".png"))
		var err := AsepriteWriter.write(ProjectSettings.globalize_path(OUT_DIR + id + ".aseprite"), W, H,
			["Fundo", "Ícone"], [[bg, icon]], [])
		print(id, " -> ", "OK" if err == OK else "ERRO %d" % err)
		rows.append(flat)
	_review(rows)
	print("cartas geradas")
	quit()


func _frame(theme: Array) -> Image:
	var a := Color.html(theme[0])
	var b := Color.html(theme[1])
	var c := Color.html(theme[2])
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	# Fundo + anéis no mesmo desenho do placeholder (cantos arredondados de 1px).
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var corner := (x == 1 or x == W - 2) and (y == 1 or y == H - 2)
			if corner:
				continue
			var outer := x == 1 or x == W - 2 or y == 1 or y == H - 2
			var inner := x == 2 or x == W - 3 or y == 2 or y == H - 3
			im.set_pixel(x, y, a if outer else (b if inner else c))
	im.set_pixel(PIP.x, PIP.y, a)
	im.set_pixel(PIP.x + 1, PIP.y, a)
	return im


func _icon(id: String, theme: Array) -> Image:
	var a := Color.html(theme[0])
	var d := Color.html(theme[3])
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var rows: Array = ICONS[id]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == "a":
				im.set_pixel(ICON_ORIGIN.x + x, ICON_ORIGIN.y + y, a)
			elif ch == "d":
				im.set_pixel(ICON_ORIGIN.x + x, ICON_ORIGIN.y + y, d)
	return im


func _review(rows: Array[Image]) -> void:
	# Placeholder da Torre de Flechas em cima, depois as 5 cartas novas (8x).
	var ph := Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + "estrutura card placeholder.png"))
	ph.convert(Image.FORMAT_RGBA8)
	var sheet := Image.create(W, (H + 2) * (rows.size() + 1), false, Image.FORMAT_RGBA8)
	sheet.fill(Color.html("1a1030"))
	sheet.blend_rect(ph, Rect2i(0, 0, W, H), Vector2i.ZERO)
	for i in rows.size():
		sheet.blend_rect(rows[i], Rect2i(0, 0, W, H), Vector2i(0, (H + 2) * (i + 1)))
	sheet.resize(sheet.get_width() * 8, sheet.get_height() * 8, Image.INTERPOLATE_NEAREST)
	sheet.save_png(ProjectSettings.globalize_path(REVIEW))
