extends SceneTree

# Monta os .aseprite de origem de uma skin a partir dos PNGs dos slots, com as
# mesmas camadas/tags das outras skins (generaliza montar_aseprite_pirata.gd).
# Rodar: Godot_console --headless --path . -s _dev/ferramentas-skin/montar_aseprite_skin.gd -- <Nome> <CorpoMundo> <cabeca_hud> [force]
#   ex.: -- Noturno Urban_Noturno urban_noturno
# Não sobrescreve um .aseprite existente sem "force" (pode ter retoque à mão).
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


# Recorte da sheet; null quando vazio (cel não é gravado).
func cut(im: Image, r: Rect2i) -> Variant:
	if r.end.x > im.get_width() or r.end.y > im.get_height():
		return null
	var out := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(im, r, Vector2i.ZERO)
	return null if out.is_invisible() else out


func world(nm: String, body: String) -> Error:
	var layers := ["Arco", "Player Skin", "Legs", "Aljava", "Shirt", "Cape", "Hair", "Arco Front"]
	var src := {
		"Arco": png(P + "bow/" + nm + "_back.png"),
		"Player Skin": png(P + "skin/" + body + ".png"),
		"Legs": png(P + "legs/" + nm + ".png"),
		"Aljava": png(P + "quiver/" + nm + ".png"),
		"Shirt": png(P + "shirt/" + nm + ".png"),
		"Cape": png(P + "cape/" + nm + ".png"),
		"Hair": png(P + "hair/" + nm + ".png"),
	}
	var front := png(P + "bow/" + nm + "_front.png")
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
	return W.write(ProjectSettings.globalize_path(P + "fullSkins/" + nm + ".aseprite"), 32, 32, layers, frames, tags)


func hud(nm: String, head: String) -> Error:
	var low := nm.to_lower()
	var layers := ["FUNDO", "Rosto + Olho", "Roupa", "Mask", "Cabelo", "Borda"]
	var bg := Image.create(66, 66, false, Image.FORMAT_RGBA8)
	bg.fill(BG)
	var src := {
		"Rosto + Olho": png(H + "head/" + head + ".png"),
		"Roupa": png(H + "shirt/" + low + ".png"),
		"Mask": png(H + "cape/" + low + ".png"),
		"Cabelo": png(H + "hair/" + low + ".png"),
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
	return W.write(ProjectSettings.globalize_path(H + nm + ".aseprite"), 66, 66, layers, frames, [])


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		print("uso: -- <Nome> <CorpoMundo> <cabeca_hud> [force]")
		quit(2)
		return
	var nm: String = args[0]
	var force := args.has("force")
	var wpath := ProjectSettings.globalize_path(P + "fullSkins/" + nm + ".aseprite")
	var hpath := ProjectSettings.globalize_path(H + nm + ".aseprite")
	var e1 := OK
	var e2 := OK
	if FileAccess.file_exists(wpath) and not force:
		print("mundo: PULADO (", nm, ".aseprite já existe; use -- force)")
	else:
		e1 = world(nm, args[1])
	if FileAccess.file_exists(hpath) and not force:
		print("HUD: PULADO (", nm, ".aseprite já existe; use -- force)")
	else:
		e2 = hud(nm, args[2])
	print("mundo: ", error_string(e1), "  HUD: ", error_string(e2))
	quit(0 if e1 == OK and e2 == OK else 1)
