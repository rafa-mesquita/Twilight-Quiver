extends SceneTree

# Monta os .aseprite de origem de uma skin a partir dos PNGs dos slots, com as
# mesmas camadas/tags das outras skins (generaliza montar_aseprite_pirata.gd).
# Rodar: Godot_console --headless --path . -s _dev/ferramentas-skin/montar_aseprite_skin.gd -- <Nome> <CorpoMundo> <cabeca_hud> [fem] [force]
#   ex.: -- Noturno Urban_Noturno urban_noturno
#   ex.: -- Feminina Default default fem
#   ex.: -- Forest_Archer Default default fem
#   ex.: -- Gingerale Default default fem (fontes Gingerale_F.aseprite)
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


func accessory(root: String, dir: String, name: String, feminine: bool) -> Image:
	var path := dir + "/" + name + ".png"
	if feminine and FileAccess.file_exists(root + "fem/" + path):
		return png(root + "fem/" + path)
	return png(root + path)


func bow(gear: String, side: String, feminine: bool) -> Image:
	var roots := [P + "fem/", P] if feminine else [P]
	for root: String in roots:
		for suffix: String in [side, side.capitalize(), side.to_upper()]:
			var path := root + "bow/" + gear + "_" + suffix + ".png"
			if FileAccess.file_exists(path):
				return png(path)
	return png(P + "bow/" + gear + "_" + side + ".png")


func world(nm: String, body: String, feminine: bool, output: String) -> Error:
	var base_path := P + "fem/" if feminine else P
	var default_fem := feminine and nm == "Feminina"
	var part := "Default" if default_fem else nm
	var hair := "Long_Hair" if default_fem else nm
	var gear := "Default" if feminine and nm == "Forest_Archer" else part
	var layers := ["Arco", "Player Skin", "Legs", "Aljava", "Shirt", "Cape", "Hair", "Arco Front"]
	var src := {
		"Arco": bow(gear, "back", feminine),
		"Player Skin": png(base_path + "skin/" + body + ".png"),
		"Legs": png(base_path + "legs/" + part + ".png"),
		"Aljava": accessory(P, "quiver", gear, feminine),
		"Shirt": png(base_path + "shirt/" + part + ".png"),
		"Cape": accessory(P, "cape", part, feminine),
		"Hair": accessory(P, "hair", hair, feminine),
	}
	var front := bow(gear, "front", feminine)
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
	return W.write(output, 32, 32, layers, frames, tags)


func hud(nm: String, head: String, feminine: bool, output: String) -> Error:
	var base_path := H + "fem/" if feminine else H
	var default_fem := feminine and nm == "Feminina"
	var part := "default" if default_fem else nm.to_lower()
	var hair := "long_hair" if default_fem else part
	var mask := "default" if feminine and nm == "Forest_Archer" else part
	var layers := ["FUNDO", "Rosto + Olho", "Roupa", "Mask", "Cabelo", "Borda"]
	var bg := Image.create(66, 66, false, Image.FORMAT_RGBA8)
	bg.fill(BG)
	var src := {
		"Rosto + Olho": png(base_path + "head/" + head + ".png"),
		"Roupa": png(base_path + "shirt/" + part + ".png"),
		"Mask": accessory(H, "cape", mask, feminine),
		"Cabelo": accessory(H, "hair", hair, feminine),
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
	return W.write(output, 66, 66, layers, frames, [])


func _initialize() -> void:
	var options := OS.get_cmdline_user_args()
	var args := Array(options).filter(func(arg: String) -> bool: return arg not in ["fem", "force"])
	if args.size() < 3:
		print("uso: -- <Nome> <CorpoMundo> <cabeca_hud> [fem] [force]")
		quit(2)
		return
	var nm: String = args[0]
	var force := options.has("force")
	var feminine := options.has("fem")
	var filename := nm + "_F" if feminine and FileAccess.file_exists(P + "shirt/" + nm + ".png") else nm
	var wpath := ProjectSettings.globalize_path(P + "fullSkins/" + filename + ".aseprite")
	var hpath := ProjectSettings.globalize_path(H + filename + ".aseprite")
	var e1 := OK
	var e2 := OK
	if FileAccess.file_exists(wpath) and not force:
		print("mundo: PULADO (", nm, ".aseprite já existe; use -- force)")
	else:
		e1 = world(nm, args[1], feminine, wpath)
	if FileAccess.file_exists(hpath) and not force:
		print("HUD: PULADO (", nm, ".aseprite já existe; use -- force)")
	else:
		e2 = hud(nm, args[2], feminine, hpath)
	print("mundo: ", error_string(e1), "  HUD: ", error_string(e2))
	quit(0 if e1 == OK and e2 == OK else 1)
