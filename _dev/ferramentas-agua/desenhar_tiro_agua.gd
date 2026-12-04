extends SceneTree
# Gera as 3 propostas de sprite do tiro de água (Fúria da Maré) com a paleta da
# poça no chão (assets/effects/water/poça chao.png). Cada sheet é uma tira
# horizontal de quadros, virada pra direita (+x = direção do tiro). A cabeça do
# tiro fica no ponto HEAD de cada proposta (a prévia/arrow usa pra alinhar a
# cabeça na origem do projétil).
#   "$G" --headless --path . -s "$PWD/_dev/ferramentas-agua/desenhar_tiro_agua.gd"
# Saída: _dev/ferramentas-agua/tiro_agua_{a,b,c}.png (+ versão x12 pra ver).

# Paleta da poça (80ccf2 corpo, a0dcfb claro, e8f5fc brilho) + um subtom mais
# fundo da MESMA cor pra barriga (sem contorno escuro).
const D := Color("62b8ec")
const B := Color("80ccf2")
const L := Color("a0dcfb")
const H := Color("e8f5fc")
const F := Color("d5edfa")

const OUT_DIR := "res://_dev/ferramentas-agua/"
const SS := 4  # supersample por eixo (contorno limpo)

const A_SIZE := Vector2i(20, 9)
const A_FRAMES := 8
const B_SIZE := Vector2i(17, 11)
const B_FRAMES := 8
const C_SIZE := Vector2i(26, 9)
const C_FRAMES := 8


# Proposta escolhida pelo Rafa (2026-12-04): C (jato). Vai pro jogo:
const FINAL_SHEET := "res://assets/effects/water/tiro_agua_jato.png"
# Splash do impacto recolorido na paleta da poça (o original é azul royal).
const IMPACT_SRC := "res://assets/effects/water/water_impact.png"
const IMPACT_OUT := "res://assets/effects/water/water_impact_poca.png"


func _init() -> void:
	_save(_sheet(A_SIZE, A_FRAMES, _shape_a, _decor_a), "tiro_agua_a")
	_save(_sheet(B_SIZE, B_FRAMES, _shape_b, _decor_b), "tiro_agua_b")
	var c := _sheet(C_SIZE, C_FRAMES, _shape_c, _decor_c)
	_fade_tail(c, C_SIZE, C_FRAMES, C_TAIL_FADE_FROM, C_TAIL_FADE_TO, C_TAIL_ALPHA_MIN)
	_save(c, "tiro_agua_c")
	c.save_png(ProjectSettings.globalize_path(FINAL_SHEET))
	_recolor_impact()
	print("ok")
	quit()


# Cauda do jato mais transparente (Rafa: "mais leve"): alfa sobe de
# C_TAIL_ALPHA_MIN na ponta (x <= FROM) até 1.0 a partir de TO (cabeça cheia).
const C_TAIL_FADE_FROM := 2.0
const C_TAIL_FADE_TO := 16.0
const C_TAIL_ALPHA_MIN := 0.25

func _fade_tail(img: Image, size: Vector2i, frames: int, x_from: float, x_to: float, a_min: float) -> void:
	for f in frames:
		for y in size.y:
			for x in size.x:
				var c := img.get_pixel(f * size.x + x, y)
				if c.a <= 0.0:
					continue
				var k := smoothstep(x_from, x_to, float(x) + 0.5)
				c.a *= lerpf(a_min, 1.0, k)
				img.set_pixel(f * size.x + x, y, c)


# Cada pixel do splash vira a cor da poça mais próxima em brilho (escuro → D,
# médio → B, claro → H), mantendo o alfa.
func _recolor_impact() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(IMPACT_SRC))
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var lum := c.get_luminance()
			var nc := D if lum < 0.43 else (B if lum < 0.7 else H)
			img.set_pixel(x, y, Color(nc, c.a))
	img.save_png(ProjectSettings.globalize_path(IMPACT_OUT))


func _save(img: Image, name: String) -> void:
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + name + ".png"))
	var big := img.duplicate() as Image
	big.resize(img.get_width() * 12, img.get_height() * 12, Image.INTERPOLATE_NEAREST)
	big.save_png(ProjectSettings.globalize_path(OUT_DIR + name + "_x12.png"))


# shape(px, py, ph) → Vector2(dentro?1:0, v) — v = posição vertical normalizada
# na peça (-1 topo .. 1 base) e, em z futuro, "faixa". Retorna x<0.5 = fora.
func _sheet(size: Vector2i, frames: int, shape: Callable, decor: Callable) -> Image:
	var img := Image.create(size.x * frames, size.y, false, Image.FORMAT_RGBA8)
	for f in frames:
		var ph := TAU * float(f) / frames
		for y in size.y:
			for x in size.x:
				var cov := 0
				for sy in SS:
					for sx in SS:
						var r: Vector3 = shape.call(x + (sx + 0.5) / SS, y + (sy + 0.5) / SS, ph)
						if r.x > 0.5:
							cov += 1
				if cov * 2 < SS * SS:
					continue
				var c: Vector3 = shape.call(x + 0.5, y + 0.5, ph)
				var col := B
				if c.y < -0.42:
					col = L
				elif c.y > 0.48:
					col = D
				if c.z > 0.5:
					col = L  # faixa clara (ondulação / ponta)
				img.set_pixel(f * size.x + x, y, col)
		decor.call(img, f * size.x, f, ph)
	return img


# ---------------------------------------------------------------- A: gota
# Gota que estica na direção do tiro: cabeça redonda que "respira" (squash &
# stretch) e cauda afinando que estica/encolhe. Gotículas soltas atrás.
const A_HEAD := Vector2(14.5, 4.5)

func _shape_a(px: float, py: float, ph: float) -> Vector3:
	var rx := 3.7 + 0.45 * sin(ph)
	var ry := 3.35 - 0.35 * sin(ph)
	var dx := (px - A_HEAD.x) / rx
	var dy := (py - A_HEAD.y) / ry
	if dx * dx + dy * dy <= 1.0:
		return Vector3(1, dy, 0)
	var tail_len := 9.0 + 2.2 * sin(ph + 1.4)
	var tail_end := A_HEAD.x - tail_len
	if px < A_HEAD.x and px > tail_end:
		var s := (px - tail_end) / (A_HEAD.x - tail_end)
		var t := ry * 0.92 * pow(s, 1.6)
		var c := A_HEAD.y + 0.6 * sin((A_HEAD.x - px) * 0.7 - ph * 2.0) * (1.0 - s)
		if absf(py - c) <= t:
			return Vector3(1, (py - c) / maxf(t, 0.01), 1 if s < 0.35 else 0)
	return Vector3.ZERO


func _decor_a(img: Image, ox: int, f: int, ph: float) -> void:
	_px(img, ox + 15, 2, H)
	_px(img, ox + 16, 2, H)
	_px(img, ox + 17, 3, F)
	# Gotículas que se soltam da ponta e ficam pra trás.
	var tail_end := A_HEAD.x - (9.0 + 2.2 * sin(ph + 1.4))
	var gx := int(tail_end) - 2 - (f % 4)
	_px(img, ox + gx, 4 + (f % 2), L)
	if f % 4 >= 2:
		_px(img, ox + gx - 3, 3, B)


# ------------------------------------------------------- B: bolha com espuma
# Bolha que ondula (contorno vivo) com crista de espuma na frente que "ferve" e
# gotinhas ficando pra trás.
const B_HEAD := Vector2(11.0, 5.5)

func _shape_b(px: float, py: float, ph: float) -> Vector3:
	var ddx := (px - B_HEAD.x) / 1.15
	var ddy := py - B_HEAD.y
	var ang := atan2(ddy, ddx)
	var r := 4.0 + 0.4 * sin(3.0 * ang + ph) + 0.3 * sin(2.0 * ang - 2.0 * ph)
	if absf(ang) > PI * 0.62:
		r += 1.1 * (absf(ang) - PI * 0.62) / (PI * 0.38)
	var d := sqrt(ddx * ddx + ddy * ddy)
	if d > r:
		return Vector3.ZERO
	return Vector3(1, ddy / r, 0)


func _decor_b(img: Image, ox: int, f: int, ph: float) -> void:
	# Crista de espuma na frente: arco de brilho que sobe e desce.
	var pts := [Vector2i(15, 3), Vector2i(16, 4), Vector2i(16, 5), Vector2i(16, 6), Vector2i(15, 7)]
	for i in pts.size():
		var k := (i + f) % 4
		var c: Color = H if k == 0 else (F if k == 1 else (L if k == 2 else B))
		var p: Vector2i = pts[i]
		if img.get_pixel(ox + p.x, p.y).a > 0.0 or k <= 1:
			_px(img, ox + p.x, p.y, c)
	_px(img, ox + 9, 3, H)
	_px(img, ox + 10, 3, H)
	# Gotinhas pra trás: 2 pingos que recuam conforme o quadro.
	for i in 2:
		var gx := 4 - ((f + i * 4) % 8) / 2
		_px(img, ox + gx, 4 + i * 3 + ((f + i) % 2), L if i == 0 else B)


# ------------------------------------------------------------ C: jato
# Jato d'água: corpo comprido afinando pra trás, faixas de ondulação correndo da
# cabeça pra cauda, cabeça com espuma. Cara de "jato de mangueira".
const C_HEAD := Vector2(21.0, 4.5)

func _shape_c(px: float, py: float, ph: float) -> Vector3:
	var hr := 3.3 + 0.25 * sin(ph * 2.0)
	var dxh := (px - C_HEAD.x) / (hr * 1.1)
	var dyh := (py - C_HEAD.y) / hr
	if dxh * dxh + dyh * dyh <= 1.0:
		return Vector3(1, dyh, 0)
	var x0 := 1.0
	if px >= x0 and px < C_HEAD.x:
		var s := (px - x0) / (C_HEAD.x - x0)
		var t := 0.5 + 2.6 * pow(s, 0.9)
		var c := C_HEAD.y + 0.7 * sin(0.6 * px + ph) * (1.0 - s)
		if absf(py - c) <= t:
			var v := (py - c) / t
			var stripe := 1 if (sin(0.8 * px + ph) > 0.75 and v < 0.35) or s < 0.22 else 0
			return Vector3(1, v, stripe)
	return Vector3.ZERO


func _decor_c(img: Image, ox: int, f: int, _ph: float) -> void:
	_px(img, ox + 21, 2, H)
	_px(img, ox + 22, 2, H)
	if f % 2 == 0:
		_px(img, ox + 24, 4, H); _px(img, ox + 24, 5, F); _px(img, ox + 23, 2, F)
	else:
		_px(img, ox + 24, 3, F); _px(img, ox + 24, 4, H); _px(img, ox + 23, 6, F)


func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)
