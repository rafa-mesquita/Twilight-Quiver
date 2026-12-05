extends SceneTree

# Gera o uniforme, a trança e a máscara branca da Maid sobre a base feminina.


const U = preload("res://_dev/ferramentas-skin/skin_gen_util.gd")
const P := "res://assets/player/"
const H := "res://assets/Hud/playerHud/"
const CELL := 32
const PORTRAIT := 66
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]

const INK := Color("211b28")
const DRESS := Color("302733")
const FOLD := Color("544353")
const HAIR_DARK := Color("452b32")
const HAIR_MID := Color("774347")
const HAIR_LIGHT := Color("aa6659")
const HAIR_GLINT := Color("d59676")
const LINEN := Color("f7efdf")
const LINEN_SHADE := Color("d6c7b8")
const LINEN_FOLD := Color("ac9da6")
const BRA_SHADE := Color("e6e1ea")


var errors := 0


func png(path: String) -> Image:
	return U.load_img(ProjectSettings.globalize_path(path))


func save(image: Image, path: String) -> void:
	if U.save_png(image, ProjectSettings.globalize_path(path)) != OK:
		errors += 1


func dot(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.x + a.y * b.y


func bra_pixel(skin: Color, original: Color) -> bool:
	return (skin == Color.WHITE or skin == BRA_SHADE) and skin != original


func near_body(body: Image, point: Vector2i, radius: int) -> bool:
	var bounds := Rect2i(Vector2i.ZERO, body.get_size())
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var q := point + Vector2i(dx, dy)
			if bounds.has_point(q) and body.get_pixelv(q).a > 0:
				return true
	return false


func darken(image: Image, ramp: PackedStringArray) -> void:
	var map := U.ramp_map(image, ramp)
	var missing := U.recolor(image, map)
	if not missing.is_empty():
		print("Cores sem mapeamento: ", missing)
		errors += 1


# Os pixels do sutiã e da tanga localizam peito e cintura. Na morte deitada
# o eixo segue da cabeça aos pés na horizontal e a saia gira junto com o corpo.
func torso_pose(body: Image, original: Image) -> Dictionary:
	var chest: Array[Vector2i] = []
	var belt: Array[Vector2i] = []
	var chest_total := Vector2.ZERO
	var belt_total := Vector2.ZERO
	for y in CELL:
		for x in CELL:
			var point := Vector2i(x, y)
			var skin := body.get_pixelv(point)
			var old := original.get_pixelv(point)
			if bra_pixel(skin, old):
				chest.append(point)
				chest_total += Vector2(point)
			elif skin == Color.WHITE:
				belt.append(point)
				belt_total += Vector2(point)
	if chest.is_empty() or belt.is_empty():
		return {}
	var delta := belt_total / belt.size() - chest_total / chest.size()
	var down := Vector2i(0, 1) if absf(delta.y) >= absf(delta.x) else Vector2i(signi(roundi(delta.x)), 0)
	var across := Vector2i(1, 0) if down.x == 0 else Vector2i(0, 1)
	var front := CELL
	var waist := CELL
	for point in chest:
		front = mini(front, dot(point, down))
	for point in belt:
		waist = mini(waist, dot(point, down))
	var center := roundi((chest_total / chest.size()).dot(Vector2(across)))
	return {"down": down, "across": across, "front": front, "waist": waist, "center": center}


func trim_to_body(image: Image, body: Image, radius: int) -> void:
	for y in CELL:
		for x in CELL:
			var point := Vector2i(x, y)
			if image.get_pixelv(point).a > 0 and not near_body(body, point, radius):
				image.set_pixelv(point, Color.TRANSPARENT)


# As letras marcam a costura no eixo local do tronco, inclusive na morte deitada.
const FABRIC := {"d": DRESS, "i": INK, "f": FOLD, "w": LINEN, "s": LINEN_SHADE, "g": LINEN_FOLD}
const BODICE := [
	".swd.w.wds.",
	"sffdw.wdffs",
	"ffsd.f.dssf",
	".wsd.i.dsw.",
	"...dfifd...",
]
const SKIRT := [
	"..sswwwss..",
	".dfwwwwwfd.",
	"ifdwwswwdfi",
	"dfisswssidf",
	"fddfgsgfddf",
	".swswswsws.",
]
const SKIRT_STEP := [
	"..sswwwss..",
	"..dfwwwwfd.",
	".ifdwwswwdf",
	"iddfswwssf.",
	"dfdffsgfdf.",
	".swswswsw..",
]


func stitch(piece: Image, body: Image, pose: Dictionary, pattern: Array, start: int, reach: int, dash: bool) -> void:
	var down: Vector2i = pose["down"]
	var across: Vector2i = pose["across"]
	for y in pattern.size():
		var row: String = pattern[y]
		for x in row.length():
			var symbol := row[x]
			if not FABRIC.has(symbol):
				continue
			var q := down * (start + y) + across * (int(pose["center"]) + x - row.length() / 2)
			if not Rect2i(0, 0, CELL, CELL).has_point(q) or not near_body(body, q, reach):
				continue
			if dash and body.get_pixelv(q).a == 0 and piece.get_pixelv(q).a == 0:
				continue
			piece.set_pixelv(q, FABRIC[symbol])


func clothes(body: Image, original: Image) -> Array[Image]:
	var shirt := png(P + "fem/shirt/Default.png")
	var legs := png(P + "fem/legs/Default.png")
	darken(shirt, ["16151c", "24222e", "36334a"])
	darken(legs, ["16151c", "24222e", "36334a"])
	for r in ROWS.size():
		for c in ROWS[r]:
			var cell := Rect2i(c * CELL, r * CELL, CELL, CELL)
			var skin := body.get_region(cell)
			var base_skin := original.get_region(cell)
			var top := shirt.get_region(cell)
			var bottom := legs.get_region(cell)
			var pose := torso_pose(skin, base_skin)
			trim_to_body(top, skin, 2)
			trim_to_body(bottom, skin, 2)
			if pose.is_empty(): # últimos dois quadros do dash: só rastros
				for x in CELL:
					if top.get_pixel(x, 21).a > 0 and x % 3 != 0:
						top.set_pixel(x, 21, LINEN_SHADE)
					if bottom.get_pixel(x, 25).a > 0 and x % 3 != 0:
						bottom.set_pixel(x, 25, LINEN_FOLD)
			else:
				stitch(top, skin, pose, BODICE, int(pose["front"]) - 1, 2, r == 7)
				var skirt := SKIRT_STEP if r == 1 and c in [0, 2] else SKIRT
				stitch(bottom, skin, pose, skirt, pose["waist"], 3, r == 7)
			shirt.blit_rect(top, Rect2i(0, 0, CELL, CELL), cell.position)
			legs.blit_rect(bottom, Rect2i(0, 0, CELL, CELL), cell.position)
	return [shirt, legs]


# A trança desce atrás da orelha esquerda e balança na caminhada.
const WORLD_HAIR_COLORS := {
	"d": "452b32", "m": "774347", "h": "aa6659", "g": "d59676", "w": "f7efdf", "s": "d6c7b8",
}
const WORLD_FRINGE := [
	"....w.w......", "..wswswmm....", ".sswhhhhmmd..", ".dmmgghhhmmd.",
	"dmhhmmmhhhmmd", "dmhmmdd..hhmd", "dmmd......hmd", ".dd........md",
]
const WORLD_BRAID := ["mhd.", "dmhd", ".mmd", "mhd.", "dmhd", ".mdd", ".ws.", "..md", "..d."]


func world_hair(original: Image) -> Image:
	var hair := Image.create(original.get_width(), original.get_height(), false, Image.FORMAT_RGBA8)
	var motion := png(P + "hair/Default.png")
	darken(motion, ["452b32", "774347", "aa6659"])
	for y in range(6 * CELL, motion.get_height()):
		for x in motion.get_width():
			if U.is_white(motion.get_pixel(x, y)):
				motion.set_pixel(x, y, HAIR_GLINT)
	for r in ROWS.size():
		for c in ROWS[r]:
			var offset: Variant = U.eye_offset(original, r, c, "2a2d48", Vector2i(15, 13))
			if offset == null:
				var frame := Rect2i(c * CELL, r * CELL, CELL, CELL)
				hair.blit_rect(motion, frame, frame.position)
			if offset != null:
				var swing := -1 if r == 1 and c in [1, 2] else 0
				U.stamp(hair, r, c, WORLD_BRAID, WORLD_HAIR_COLORS, Vector2i(9 + swing, 12), offset)
				U.stamp(hair, r, c, WORLD_FRINGE, WORLD_HAIR_COLORS, Vector2i(10, 5), offset)
			elif r == 6:
				U.stamp(hair, r, c, ["....whmm.", "...wshhmd", "...dmmhhd", ".....dmhm", "......dmm", ".....dmhm",
					".w.mhdmhd", "dsmhmdmd.", ".ddd....."], WORLD_HAIR_COLORS, Vector2i(22, 21), Vector2i.ZERO)
			else:
				var trails := [
					["......w.wmm.", ".....wsshhmd", "...mmhhh..md", ".....mm....d", "...mh......."],
					[".....w.sw...", ".....s..hhmd", "..mhmm....md", "....mm.....d"],
					["...ww..hhm", "......mm..", ".mhh......"],
					["......wmm", "...hh....", ".mm......"],
				]
				U.stamp(hair, r, c, trails[c], WORLD_HAIR_COLORS, Vector2i(8 - c, 7), Vector2i.ZERO)
	return hair


func world_mask() -> Image:
	var white := png(P + "cape/Ghostly_Branca.png")
	var guide := png(P + "cape/Ghostly_Verde.png")
	# O verde identifica o tecido nos mesmos quadros, inclusive onde a
	# variante branca usa a mesma sombra para a máscara e para a capa.
	for y in white.get_height():
		for x in white.get_width():
			var tint := guide.get_pixel(x, y)
			if tint.a == 0 or tint.g <= tint.r or tint.g <= tint.b:
				white.set_pixel(x, y, Color.TRANSPARENT)
			elif white.get_pixel(x, y).r < 0.5:
				white.set_pixel(x, y, Color("b9c0c8"))
	# Na Ghostly deitada o pano se estende sobre as costas. Ajusta o tecido
	# ao rosto da base feminina. Nos rastros finais, guarda só a faixa facial.
	white.fill_rect(Rect2i(3 * CELL, 6 * CELL, CELL, CELL), Color.TRANSPARENT)
	U.stamp(white, 6, 3, [".sw", "swww", "swww", "swww", ".www", ".sw"],
		{"s": "b9c0c8", "w": "e6eaee"}, Vector2i(21, 23), Vector2i.ZERO)
	for c in [2, 3]:
		white.fill_rect(Rect2i(c * CELL, 7 * CELL + 18, CELL, CELL - 18), Color.TRANSPARENT)
	return white


func gear(path: String, quiver: bool = false) -> Image:
	var art := png(path)
	var original: Image = art.duplicate()
	darken(art, ["16151c", "24222e", "36334a"])
	for r in art.get_height() / CELL:
		for c in art.get_width() / CELL:
			var cell := Rect2i(c * CELL, r * CELL, CELL, CELL)
			var raw := original.get_region(cell)
			var bounds := raw.get_used_rect()
			var vertical := bounds.size.y >= bounds.size.x
			var start := bounds.position.y if vertical else bounds.position.x
			var finish := bounds.end.y if vertical else bounds.end.x
			for y in range(bounds.position.y, bounds.end.y):
				for x in range(bounds.position.x, bounds.end.x):
					var color := raw.get_pixel(x, y)
					if color.a == 0:
						continue
					var u := y if vertical else x
					var tip := u <= start + 1 or u >= finish - 2
					var trim := color.r > color.g * 1.4 and color.r > 0.32
					if U.is_white(color) or (tip and not quiver) or (trim and quiver):
						art.set_pixelv(cell.position + Vector2i(x, y), LINEN if U.is_white(color) else LINEN_SHADE)
	return art


# Polígonos de vértices inteiros para desenhar as mechas e pregas no grid do HUD.
func polygon(image: Image, coordinates: PackedInt32Array, color: Color) -> void:
	var points := PackedVector2Array()
	var bounds := Rect2i(coordinates[0], coordinates[1], 1, 1)
	for i in range(0, coordinates.size(), 2):
		var p := Vector2i(coordinates[i], coordinates[i + 1])
		points.append(p)
		bounds = bounds.expand(p)
	bounds = bounds.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), points):
				image.set_pixel(x, y, color)


func hud_braid(art: Image) -> void:
	for i in 4:
		var x := 13 - mini(i, 2) * 2
		var y := 27 + i * 6
		polygon(art, [x-5,y, x+1,y-2, x+5,y+1, x+6,y+5, x+1,y+9, x-4,y+8, x-7,y+4], HAIR_DARK)
		polygon(art, [x-4,y, x,y, x+4,y+3, x+1,y+6, x-4,y+3], HAIR_LIGHT)
		polygon(art, [x+3,y+4, x+5,y+3, x+4,y+6, x-1,y+9, x-3,y+7], HAIR_MID)
		art.set_pixel(x-3, y+1, HAIR_GLINT)
	polygon(art, [6,52, 12,51, 12,55, 8,58, 5,62, 3,60, 4,55], HAIR_LIGHT)
	polygon(art, [3,49, 8,51, 14,48, 13,53, 9,54, 4,53], LINEN)
	art.fill_rect(Rect2i(7,52,3,2), LINEN_SHADE)


func hud_hair(head: Image) -> Image:
	var art := Image.create(PORTRAIT, PORTRAIT, false, Image.FORMAT_RGBA8)
	# Volume preso atrás da renda. As mechas convergem para a trança à esquerda.
	polygon(art, [3,24, 2,17, 3,12, 6,8, 10,5, 17,2, 25,0, 34,0, 40,2,
		39,6, 27,9, 14,14, 7,23, 5,27], HAIR_DARK)
	polygon(art, [3,19, 4,13, 8,9, 15,5, 24,2, 31,1, 36,2, 30,5,
		19,8, 10,14, 6,21], HAIR_MID)
	polygon(art, [5,14, 9,9, 16,6, 23,4, 19,6, 12,9, 8,12], HAIR_LIGHT)
	hud_braid(art)
	# A risca fica à direita. A mecha maior cruza a testa até a trança.
	polygon(art, [5,34, 4,21, 6,13, 14,7, 26,3, 42,2, 52,5, 58,11, 61,19, 59,29, 56,34,
		54,24, 48,22, 42,17, 35,21, 24,25, 17,30, 15,38, 10,35, 8,38], HAIR_DARK)
	polygon(art, [6,25, 7,15, 18,7, 30,4, 44,4, 48,7, 40,14, 31,19, 20,23, 13,30, 11,35, 9,31], HAIR_MID)
	polygon(art, [9,25, 16,17, 29,13, 39,8, 44,5, 41,10, 33,15, 21,20, 14,25, 10,32], HAIR_LIGHT)
	polygon(art, [18,18, 22,15, 32,12, 29,14], HAIR_GLINT)
	polygon(art, [15,30, 23,21, 34,17, 43,10, 40,16, 33,21, 23,25, 17,33], HAIR_MID)
	polygon(art, [45,9, 49,5, 54,8, 59,15, 59,24, 56,30, 55,22, 50,19], HAIR_MID)
	polygon(art, [47,8, 51,8, 56,13, 58,19, 54,15, 51,13], HAIR_LIGHT)
	polygon(art, [42,14, 46,10, 48,15, 54,21, 50,21, 45,18], HAIR_LIGHT)
	# Diadema de renda em arco, com pregas largas o bastante para ler a 66 px.
	polygon(art, [5,23, 6,15, 11,10, 18,6, 27,3, 39,2, 47,4, 40,6, 29,7,
		20,10, 13,14, 9,20, 8,25], LINEN_FOLD)
	polygon(art, [5,21, 4,16, 7,15, 6,11, 11,11, 11,7, 16,8, 18,4, 21,5, 25,2,
		29,4, 33,1, 37,3, 42,2, 46,5, 36,5, 28,6, 18,10, 11,15, 8,22], LINEN)
	for p in [Vector2i(8,13), Vector2i(13,9), Vector2i(19,6), Vector2i(27,4), Vector2i(35,3)]:
		art.fill_rect(Rect2i(p,Vector2i(1,2)), LINEN_SHADE)
	var sheet := animate_portrait(art, head)
	var male := png(H + "head/default.png")
	var first := head.get_region(Rect2i(0, 0, PORTRAIT, PORTRAIT)).get_used_rect().position
	var brow_colors := {Color("996f65"): HAIR_MID, Color("80594f"): Color("613b3e")}
	# Tinge o arco do próprio rosto, abaixo da franja. Nos recortes da cabeça
	# masculina, a peça compartilhada também precisa da pele e da pálpebra da pose.
	var cutouts := Rect2i(25, 24, 29, 6)
	for frame in 13:
		var cell := Rect2i(frame * PORTRAIT, 0, PORTRAIT, PORTRAIT)
		var origin := cell.position + head.get_region(cell).get_used_rect().position - first
		for y in range(22, 30):
			for x in range(22, 54):
				var point := Vector2i(x, y)
				var pixel := origin + point
				if sheet.get_pixelv(pixel).a > 0:
					continue
				var tint := head.get_pixelv(pixel)
				if brow_colors.has(tint):
					sheet.set_pixelv(pixel, brow_colors[tint])
				elif cutouts.has_point(point) and male.get_pixelv(pixel).a == 0:
					sheet.set_pixelv(pixel, tint)
	return sheet


func hud_shirt(head: Image) -> Image:
	var art := Image.create(PORTRAIT, PORTRAIT, false, Image.FORMAT_RGBA8)
	# Mangas bufantes e alças de avental contornam a máscara dos dois lados.
	polygon(art, [1,66, 2,58, 6,50, 12,47, 18,47, 25,51, 38,52, 48,48, 54,48,
		61,53, 65,62, 65,66], INK)
	polygon(art, [2,65, 4,56, 10,50, 17,49, 21,54, 16,61, 13,66], FOLD)
	polygon(art, [49,50, 55,49, 61,55, 64,63, 58,66, 53,61], FOLD)
	polygon(art, [4,64, 9,55, 13,52, 9,62, 7,66], DRESS)
	polygon(art, [54,52, 58,55, 63,62, 59,60], DRESS)
	polygon(art, [12,48, 17,46, 24,51, 27,60, 26,66, 19,66, 20,60, 18,54], LINEN_SHADE)
	polygon(art, [14,49, 17,48, 22,52, 25,62, 23,65, 20,55], LINEN)
	polygon(art, [45,61, 48,52, 52,49, 56,51, 53,55, 51,65, 47,66], LINEN_SHADE)
	polygon(art, [48,62, 50,54, 54,51, 55,52, 52,56, 50,65], LINEN)
	polygon(art, [22,62, 30,59, 42,60, 49,63, 50,66, 21,66], LINEN)
	for p in [Vector2i(13,48),Vector2i(16,49),Vector2i(18,52),Vector2i(53,50),Vector2i(55,52)]:
		art.fill_rect(Rect2i(p,Vector2i(3,2)), LINEN)
	return animate_portrait(art, head)


func animate_portrait(art: Image, head: Image) -> Image:
	var sheet := Image.create(head.get_width(), PORTRAIT, false, Image.FORMAT_RGBA8)
	var first := head.get_region(Rect2i(0, 0, PORTRAIT, PORTRAIT)).get_used_rect().position
	for frame in 13:
		var cell := Rect2i(frame * PORTRAIT, 0, PORTRAIT, PORTRAIT)
		var offset := head.get_region(cell).get_used_rect().position - first
		var crop := Rect2i(Vector2i.ZERO, cell.size).intersection(Rect2i(-offset, cell.size))
		sheet.blit_rect(art, crop, cell.position + offset + crop.position)
	return sheet


# No sprite de 32 px, o brilho do cabelo se junta à luz principal e os
# tecidos dividem as sombras. A máscara conserva a paleta da Ghostly Branca.
const WORLD_TONES := {
	HAIR_DARK: Color("45373d"), HAIR_MID: Color("725656"),
	HAIR_LIGHT: Color("977771"), HAIR_GLINT: Color("977771"),
	LINEN: Color("efece5"), LINEN_SHADE: Color("c9c3c2"), LINEN_FOLD: Color("a59fa7"),
	INK: Color("24222e"), DRESS: Color("34303a"), FOLD: Color("514953"),
	Color("16151c"): Color("24222e"), Color("36334a"): Color("34303a"),
}


func save_world(image: Image, part_path: String) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var tint := image.get_pixel(x, y)
			if WORLD_TONES.has(tint):
				image.set_pixel(x, y, WORLD_TONES[tint])
	save(image, P + part_path)


func _initialize() -> void:
	var male := png(P + "skin/Default.png")
	var body := png(P + "fem/skin/Default.png")
	var uniform := clothes(body, male)
	save_world(uniform[0], "fem/shirt/Maid.png")
	save_world(uniform[1], "fem/legs/Maid.png")
	save_world(world_hair(male), "hair/Maid.png")
	save(world_mask(), P + "cape/Maid.png")
	save_world(gear(P + "quiver/Default.png", true), "quiver/Maid.png")
	save_world(gear(P + "bow/Default_back.png"), "bow/Maid_back.png")
	save_world(gear(P + "bow/Default_front.png"), "bow/Maid_front.png")
	var head := png(H + "fem/head/default.png")
	save(hud_shirt(head), H + "fem/shirt/maid.png")
	save(hud_hair(head), H + "hair/maid.png")
	save(png(H + "cape/ghostly_branca.png"), H + "cape/maid.png")
	quit(1 if errors else 0)
