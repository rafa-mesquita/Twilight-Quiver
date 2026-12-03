extends SceneTree

# Gera "estrutura card bloqueado.png": o placeholder marrom da estrutura recolorido
# pra escala de cinza do placeholder de aliado (card bloqueado), por ordem de luminância —
# cada tom marrom vira um cinza entre o mais escuro e o mais claro. Assim a estrutura
# bloqueada fica igual aos aliados bloqueados e para de parecer a Torre de Flechas.
# Rodar: "$G" --headless --path . -s res://_dev/ferramentas-ui/card_estrutura_bloqueada.gd

const SRC := "res://assets/Hud/shop/estrutura/estrutura card placeholder.png"
const REF := "res://assets/Hud/shop/aliado/placeholder.png"
const OUT := "res://assets/Hud/shop/estrutura/estrutura card bloqueado.png"


func _lum(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114


func _palette(img: Image) -> Array:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.01:
				continue
			seen[Color(c.r, c.g, c.b, 1.0).to_html(false)] = Color(c.r, c.g, c.b, 1.0)
	var arr: Array = seen.values()
	arr.sort_custom(func(a, b): return _lum(a) < _lum(b))
	return arr


func _initialize() -> void:
	var src: Image = Image.load_from_file(ProjectSettings.globalize_path(SRC))
	var ref: Image = Image.load_from_file(ProjectSettings.globalize_path(REF))
	var sp: Array = _palette(src)
	var rp: Array = _palette(ref)
	print("estrutura: %d cores, aliado: %d cores" % [sp.size(), rp.size()])
	print("aliado: ", rp.map(func(c): return c.to_html(false)))
	var map := {}
	for i in sp.size():
		# Interpola entre o cinza mais escuro e o mais claro do aliado: cada tom
		# marrom vira um cinza próprio (4 tons não colapsam em 3).
		var t: float = 0.0 if sp.size() == 1 else float(i) / float(sp.size() - 1)
		var g: Color = (rp[0] as Color).lerp(rp[rp.size() - 1], t)
		var v: int = int(round(g.r * 255.0))
		map[(sp[i] as Color).to_html(false)] = Color8(v, v, v)
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if c.a < 0.01:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var g: Color = map[Color(c.r, c.g, c.b, 1.0).to_html(false)]
			out.set_pixel(x, y, Color(g.r, g.g, g.b, c.a))
	out.save_png(ProjectSettings.globalize_path(OUT))
	print("salvo ", OUT, " ", out.get_size())
	quit(0)
