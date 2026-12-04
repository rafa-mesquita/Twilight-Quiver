extends RefCounted

# Utilitários compartilhados pelos geradores de skin (Noturno, Conde...).
# Uso: const U = preload("res://_dev/ferramentas-skin/skin_gen_util.gd")  →  U.ramp_map(...)

const ROOT := "C:/Users/rafam/Desktop/Rpositórios Github - claude/Pessoal/Twilight-Quiver/"


static func hx(c: Color) -> String:
	return c.to_html(false)


static func col(h: String, a := 1.0) -> Color:
	var c := Color.html(h)
	c.a = a
	return c


# Branca = menor canal >= 235 (penas/flechas brancas ficam como estão).
static func is_white(c: Color) -> bool:
	return minf(c.r, minf(c.g, c.b)) * 255.0 >= 235.0


static func lum(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


static func load_img(res_path: String) -> Image:
	var p := res_path
	if p.begins_with("res://"):
		p = ROOT + p.substr(6)
	elif not p.contains(":"):
		p = ROOT + p
	var i := Image.load_from_file(p)
	i.convert(Image.FORMAT_RGBA8)
	return i


# {hex_origem: hex_destino}: cores opacas distintas (sem as brancas) ordenadas por
# luminância; a i-ésima cai em ramp[round(i/(n-1) * (n_ramp-1))].
static func ramp_map(img: Image, ramp: PackedStringArray) -> Dictionary:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0 or is_white(c):
				continue
			seen[hx(c)] = lum(c)
	var keys: Array = seen.keys()
	keys.sort_custom(func(a, b): return seen[a] < seen[b])
	var m := {}
	var n := keys.size()
	for i in n:
		var t := float(i) / float(maxi(n - 1, 1))
		m[keys[i]] = ramp[int(round(t * float(ramp.size() - 1)))]
	return m


# Aplica o mapa preservando o alfa. Devolve as cores não mapeadas (fora brancas e
# cores que já são destino).
static func recolor(img: Image, m: Dictionary) -> PackedStringArray:
	var dest := {}
	for v in m.values():
		dest[v] = true
	var unmapped := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0:
				continue
			var k := hx(c)
			if m.has(k):
				img.set_pixel(x, y, col(m[k], c.a))
			elif not dest.has(k) and not is_white(c):
				unmapped[k] = true
	return PackedStringArray(unmapped.keys())


# Offset da cabeça no quadro (r,c) relativo ao idle frame 0, pelo olho do corpo.
# null quando o quadro não tem os 2 olhos (deitado/dash) → sem carimbo.
static func eye_offset(body: Image, r: int, c: int, eye_hex: String, eye_ref: Vector2i) -> Variant:
	var eyes: Array[Vector2i] = []
	for y in 20:
		for x in 32:
			var px := body.get_pixel(c * 32 + x, r * 32 + y)
			if px.a > 0 and hx(px) == eye_hex:
				eyes.append(Vector2i(x, y))
	if eyes.size() != 2:
		return null
	eyes.sort()
	return eyes[0] - eye_ref


# Carimba arte ASCII no quadro (r,c) da sheet. art = linhas de string, colors =
# {char: hex}; origin = canto da arte no quadro idle 0; off = offset do quadro.
static func stamp(sheet: Image, r: int, c: int, art: Array, colors: Dictionary, origin: Vector2i, off: Vector2i) -> void:
	for ay in art.size():
		var line: String = art[ay]
		for ax in line.length():
			var ch := line[ax]
			if not colors.has(ch):
				continue
			var q: Vector2i = origin + Vector2i(ax, ay) + off
			if q.x >= 0 and q.y >= 0 and q.x < 32 and q.y < 32:
				sheet.set_pixel(c * 32 + q.x, r * 32 + q.y, col(colors[ch]))


# Zera px das peças idênticos ao corpo embaixo (anti pixel-solto no card).
static func strip_body_dupes(img: Image, body: Image) -> void:
	for y in mini(img.get_height(), body.get_height()):
		for x in mini(img.get_width(), body.get_width()):
			var a := img.get_pixel(x, y)
			var b := body.get_pixel(x, y)
			if a.a > 0 and b.a > 0 and hx(a) == hx(b):
				img.set_pixel(x, y, Color(0, 0, 0, 0))


static func save_png(img: Image, res_path: String) -> Error:
	var p := res_path
	if p.begins_with("res://"):
		p = ROOT + p.substr(6)
	elif not p.contains(":"):
		p = ROOT + p
	var err := img.save_png(p)
	print("  ", res_path, " ", "OK" if err == OK else "ERRO %d" % err)
	return err
