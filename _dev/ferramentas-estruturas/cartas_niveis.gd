extends SceneTree

# Transforma cada carta de estrutura em 3 frames (nível 1/2/3) com marquinhas de nível.
# Copia as camadas do frame 1 (arte do Rafa, intocada) pros 3 frames e adiciona a camada
# "Nível" por cima, só com as marquinhas (forma/posição iguais às das cartas de status:
# traços 2x1 em y=12, espaçados de 4px, centrados em x=37; cor = cor do título da carta).
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/cartas_niveis.gd"
# Idempotente só se o .aseprite ainda tem 1 frame; com 3 frames, aborta pra não duplicar.

const Prop = preload("res://_dev/ferramentas-estruturas/propagar_edicao.gd")
const Writer = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const DIR := "res://assets/Hud/shop/estrutura/"
const LAYER_NAME := "Nível"
const PIP_Y := 12
# x inicial de cada traço (largura 2) por nível.
const PIP_X := [[36], [34, 38], [32, 36, 40]]
const COLORS := {
	"lightning_obelisk": "3a3216",
	"thorn_barricade": "1e3822",
	"war_banner": "2a163f",
	"frost_tower": "173c5e",
	"healing_fountain": "143d69",
}


func _initialize() -> void:
	var reader = Prop.new()
	for id in COLORS:
		var path: String = DIR + id + ".aseprite"
		var doc: Dictionary = reader.read_ase(path)
		if doc.is_empty():
			print(id, ": ERRO ao ler")
			continue
		if doc["frames"].size() != 1 or doc["layers"].has(LAYER_NAME):
			print(id, ": ja tem ", doc["frames"].size(), " frames / camada Nível, pulando")
			continue
		var w: int = doc["width"]
		var h: int = doc["height"]
		var color := Color.html(COLORS[id])
		var layers: Array = doc["layers"].duplicate()
		layers.append(LAYER_NAME)
		var frames: Array = []
		var strip := Image.create(w * 3, h, false, Image.FORMAT_RGBA8)
		for f in 3:
			var row: Array = []
			var flat := Image.create(w, h, false, Image.FORMAT_RGBA8)
			for l in doc["frames"][0]:
				row.append(l)
				if l != null:
					flat.blend_rect(l, Rect2i(0, 0, w, h), Vector2i.ZERO)
			var pips := Image.create(w, h, false, Image.FORMAT_RGBA8)
			for x0 in PIP_X[f]:
				for dx in 2:
					pips.set_pixel(x0 + dx, PIP_Y, color)
			row.append(pips)
			flat.blend_rect(pips, Rect2i(0, 0, w, h), Vector2i.ZERO)
			strip.blit_rect(flat, Rect2i(0, 0, w, h), Vector2i(f * w, 0))
			frames.append(row)
		var err: Error = Writer.write(ProjectSettings.globalize_path(path), w, h, layers, frames, [])
		if err != OK:
			print(id, ": ERRO ao escrever ", err)
			continue
		strip.save_png(ProjectSettings.globalize_path(DIR + id + ".png"))
		print("%s: %dx%d, %d frames" % [id, strip.get_width(), strip.get_height(), frames.size()])
	quit()
