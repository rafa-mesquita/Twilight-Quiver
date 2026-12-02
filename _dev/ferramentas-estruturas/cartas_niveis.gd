extends SceneTree

# Transforma cada carta de estrutura em 3 frames (nível 1/2/3) com marquinhas de nível.
# Copia as camadas do frame 1 (arte do Rafa, intocada) pros 3 frames e adiciona a camada
# "Nível" por cima, só com as marquinhas NOVAS. A marquinha 2x1 que o Rafa já desenhou em
# (35..36, 12) (no placeholder da torre: 36..37) é a marquinha nº 1 (nível 1 = nada adicionado); as outras seguem o passo de
# 4px das cartas de status, centradas nela (nível 2 cobre a marquinha dele com a cor do fundo,
# na camada Nível). Cor = cor da marquinha dele em (35,12).
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/cartas_niveis.gd"
# Aborta pra cartas que já têm 3 frames / camada Nível (restaure do git antes de rerodar).

const Prop = preload("res://_dev/ferramentas-estruturas/propagar_edicao.gd")
const Writer = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const DIR := "res://assets/Hud/shop/estrutura/"
const IDS := ["lightning_obelisk", "thorn_barricade", "war_banner", "frost_tower", "healing_fountain", "arrow_tower", "swamp_totem"]
# A Torre de Flechas não tem .aseprite próprio: nasce do placeholder (camada Fundo).
const PLACEHOLDER_PNG := DIR + "estrutura card placeholder.png"
const LAYER_NAME := "Nível"
const MARK_XS := [35, 36]  # x da marquinha 2x1 do Rafa (35..36; no placeholder da torre 36..37)
const PIP_Y := 12
# x inicial (largura 2) dos traços ADICIONADOS por nível.
const EXTRA_DX := [[], [-2, 2], [-4, 4]]  # deslocamento (px) em relação à marquinha
# No nível 2 a marquinha do Rafa (x35..36) é coberta na camada Nível com a cor de fundo.
const COVER_LEVEL := 1
# Efeitos de borda por nível: mesmas posições das cartas de status (iguais nas 4 linhas, ou seja
# independentes do ícone): pixels que diferem entre a coluna 0 e a coluna do nível, fora da janela
# das marquinhas. Na carta de status o pixel vira o tom escuro (mesma cor das marquinhas); aqui
# vira a cor da marquinha do Rafa, só onde a carta de estrutura tem a cor de moldura/fundo
# (pixels de ícone são pulados). Pintado na camada Nível.
const STATUS := "res://assets/Hud/shop/status/HP - atck speed - Move speed - Atck Dmg.png"
const PIP_WIN := Rect2i(26, 12, 19, 1)


func _initialize() -> void:
	var reader = Prop.new()
	for id in IDS:
		var path: String = DIR + id + ".aseprite"
		var doc: Dictionary
		if id == "arrow_tower" and not FileAccess.file_exists(ProjectSettings.globalize_path(path)):
			var ph := Image.load_from_file(ProjectSettings.globalize_path(PLACEHOLDER_PNG))
			ph.convert(Image.FORMAT_RGBA8)
			doc = {"width": ph.get_width(), "height": ph.get_height(), "layers": ["Fundo"], "frames": [[ph]]}
		else:
			doc = reader.read_ase(path)
		if doc.is_empty():
			print(id, ": ERRO ao ler")
			continue
		if doc["frames"].size() != 1 or doc["layers"].has(LAYER_NAME):
			print(id, ": ja tem ", doc["frames"].size(), " frames / camada Nível, pulando")
			continue
		var w: int = doc["width"]
		var h: int = doc["height"]
		var base := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for l in doc["frames"][0]:
			if l != null:
				base.blend_rect(l, Rect2i(0, 0, w, h), Vector2i.ZERO)
		var mx := -1
		for cand in MARK_XS:
			var m0 := base.get_pixel(cand, PIP_Y)
			if m0.a == 1.0 and m0 == base.get_pixel(cand + 1, PIP_Y) and base.get_pixel(cand - 1, PIP_Y) != m0 and base.get_pixel(cand + 2, PIP_Y) != m0:
				mx = cand
				break
		if mx < 0:
			print(id, ": SEM marquinha 2x1 em (35..36,12) nem (36..37,12)")
			quit(1)
			return
		var c0 := base.get_pixel(mx, PIP_Y)
		var fill := base.get_pixel(mx - 1, PIP_Y)
		if fill.a < 1.0 or fill != base.get_pixel(mx + 2, PIP_Y):
			print(id, ": fundo ao redor da marquinha nao e uniforme: ", fill.to_html(), " ", base.get_pixel(mx + 2, PIP_Y).to_html())
			quit(1)
			return
		print("%s: marquinha em x%d..%d, cor #%s" % [id, mx, mx + 1, c0.to_html(false)])
		var borders := _border_pixels(base, c0, id)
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
			if f == COVER_LEVEL:
				for dx in 2:
					pips.set_pixel(mx + dx, PIP_Y, fill)
			for p in borders[f]:
				pips.set_pixel(p.x, p.y, c0)
			for ddx in EXTRA_DX[f]:
				for dx in 2:
					pips.set_pixel(mx + ddx + dx, PIP_Y, c0)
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


# Pixels de borda a pintar por frame (0 = nível 1: nenhum).
func _border_pixels(base: Image, dark: Color, id: String) -> Array:
	var st := Image.load_from_file(STATUS)
	# Cor de moldura/fundo da carta de estrutura = cor mais comum sob cada cor da coluna 0 do status.
	var tally := {}
	for y in 17:
		for x in 65:
			var k := st.get_pixel(x, y).to_html()
			if not tally.has(k):
				tally[k] = {}
			var cs: String = base.get_pixel(x, y).to_html()
			tally[k][cs] = int(tally[k].get(cs, 0)) + 1
	var role := {}
	for k in ["45b989ff", "61c19aff"]:
		var best := ""
		for cs in tally[k]:
			if best == "" or tally[k][cs] > tally[k][best]:
				best = cs
		role[k] = best
	var out: Array = [[], [], []]
	for f in [1, 2]:
		var skipped := 0
		for y in 17:
			for x in 65:
				if PIP_WIN.has_point(Vector2i(x, y)):
					continue
				var a := st.get_pixel(f * 65 + x, y)
				var b := st.get_pixel(x, y)
				if a == b:
					continue
				var rk := b.to_html()
				if role.has(rk) and base.get_pixel(x, y).to_html() == role[rk]:
					out[f].append(Vector2i(x, y))
				else:
					skipped += 1
		print("%s: nível %d: %d pixels de borda (+%d de ícone pulados)" % [id, f + 1, out[f].size(), skipped])
	return out
