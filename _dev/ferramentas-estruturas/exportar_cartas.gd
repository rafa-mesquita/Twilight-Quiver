extends SceneTree

# Reexporta os PNGs das cartas de estrutura a partir dos .aseprite (depois que o
# Rafa edita no Aseprite): achata as camadas de cada frame (lado a lado) e salva
# assets/Hud/shop/estrutura/<id>.png. Imprime as cores mais usadas de cada carta
# pra conferir se a cor do título (ESTRUTURA_TITLE_COLORS) ainda combina.
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/exportar_cartas.gd"

const Prop = preload("res://_dev/ferramentas-estruturas/propagar_edicao.gd")
const DIR := "res://assets/Hud/shop/estrutura/"
const IDS := ["lightning_obelisk", "thorn_barricade", "war_banner", "frost_tower", "healing_fountain", "arrow_tower", "swamp_totem"]


func _initialize() -> void:
	var reader = Prop.new()
	for id in IDS:
		var doc: Dictionary = reader.read_ase(DIR + id + ".aseprite")
		if doc.is_empty():
			print(id, ": ERRO ao ler")
			continue
		var w: int = doc["width"]
		var h: int = doc["height"]
		var n: int = doc["frames"].size()
		var flat := Image.create(w * n, h, false, Image.FORMAT_RGBA8)
		for f in n:
			for l in doc["frames"][f]:
				if l != null:
					flat.blend_rect(l, Rect2i(0, 0, w, h), Vector2i(f * w, 0))
		flat.save_png(ProjectSettings.globalize_path(DIR + id + ".png"))
		var count := {}
		for y in h:
			for x in w * n:
				var c := flat.get_pixel(x, y)
				if c.a > 0.0:
					count[c.to_html(false)] = int(count.get(c.to_html(false), 0)) + 1
		var keys := count.keys()
		keys.sort_custom(func(a, b): return count[a] > count[b])
		print("%s: %dx%d, %d frame(s), camadas %s, cores %s" % [id, w, h, doc["frames"].size(), doc["layers"], keys.slice(0, 5)])
	quit()
