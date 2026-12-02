extends SceneTree

# Os .aseprite de origem da skin Pirata batem pixel a pixel com os PNGs dos slots
# (mundo: grid 6×8 por tag→linha; HUD: 13 frames horizontais).
const W = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const WORLD := "res://assets/player/fullSkins/Pirata.aseprite"
const HUD := "res://assets/Hud/playerHud/Pirata.aseprite"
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


func _initialize() -> void:
	check(FileAccess.file_exists(WORLD), "mundo .aseprite existe")
	check(FileAccess.file_exists(HUD), "HUD .aseprite existe")
	if failures > 0:
		quit(1)
		return
	# --- mundo ---
	var b: Dictionary = W.read_back(ProjectSettings.globalize_path(WORLD))
	check(int(b.get("frames", 0)) == 31 and int(b.get("width", 0)) == 32 and int(b.get("height", 0)) == 32, "mundo: 31 frames 32x32")
	check((b.get("tags", []) as Array) == TAGS, "mundo: 8 tags na ordem")
	var layers: Array = b.get("layers", [])
	check(layers == ["Arco", "Player Skin", "Legs", "Aljava", "Shirt", "Cape", "Hair", "Arco Front"], "mundo: camadas")
	var src := {
		"Player Skin": png("res://assets/player/skin/Default.png"),
		"Legs": png("res://assets/player/legs/Pirata.png"),
		"Aljava": png("res://assets/player/quiver/Pirata.png"),
		"Shirt": png("res://assets/player/shirt/Pirata.png"),
		"Cape": png("res://assets/player/cape/Pirata.png"),
		"Hair": png("res://assets/player/hair/Pirata.png"),
		"Arco": png("res://assets/player/bow/Pirata_back.png"),
	}
	var front := png("res://assets/player/bow/Pirata_front.png")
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
	check(bad == 0, "mundo: todos os cels batem com os PNGs")
	# --- HUD ---
	var h: Dictionary = W.read_back(ProjectSettings.globalize_path(HUD))
	check(int(h.get("frames", 0)) == 13 and int(h.get("width", 0)) == 66 and int(h.get("height", 0)) == 66, "HUD: 13 frames 66x66")
	var hl: Array = h.get("layers", [])
	check(hl == ["FUNDO", "Rosto + Olho", "Roupa", "Mask", "Cabelo", "Borda"], "HUD: camadas")
	var hsrc := {
		"Rosto + Olho": png("res://assets/Hud/playerHud/head/default.png"),
		"Roupa": png("res://assets/Hud/playerHud/shirt/pirata.png"),
		"Mask": png("res://assets/Hud/playerHud/cape/pirata.png"),
		"Cabelo": png("res://assets/Hud/playerHud/hair/pirata.png"),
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
	check(hbad == 0, "HUD: cels das peças batem com os PNGs")
	quit(1 if failures > 0 else 0)
