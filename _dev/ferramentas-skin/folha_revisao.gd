extends SceneTree

const ROOT := "C:/Users/rafam/Desktop/Rpositórios Github - claude/Pessoal/Twilight-Quiver/"
const OUT := "C:/Users/rafam/AppData/Local/Temp/claude/e426b323b5c4e982/3673fe1e-1269-467f-b7a1-9aac59182d9c/scratchpad/skin/"
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]  # frames por linha (idle, walk, attack, damage, arrow hit, indicador, death, dash)
const SCALE := 4
const BG := Color(0.102, 0.063, 0.188)

func L(p: String) -> Image:
	var i := Image.load_from_file(ROOT + p)
	i.convert(Image.FORMAT_RGBA8)
	return i

func blit(dst: Image, src: Image, sx: int, sy: int, dx: int, dy: int, w := 32, h := 32) -> void:
	if sy + h > src.get_height() or sx + w > src.get_width():
		return
	dst.blend_rect(src, Rect2i(sx, sy, w, h), Vector2i(dx, dy))

func kit(name: String, cape: String) -> Dictionary:
	var P := "assets/player/"
	return {
		"bowb": L(P + "bow/" + name + "_back.png"), "bowf": L(P + "bow/" + name + "_front.png"),
		"body": L(P + "skin/" + name + ".png"), "legs": L(P + "legs/" + name + ".png"),
		"quiver": L(P + "quiver/" + name + ".png"), "shirt": L(P + "shirt/" + name + ".png"),
		"cape": L(P + "cape/" + cape + ".png"), "hair": L(P + "hair/" + name + ".png"),
	}

func _init() -> void:
	var kits := [kit("Default", "Default"), kit("Nova_Skin", "Nova_Skin"), kit("Nova_Skin", "Nova_Skin_Verde"), kit("Nova_Skin", "Nova_Skin_Branca")]
	var cols := 6
	var block_w := cols * 32 + 8
	var img := Image.create(block_w * kits.size(), 8 * 32, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	for k in kits.size():
		var s: Dictionary = kits[k]
		for row in 8:
			for col in ROWS[row]:
				var cell := Image.create(32, 32, false, Image.FORMAT_RGBA8)
				var sx: int = col * 32
				var sy: int = row * 32
				var front: bool = row == 2 or row == 6
				if not front and row < 7:
					blit(cell, s["bowb"], sx, sy, 0, 0)
				for part in ["body", "legs", "quiver", "shirt", "cape", "hair"]:
					blit(cell, s[part], sx, sy, 0, 0)
				if front:
					blit(cell, s["bowf"], sx, 0 if row == 2 else 32, 0, 0)
				img.blend_rect(cell, Rect2i(0, 0, 32, 32), Vector2i(k * block_w + col * 32, row * 32))
	img.resize(img.get_width() * SCALE, img.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	img.save_png(OUT + "review_world.png")
	# HUD: head -> shirt -> cape -> hair, 13 frames
	var H := "assets/Hud/playerHud/"
	var hud := Image.create(858, 66 * 4, false, Image.FORMAT_RGBA8)
	hud.fill(BG)
	var sets := [["default", "default"], ["nova_skin", "nova_skin"], ["nova_skin", "nova_skin_verde"], ["nova_skin", "nova_skin_branca"]]
	for i in sets.size():
		var n: String = sets[i][0]
		for layer in [["head", n], ["shirt", n], ["cape", sets[i][1]], ["hair", n]]:
			var im := L(H + layer[0] + "/" + layer[1] + ".png")
			hud.blend_rect(im, Rect2i(0, 0, 858, 66), Vector2i(0, i * 66))
	hud.resize(858 * 2, 66 * 4 * 2, Image.INTERPOLATE_NEAREST)
	hud.save_png(OUT + "review_hud.png")
	print("ok")
	quit()
