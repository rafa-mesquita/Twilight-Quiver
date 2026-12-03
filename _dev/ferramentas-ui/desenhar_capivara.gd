extends "res://_dev/ferramentas-ui/desenhar_cogumelo_venenoso.gd"

# Capivara Joe: andar novo (4 quadros, patinhas de verdade) + versões com o
# cogumelo venenoso na cabeça (mesmo desenho da opção B do cogumelo).
# Gera em assets/aliados/Capivara Joe/:
#   capivara andando.png             4 quadros 32x32 (cogumelo normal)
#   capivara andando venenoso.png    idem com o cogumelo venenoso
#   capivara largando.png            3 quadros da anim de largar (linha 1 da folha)
#   capivara largando venenoso.png   idem com o cogumelo venenoso
# O corpo sai do quadro 0 do andar original (linhas até BODY_BOTTOM); as patas
# são redesenhadas aqui. O pelo fica BODY_DARKEN mais escuro que na folha original
# (pedido do Rafa). A folha original (do .aseprite) não é tocada.
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-ui/desenhar_capivara.gd" -- [previa.png]

const BODY_BOTTOM := 24      # última linha do corpo mantida
const GROUND := 26           # linha do chão (ponta das patas)
const LEG_NEAR := "d39577"   # pata de perto (tom do corpo)
const LEG_FAR := "b47c60"    # pata de longe (sombra)
const LEG_TIP := "a86f55"    # pontinha da pata de longe
# Tons do pelo (inclui as patas) que escurecem; olho, nariz e chapéu ficam iguais.
const FUR := ["d39577", "e2a181", "b47c60", "c68b6d", "b98267", "957c70", "a86f55"]
const BODY_DARKEN := 0.88

# Cada quadro: bob (px pra cima) e as 4 patas [x, levantada?, perto?].
# Contato: pares abertos (um à frente, outro atrás). Passagem: pernas embaixo do
# corpo, o par que vai pra frente levantado, corpo 1px mais alto.
const WALK := [
	{"bob": 0, "legs": [[8, false, false], [11, false, true], [16, false, false], [19, false, true]]},
	{"bob": 1, "legs": [[9, true, false], [10, false, true], [17, true, false], [18, false, true]]},
	{"bob": 0, "legs": [[11, false, false], [8, false, true], [19, false, false], [16, false, true]]},
	{"bob": 1, "legs": [[10, false, false], [9, true, true], [18, false, false], [17, true, true]]},
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var sheet: Image = (load(SHEET) as Texture2D).get_image()
	sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var original := sheet.duplicate() as Image
	_darken_fur(sheet)
	var walk := _walk_strip(sheet)
	_darken_fur(walk)  # patas (desenhadas com os tons originais)
	var poison_opt: Dictionary = OPTIONS["B"]
	var walk_p := _poisoned(walk, 4, poison_opt)
	var drop := sheet.get_region(Rect2i(0, 32, 96, 32))
	var drop_p := _poisoned(drop, 3, poison_opt)
	_save(walk, "capivara andando.png")
	_save(walk_p, "capivara andando venenoso.png")
	_save(drop, "capivara largando.png")
	_save(drop_p, "capivara largando venenoso.png")
	if args.size() > 0:
		_capi_preview(original, walk, walk_p, drop_p, args[0])
	print("capivara gerada")
	quit()


func _darken_fur(img: Image) -> void:
	var map := {}
	for h in FUR:
		var c := Color.html(h)
		map[h] = Color.from_hsv(c.h, minf(c.s * 1.05, 1.0), c.v * BODY_DARKEN)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.1:
				continue
			var k := c.to_html(false)
			if map.has(k):
				img.set_pixel(x, y, map[k])


func _walk_strip(sheet: Image) -> Image:
	var body := sheet.get_region(Rect2i(0, 0, 32, 32))
	for y in range(BODY_BOTTOM + 1, 32):
		for x in 32:
			body.set_pixel(x, y, Color(0, 0, 0, 0))
	var strip := Image.create(32 * WALK.size(), 32, false, Image.FORMAT_RGBA8)
	for i in WALK.size():
		var fr := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		var bob: int = int(WALK[i]["bob"])
		fr.blit_rect(body, Rect2i(0, 0, 32, 32), Vector2i(0, -bob))
		# Patas de longe primeiro (ficam atrás das de perto).
		for far_pass in [true, false]:
			for leg in WALK[i]["legs"]:
				var near: bool = leg[2]
				if near == far_pass:
					continue
				_leg(fr, int(leg[0]), bool(leg[1]), near, BODY_BOTTOM - bob)
		strip.blit_rect(fr, Rect2i(0, 0, 32, 32), Vector2i(i * 32, 0))
	return strip


# Pata 2px de largura, da barriga até o chão (ou 1px acima, se levantada).
func _leg(fr: Image, x: int, lifted: bool, near: bool, belly: int) -> void:
	var bottom: int = GROUND - (1 if lifted else 0)
	var c := Color.html(LEG_NEAR if near else LEG_FAR)
	for y in range(belly + 1, bottom + 1):
		for dx in 2:
			fr.set_pixel(x + dx, y, c)
	if not near:
		fr.set_pixel(x, bottom, Color.html(LEG_TIP))
		fr.set_pixel(x + 1, bottom, Color.html(LEG_TIP))


func _poisoned(strip: Image, frames: int, opt: Dictionary) -> Image:
	var out := strip.duplicate() as Image
	for f in frames:
		var fr := out.get_region(Rect2i(f * 32, 0, 32, 32))
		_paint_frame(fr, opt)
		out.blit_rect(fr, Rect2i(0, 0, 32, 32), Vector2i(f * 32, 0))
	return out


# Prévia 8x: andar antigo (cor original), andar novo, andar novo venenoso, largar venenoso.
func _capi_preview(sheet: Image, walk: Image, walk_p: Image, drop_p: Image, out_path: String) -> void:
	const Z := 8
	var rows: Array = [
		[sheet.get_region(Rect2i(0, 0, 32, 32)), sheet.get_region(Rect2i(32, 0, 32, 32))],
		[], [], [],
	]
	for i in 4:
		rows[1].append(walk.get_region(Rect2i(i * 32, 0, 32, 32)))
		rows[2].append(walk_p.get_region(Rect2i(i * 32, 0, 32, 32)))
	for i in 3:
		rows[3].append(drop_p.get_region(Rect2i(i * 32, 0, 32, 32)))
	var img := Image.create(4 * 32 * Z, rows.size() * 32 * Z, false, Image.FORMAT_RGBA8)
	img.fill(Color("4f7a3c"))
	for r in rows.size():
		for ci in (rows[r] as Array).size():
			var fr: Image = rows[r][ci]
			for y in 32:
				for x in 32:
					var c := fr.get_pixel(x, y)
					if c.a < 0.1:
						continue
					for yy in Z:
						for xx in Z:
							img.set_pixel((ci * 32 + x) * Z + xx, (r * 32 + y) * Z + yy, c)
	img.save_png(out_path)
