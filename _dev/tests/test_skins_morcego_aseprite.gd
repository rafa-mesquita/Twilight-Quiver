extends SceneTree

# Os .aseprite de origem das skins Noturno e Conde batem pixel a pixel com os PNGs
# dos slots (mundo: grid 6×8 por tag→linha; HUD: 13 frames horizontais), e o
# ramp_map do skin_gen_util mapeia por luminância.
const W = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const U = preload("res://_dev/ferramentas-skin/skin_gen_util.gd")
const SKINS := [["Noturno", "Urban_Noturno", "urban_noturno"], ["Conde", "Conde", "conde"]]
const TAGS := ["Idle", "WALK", "Atack", "damage", "arrow hit", "indicador", "Death", "dash"]
const TAG_FROM := [0, 3, 7, 12, 18, 21, 23, 27]
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]
var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func png(p: String) -> Image:
	var i := Image.load_from_file(ProjectSettings.globalize_path(p))
	i.convert(Image.FORMAT_RGBA8)
	return i


func region(im: Image, r: Rect2i) -> Image:
	var out := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	if r.end.x <= im.get_width() and r.end.y <= im.get_height():
		out.blit_rect(im, r, Vector2i.ZERO)
	return out


func same(a: Variant, b: Image) -> bool:
	if a == null:
		return b.is_invisible()
	return (a as Image).get_data() == b.get_data()


func test_ramp_map() -> void:
	var im := Image.create(4, 1, false, Image.FORMAT_RGBA8)
	im.set_pixel(0, 0, Color.html("c80000"))  # lum ~60
	im.set_pixel(1, 0, Color.html("101010"))  # lum 16 (mais escura)
	im.set_pixel(2, 0, Color.html("00c800"))  # lum ~117
	im.set_pixel(3, 0, Color.html("ffffff"))  # branca: fora do mapa
	var m: Dictionary = U.ramp_map(im, PackedStringArray(["aa0000", "00aa00", "0000aa"]))
	check(m.size() == 3, "ramp_map: 3 cores mapeadas (branca fora)")
	check(not m.has("ffffff"), "ramp_map: branca fora do mapa")
	check(m.get("101010") == "aa0000" and m.get("c80000") == "00aa00" and m.get("00c800") == "0000aa", "ramp_map: ordem por luminância")


func test_skin(info: Array) -> void:
	var nm: String = info[0]
	var body: String = info[1]
	var head: String = info[2]
	var wpath := "res://assets/player/fullSkins/%s.aseprite" % nm
	var hpath := "res://assets/Hud/playerHud/%s.aseprite" % nm
	if not FileAccess.file_exists(ProjectSettings.globalize_path(wpath)):
		print("AVISO ", nm, ": .aseprite ainda não existe, pulado")
		return
	check(FileAccess.file_exists(ProjectSettings.globalize_path(hpath)), nm + ": HUD .aseprite existe")
	var low := nm.to_lower()
	# --- mundo ---
	var b: Dictionary = W.read_back(ProjectSettings.globalize_path(wpath))
	check(int(b.get("frames", 0)) == 31 and int(b.get("width", 0)) == 32 and int(b.get("height", 0)) == 32, nm + " mundo: 31 frames 32x32")
	check((b.get("tags", []) as Array) == TAGS, nm + " mundo: 8 tags na ordem")
	var layers: Array = b.get("layers", [])
	check(layers == ["Arco", "Player Skin", "Legs", "Aljava", "Shirt", "Cape", "Hair", "Arco Front"], nm + " mundo: camadas")
	var src := {
		"Player Skin": png("res://assets/player/skin/%s.png" % body),
		"Legs": png("res://assets/player/legs/%s.png" % nm),
		"Aljava": png("res://assets/player/quiver/%s.png" % nm),
		"Shirt": png("res://assets/player/shirt/%s.png" % nm),
		"Cape": png("res://assets/player/cape/%s.png" % nm),
		"Hair": png("res://assets/player/hair/%s.png" % nm),
		"Arco": png("res://assets/player/bow/%s_back.png" % nm),
	}
	var front := png("res://assets/player/bow/%s_front.png" % nm)
	var cels: Dictionary = b.get("cels", {})
	var bad := 0
	for li in layers.size():
		var ln: String = layers[li]
		for r in 8:
			for c in ROWS[r]:
				var fi: int = TAG_FROM[r] + c
				var want: Image
				if ln == "Arco Front":
					var fr := 0 if r == 2 else (1 if r == 6 else -1)
					want = region(front, Rect2i(c * 32, fr * 32, 32, 32)) if fr >= 0 else Image.create(32, 32, false, Image.FORMAT_RGBA8)
				else:
					want = region(src[ln], Rect2i(c * 32, r * 32, 32, 32))
				if not same(cels.get("%d:%d" % [fi, li]), want):
					bad += 1
					print("  diff ", ln, " frame ", fi)
	check(bad == 0, nm + " mundo: todos os cels batem com os PNGs")
	# --- HUD ---
	var h: Dictionary = W.read_back(ProjectSettings.globalize_path(hpath))
	check(int(h.get("frames", 0)) == 13 and int(h.get("width", 0)) == 66 and int(h.get("height", 0)) == 66, nm + " HUD: 13 frames 66x66")
	var hl: Array = h.get("layers", [])
	check(hl == ["FUNDO", "Rosto + Olho", "Roupa", "Mask", "Cabelo", "Borda"], nm + " HUD: camadas")
	var hsrc := {
		"Rosto + Olho": png("res://assets/Hud/playerHud/head/%s.png" % head),
		"Roupa": png("res://assets/Hud/playerHud/shirt/%s.png" % low),
		"Mask": png("res://assets/Hud/playerHud/cape/%s.png" % low),
		"Cabelo": png("res://assets/Hud/playerHud/hair/%s.png" % low),
	}
	var hcels: Dictionary = h.get("cels", {})
	var hbad := 0
	for li in hl.size():
		if not hsrc.has(hl[li]):
			continue
		for f in 13:
			if not same(hcels.get("%d:%d" % [f, li]), region(hsrc[hl[li]], Rect2i(f * 66, 0, 66, 66))):
				hbad += 1
				print("  diff HUD ", hl[li], " frame ", f)
	check(hbad == 0, nm + " HUD: cels das peças batem com os PNGs")


func _initialize() -> void:
	test_ramp_map()
	for info in SKINS:
		test_skin(info)
	quit(1 if failures > 0 else 0)
