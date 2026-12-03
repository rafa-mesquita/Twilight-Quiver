extends SceneTree

# Gera o ícone 32x32 do contador da Chuva de Flechas (HUD), no estilo dos
# contadores do Gráviton/Repulsor (quadrado com borda), mas em tons claros/cinza
# neutros pra aceitar a tinta do elemental via self_modulate. Sem contorno escuro
# uniforme: a borda é só um tom mais escuro do próprio fundo.
# Uso: godot --headless --path . -s res://_dev/ferramentas-ui/desenhar_icone_chuva.gd
# Também grava a prévia ampliada (8x) com o ícone sem tinta e com cada cor do elemental.

const BORDER := Color("a9a9a7")
const BG := Color("d4d4d4")
const SHAFT := Color("575757")
const HEAD := Color("4a4a4a")
const FEATHER := Color("ffffff")
const DUST := Color("ffffff")

const RAIN_ICON_COLORS := {
	"fire": Color(1.0, 0.55, 0.2), "ice": Color(0.55, 0.85, 1.0), "curse": Color(0.72, 0.38, 1.0),
	"chain": Color(1.0, 0.92, 0.4), "stone": Color("a8a29a"), "tide": Color("5ab4e6"),
	"none": Color("c98a5e"),
}


func _base() -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	for i in 32:
		for p in [Vector2i(i, 0), Vector2i(i, 31), Vector2i(0, i), Vector2i(31, i)]:
			img.set_pixelv(p, BORDER)
	return img


func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x > 0 and x < 31 and y > 0 and y < 31:
		img.set_pixel(x, y, c)


# Flecha caindo, ponta pra baixo, levemente inclinada (rabo à esquerda-cima).
func _arrow(img: Image, tip_x: int, tip_y: int, length: int) -> void:
	for i in length:
		var y: int = tip_y - i
		var x: int = tip_x - int(i / 4)
		_put(img, x, y, SHAFT)
	# Ponta: triângulo pequeno logo acima da tip.
	_put(img, tip_x, tip_y, HEAD)
	_put(img, tip_x, tip_y - 1, HEAD)
	_put(img, tip_x - 1, tip_y - 1, HEAD)
	_put(img, tip_x + 1, tip_y - 1, HEAD)
	_put(img, tip_x - 1, tip_y - 2, HEAD)
	_put(img, tip_x + 1, tip_y - 2, HEAD)
	# Penas no rabo (claras).
	var tx: int = tip_x - int((length - 1) / 4)
	var ty: int = tip_y - (length - 1)
	for d in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-2, -2), Vector2i(2, -2), Vector2i(-1, 0), Vector2i(1, 0)]:
		_put(img, tx + d.x, ty + d.y, FEATHER)


func _icon() -> Image:
	var img := _base()
	# Três flechas de alturas diferentes (chuva), a do meio mais baixa.
	_arrow(img, 9, 19, 13)
	_arrow(img, 17, 25, 15)
	_arrow(img, 25, 17, 11)
	# Respingos no chão (pontinhos claros) embaixo das flechas que já chegam.
	for p in [Vector2i(7, 22), Vector2i(11, 22), Vector2i(15, 28), Vector2i(19, 28), Vector2i(23, 20), Vector2i(27, 20)]:
		_put(img, p.x, p.y, DUST)
	return img


func _tinted(src: Image, col: Color) -> Image:
	var out := src.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var c: Color = out.get_pixel(x, y)
			out.set_pixel(x, y, Color(c.r * col.r, c.g * col.g, c.b * col.b, c.a))
	return out


func _initialize() -> void:
	var img := _icon()
	img.save_png(ProjectSettings.globalize_path("res://assets/Hud/skillsIcons/arrow_rain_counter.png"))
	# Prévia: 8 ícones lado a lado (sem tinta + 7 cores), 8x nearest.
	var cols: Array = [Color.WHITE]
	for k in RAIN_ICON_COLORS:
		cols.append(RAIN_ICON_COLORS[k])
	var sheet := Image.create(32 * cols.size() + 4 * (cols.size() + 1), 40, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("1c1c1c"))
	for i in cols.size():
		sheet.blit_rect(_tinted(img, cols[i]), Rect2i(0, 0, 32, 32), Vector2i(4 + i * 36, 4))
	sheet.resize(sheet.get_width() * 8, sheet.get_height() * 8, Image.INTERPOLATE_NEAREST)
	sheet.save_png(ProjectSettings.globalize_path("res://_dev/ferramentas-ui/icone_chuva_previa.png"))
	print("ok: arrow_rain_counter.png + previa")
	quit(0)
