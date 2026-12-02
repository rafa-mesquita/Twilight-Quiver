extends SceneTree

# Carta do Repulsor (4 quadros 38x47, um por nível), no molde da carta do
# Gráviton: reaproveita a moldura de cada nível do Gráviton (cantos, enfeites e
# cor) e troca o miolo. No lugar do ímã: uma flecha cravada no centro e ondas
# saindo PRA FORA (o inverso das linhas do Gráviton, que entram no ímã).
# Versão aprovada pelo Rafa (2026-12-02).
# Exporta o PNG que o jogo carrega + o .aseprite (camadas Moldura/Ícone, 1 quadro
# por nível) pra retoque.
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-ui/desenhar_carta_repulsor.gd"

const AsepriteWriter = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const SRC := "res://assets/Hud/shop/upgrade/graviton/graviton card-Sheet.png"
const OUT_DIR := "res://assets/Hud/shop/upgrade/repulsor/"
const OUT_PNG := "repulsor card-Sheet.png"
const OUT_ASE := "repulsor card.aseprite"
const FW := 38
const FH := 47

# Paleta do Gráviton.
const A := Color("616161")  # escuro (moldura, flecha, pips)
const B := Color("91918f")  # médio
const C := Color("b9b9b9")  # fundo
const E := Color("848482")  # sombra
const I := Color("ffffff")  # ondas
const J := Color("e0e0e0")  # ondas fracas

# Miolo que é apagado e redesenhado (o resto é a moldura do Gráviton).
const IN_X0 := 3
const IN_X1 := 34
const IN_Y0 := 3
const IN_Y1 := 43

# Centro do impacto.
const CX := 19
const CY := 21


func _initialize() -> void:
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	src.convert(Image.FORMAT_RGBA8)
	var sheet := Image.create(FW * 4, FH, false, Image.FORMAT_RGBA8)
	var frames: Array = []
	for lv in range(1, 5):
		var frame := src.get_region(Rect2i((lv - 1) * FW, 0, FW, FH))
		var chrome := frame.duplicate() as Image
		# Apaga o miolo (ímã + linhas de campo) deixando o fundo claro.
		for y in range(IN_Y0, IN_Y1 + 1):
			for x in range(IN_X0, IN_X1 + 1):
				chrome.set_pixel(x, y, C)
		var icon := Image.create(FW, FH, false, Image.FORMAT_RGBA8)
		_draw_icon(icon, lv)
		var flat := chrome.duplicate() as Image
		flat.blend_rect(icon, Rect2i(0, 0, FW, FH), Vector2i.ZERO)
		sheet.blit_rect(flat, Rect2i(0, 0, FW, FH), Vector2i((lv - 1) * FW, 0))
		frames.append([chrome, icon])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	sheet.save_png(ProjectSettings.globalize_path(OUT_DIR + OUT_PNG))
	var tags := [{"name": "L1", "from": 0, "to": 0}, {"name": "L2", "from": 1, "to": 1},
		{"name": "L3", "from": 2, "to": 2}, {"name": "L4", "from": 3, "to": 3}]
	var err := AsepriteWriter.write(ProjectSettings.globalize_path(OUT_DIR + OUT_ASE), FW, FH,
		["Moldura", "Ícone"], frames, tags)
	print("png + aseprite -> ", "OK" if err == OK else "ERRO %d" % err)
	quit()


func _draw_icon(im: Image, lv: int) -> void:
	# Ondas: anéis tracejados ao redor do impacto. Mais anéis por nível.
	var rings: Array = [[6, I]]
	if lv >= 2:
		rings.append([10, I])
	if lv >= 3:
		rings.append([14, J])
	for r in rings:
		_ring(im, int(r[0]), r[1])
	# Rastros pra fora (inimigos sendo empurrados) a partir do L3; L4 mais longos
	# e escuros (dano).
	if lv >= 3:
		var col: Color = B if lv == 3 else A
		var length: int = 2 if lv == 3 else 3
		for ang in [-45.0, 45.0, 135.0, 200.0]:
			var d := Vector2.RIGHT.rotated(deg_to_rad(ang))
			for k in length:
				var p := Vector2(CX, CY) + d * (17.0 + k)
				_px(im, roundi(p.x), roundi(p.y), col)
	_draw_arrow(im)
	_draw_pips(im, lv)


func _ring(im: Image, r: int, col: Color) -> void:
	# Anel com 4 falhas (nas diagonais) pra ler como onda, não como círculo cheio.
	var steps: int = r * 10
	for s in steps:
		var ang: float = TAU * float(s) / float(steps)
		var deg: float = fmod(rad_to_deg(ang) + 360.0, 90.0)
		if absf(deg - 45.0) < 9.0:
			continue
		var x := roundi(CX + cos(ang) * r)
		var y := roundi(CY + sin(ang) * r)
		if x < IN_X0 or x > IN_X1 or y < IN_Y0 or y > 38:
			continue
		_px(im, x, y, col)


func _draw_arrow(im: Image) -> void:
	# Flecha cravada no centro, vindo de cima-esquerda: haste escura com sombra,
	# penas no rabo e uma rachadura curta no ponto de impacto.
	for k in range(0, 8):
		_px(im, CX - k, CY - k, A)
		_px(im, CX - k + 1, CY - k, E)
	# Penas.
	_px(im, CX - 8, CY - 6, B)
	_px(im, CX - 8, CY - 5, B)
	_px(im, CX - 6, CY - 8, B)
	_px(im, CX - 5, CY - 8, B)
	_px(im, CX - 9, CY - 7, A)
	_px(im, CX - 7, CY - 9, A)
	# Impacto.
	_px(im, CX + 1, CY + 1, A)
	_px(im, CX - 1, CY + 1, E)
	_px(im, CX + 1, CY - 1, E)
	_px(im, CX + 2, CY + 1, E)


func _draw_pips(im: Image, lv: int) -> void:
	# Mesmos pips do Gráviton: quadrados 2x2 em A, centralizados, 1 por nível.
	var w: int = lv * 2 + (lv - 1)
	var x0: int = CX - w / 2
	for n in lv:
		for dy in 2:
			for dx in 2:
				_px(im, x0 + n * 3 + dx, 40 + dy, A)


func _px(im: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= FW or y >= FH:
		return
	im.set_pixel(x, y, col)
