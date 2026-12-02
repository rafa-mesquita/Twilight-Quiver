extends SceneTree

# Monta os .aseprite de origem da skin Pirata a partir dos PNGs dos slots
# (gerados por gerar_skin_pirata.gd), com as mesmas camadas/tags das outras skins,
# pra o Rafa retocar no Aseprite e reexportar pelo pipeline normal.
# ⚠ O Pirata.aseprite da HUD tem desenho à mão do Rafa: se já existe, NÃO é
# remontado (só com "-- force").
# Rodar: Godot_console --headless --path . -s _dev/ferramentas-skin/montar_aseprite_pirata.gd
const W = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const P := "res://assets/player/"
const H := "res://assets/Hud/playerHud/"
const TAGS := ["Idle", "WALK", "Atack", "damage", "arrow hit", "indicador", "Death", "dash"]
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]
const BG := Color(0.102, 0.063, 0.188)


func png(p: String) -> Image:
	var i := Image.load_from_file(ProjectSettings.globalize_path(p))
	i.convert(Image.FORMAT_RGBA8)
	return i


# Recorte 32×32/66×66 da sheet; null quando vazio (cel não é gravado).
func cut(im: Image, r: Rect2i) -> Variant:
	if r.end.x > im.get_width() or r.end.y > im.get_height():
		return null
	var out := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(im, r, Vector2i.ZERO)
	return null if out.is_invisible() else out


func world() -> Error:
	var layers := ["Arco", "Player Skin", "Legs", "Aljava", "Shirt", "Cape", "Hair", "Arco Front"]
	var src := {
		"Arco": png(P + "bow/Pirata_back.png"),
		"Player Skin": png(P + "skin/Default.png"),
		"Legs": png(P + "legs/Pirata.png"),
		"Aljava": png(P + "quiver/Pirata.png"),
		"Shirt": png(P + "shirt/Pirata.png"),
		"Cape": png(P + "cape/Pirata.png"),
		"Hair": png(P + "hair/Pirata.png"),
	}
	var front := png(P + "bow/Pirata_front.png")
	var frames: Array = []
	var tags: Array = []
	for r in 8:
		tags.append({"name": TAGS[r], "from": frames.size(), "to": frames.size() + ROWS[r] - 1})
		for c in ROWS[r]:
			var fr: Array = []
			for ln in layers:
				if ln == "Arco Front":
					var row := 0 if r == 2 else (1 if r == 6 else -1)
					fr.append(cut(front, Rect2i(c * 32, row * 32, 32, 32)) if row >= 0 else null)
				else:
					fr.append(cut(src[ln], Rect2i(c * 32, r * 32, 32, 32)))
			frames.append(fr)
	return W.write(ProjectSettings.globalize_path(P + "fullSkins/Pirata.aseprite"), 32, 32, layers, frames, tags)


func hud() -> Error:
	var layers := ["FUNDO", "Rosto + Olho", "Roupa", "Mask", "Cabelo", "Borda"]
	var bg := Image.create(66, 66, false, Image.FORMAT_RGBA8)
	bg.fill(BG)
	var src := {
		"Rosto + Olho": png(H + "head/default.png"),
		"Roupa": png(H + "shirt/pirata.png"),
		"Mask": png(H + "cape/pirata.png"),
		"Cabelo": png(H + "hair/pirata.png"),
	}
	var border := png(H + "border.png")  # linha de baixo (y 66..131) = moldura da frente
	var frames: Array = []
	for f in 13:
		var fr: Array = []
		for ln in layers:
			match ln:
				"FUNDO": fr.append(bg)
				"Borda": fr.append(cut(border, Rect2i(f * 66, 66, 66, 66)))
				_: fr.append(cut(src[ln], Rect2i(f * 66, 0, 66, 66)))
		frames.append(fr)
	return W.write(ProjectSettings.globalize_path(H + "Pirata.aseprite"), 66, 66, layers, frames, [])


func _initialize() -> void:
	var e1 := world()
	var e2 := OK
	if FileAccess.file_exists(ProjectSettings.globalize_path(H + "Pirata.aseprite")) and not OS.get_cmdline_user_args().has("force"):
		print("HUD: PULADO (Pirata.aseprite já existe, com desenho à mão; use -- force)")
	else:
		e2 = hud()
	print("mundo: ", error_string(e1), "  HUD: ", error_string(e2))
	quit(0 if e1 == OK and e2 == OK else 1)
