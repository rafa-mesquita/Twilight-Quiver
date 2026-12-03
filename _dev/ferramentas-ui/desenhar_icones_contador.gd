extends SceneTree

# Gera os ícones 32x32 do contador do HUD pro Gráviton e o Repulsor, no estilo de
# skillsIcons/perfurante.png e ricochete.png (quadrado com borda, desenho escuro),
# mas no CINZA das cartas do Gráviton/Repulsor (pedido do Rafa: cor da carta).
# Uso: godot --headless --path . -s res://_dev/ferramentas-ui/desenhar_icones_contador.gd
#   Repulsor: flecha cravada no centro + anéis (o de fora tracejado) — igual à carta.
#   Gráviton: núcleo escuro + anéis + 4 setinhas apontando PRO centro (puxa).

const BORDER := Color("91918f")
const BG := Color("b9b9b9")
const DARK := Color("616161")
const LIGHT := Color("ffffff")
const C := Vector2(15.5, 15.5)


func _base() -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	for i in 32:
		for p in [Vector2i(i, 0), Vector2i(i, 31), Vector2i(0, i), Vector2i(31, i)]:
			img.set_pixelv(p, BORDER)
	return img


func _ring(img: Image, r: float, col: Color, dashed: bool) -> void:
	for y in range(1, 31):
		for x in range(1, 31):
			var v := Vector2(x, y) - C
			if absf(v.length() - r) > 0.5:
				continue
			if dashed:
				var a := fposmod(rad_to_deg(v.angle()) + 360.0, 360.0)
				if int(a / 22.5) % 2 == 1:
					continue
			img.set_pixel(x, y, col)


func _line(img: Image, a: Vector2i, b: Vector2i, col: Color) -> void:
	var n: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in n + 1:
		var t: float = float(i) / float(maxi(n, 1))
		img.set_pixelv(Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t))), col)


func _repulsor() -> Image:
	var img := _base()
	_ring(img, 6.0, LIGHT, false)
	_ring(img, 11.0, LIGHT, true)
	# Flecha cravada no centro (diagonal, ponta pra cima-direita), como na carta.
	_line(img, Vector2i(8, 23), Vector2i(19, 12), DARK)
	for p in [Vector2i(17, 12), Vector2i(18, 12), Vector2i(19, 12), Vector2i(19, 13), Vector2i(19, 14), Vector2i(18, 11), Vector2i(20, 13)]:
		img.set_pixelv(p, DARK)
	# Penas no rabo.
	for p in [Vector2i(7, 22), Vector2i(9, 24), Vector2i(6, 23), Vector2i(8, 25)]:
		img.set_pixelv(p, DARK)
	return img


func _graviton() -> Image:
	var img := _base()
	_ring(img, 6.0, LIGHT, true)
	_ring(img, 11.0, LIGHT, false)
	# Núcleo escuro no centro.
	for y in range(13, 19):
		for x in range(13, 19):
			if (Vector2(x, y) - C).length() <= 2.3:
				img.set_pixel(x, y, DARK)
	# 4 setinhas nas diagonais apontando pro centro (puxa).
	for s: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var tip: Vector2i = Vector2i(16, 16) + s * 6
		if s.x < 0:
			tip.x -= 1
		if s.y < 0:
			tip.y -= 1
		_line(img, tip, tip + s * 4, DARK)
		img.set_pixelv(tip + Vector2i(s.x, 0), DARK)
		img.set_pixelv(tip + Vector2i(s.x * 2, 0), DARK)
		img.set_pixelv(tip + Vector2i(0, s.y), DARK)
		img.set_pixelv(tip + Vector2i(0, s.y * 2), DARK)
	return img


func _initialize() -> void:
	var out := "res://assets/Hud/skillsIcons/"
	var rep := _repulsor()
	var grav := _graviton()
	rep.save_png(ProjectSettings.globalize_path(out + "repulsor.png"))
	grav.save_png(ProjectSettings.globalize_path(out + "graviton.png"))
	print("ok: repulsor.png, graviton.png")
	quit(0)
