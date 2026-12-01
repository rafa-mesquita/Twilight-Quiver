extends SceneTree

# Replica nos outros frames uma edição que o Rafa fez à mão no frame 1 de um
# .aseprite. Compara o arquivo ANTES da edição com o DEPOIS, camada por camada:
# todo pixel que mudou no frame 1 é copiado pros outros frames, mas só onde
# aquele pixel era igual ao do frame 1 original (partes estáticas, como base e
# porta). O que anima de frame a frame fica intocado. Depois reexporta os PNGs.
#
# Rodar: "$G" --headless --path . -s "$PWD/_dev/ferramentas-estruturas/propagar_edicao.gd" \
#          -- <antes.aseprite> <depois.aseprite> <nome da estrutura> <palavra quebrada>
# ex: ... -- /tmp/antes.aseprite "assets/estruturas/torre glacial.aseprite" "torre glacial" quebrada

const AsepriteWriter = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
const CHUNK_LAYER: int = 0x2004
const CHUNK_CEL: int = 0x2005
const CHUNK_TAGS: int = 0x2018
const OUT_DIR := "res://assets/estruturas/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4:
		print("uso: -- <antes> <depois> <nome> <quebrado|quebrada>")
		quit(1)
		return
	var before := read_ase(args[0])
	var after := read_ase(args[1])
	var name: String = args[2]
	var broken_word: String = args[3]
	if before.is_empty() or after.is_empty():
		quit(1)
		return
	var nframes: int = after["frames"].size()
	var nlayers: int = after["layers"].size()
	print("antes: %d frames, camadas %s" % [before["frames"].size(), before["layers"]])
	print("depois: %d frames, camadas %s" % [nframes, after["layers"]])
	var w: int = after["width"]
	var h: int = after["height"]
	var total_copied := 0
	for li in nlayers:
		var lname: String = after["layers"][li]
		var bli: int = (before["layers"] as Array).find(lname)
		var orig0: Image = _cel_or_empty(before, 0, bli, w, h) if bli >= 0 else Image.create(w, h, false, Image.FORMAT_RGBA8)
		var edit0: Image = _cel_or_empty(after, 0, li, w, h)
		var changed: Array[Vector2i] = []
		for y in h:
			for x in w:
				if orig0.get_pixel(x, y) != edit0.get_pixel(x, y):
					changed.append(Vector2i(x, y))
		print("camada '%s': %d pixels editados no frame 1" % [lname, changed.size()])
		if changed.is_empty():
			continue
		for f in range(1, nframes):
			var origf: Image = _cel_or_empty(before, f, bli, w, h) if bli >= 0 else Image.create(w, h, false, Image.FORMAT_RGBA8)
			var cur: Image = _cel_or_empty(after, f, li, w, h)
			var copied := 0
			var skipped := 0
			for p in changed:
				# Só onde o frame f era igual ao frame 1 original (parte estática).
				if origf.get_pixel(p.x, p.y) == orig0.get_pixel(p.x, p.y):
					cur.set_pixel(p.x, p.y, edit0.get_pixel(p.x, p.y))
					copied += 1
				else:
					skipped += 1
			after["frames"][f][li] = cur
			total_copied += copied
			print("  frame %d: %d copiados, %d pulados (pixel animado)" % [f + 1, copied, skipped])
	# Regrava o .aseprite com os frames atualizados (camadas e tags preservadas).
	var frames: Array = []
	for f in nframes:
		var row: Array = []
		for li in nlayers:
			row.append(_cel_or_empty(after, f, li, w, h))
		frames.append(row)
	var err := AsepriteWriter.write(ProjectSettings.globalize_path(args[1]) if args[1].begins_with("res://") else args[1],
		w, h, after["layers"], frames, after["tags"])
	print("aseprite regravado: ", "OK" if err == OK else "ERRO %d" % err)
	# Reexporta o que o jogo usa: sheet dos 3 frames de idle + frame quebrado.
	var sheet := Image.create(w * 3, h, false, Image.FORMAT_RGBA8)
	for f in 3:
		sheet.blit_rect(_flatten(frames[f], w, h), Rect2i(0, 0, w, h), Vector2i(w * f, 0))
	sheet.save_png(ProjectSettings.globalize_path(OUT_DIR + name + ".png"))
	_flatten(frames[3], w, h).save_png(ProjectSettings.globalize_path(OUT_DIR + name + " " + broken_word + ".png"))
	print("PNGs exportados; total de pixels copiados: ", total_copied)
	quit()


func _cel_or_empty(doc: Dictionary, f: int, li: int, w: int, h: int) -> Image:
	if f < doc["frames"].size() and li >= 0 and li < (doc["frames"][f] as Array).size() and doc["frames"][f][li] != null:
		return (doc["frames"][f][li] as Image).duplicate()
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


func _flatten(layers: Array, w: int, h: int) -> Image:
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for l in layers:
		if l != null:
			out.blend_rect(l, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return out


# Leitor completo o bastante pra arquivos salvos pelo Aseprite: RGBA, cels
# recortados com posição (x, y), cels linkados (tipo 1), comprimidos (tipo 2) e
# raw (tipo 0). Devolve {width, height, layers[], tags[{name,from,to}],
# frames[f][l] = Image do canvas inteiro ou null}.
func read_ase(path: String) -> Dictionary:
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
	var bytes := FileAccess.get_file_as_bytes(abs_path)
	if bytes.is_empty():
		print("nao consegui ler ", abs_path)
		return {}
	var s := StreamPeerBuffer.new()
	s.data_array = bytes
	s.seek(6)
	var nframes: int = s.get_u16()
	var w: int = s.get_u16()
	var h: int = s.get_u16()
	var depth: int = s.get_u16()
	if depth != 32:
		print("profundidade de cor %d nao suportada (so RGBA)" % depth)
		return {}
	var layers: Array = []
	var tags: Array = []
	var frames: Array = []
	var pos: int = 128
	for f in nframes:
		s.seek(pos)
		var fsize: int = s.get_u32()
		s.seek(pos + 6)
		var old_chunks: int = s.get_u16()
		s.seek(pos + 12)
		var nchunks: int = s.get_u32()
		if nchunks == 0:
			nchunks = old_chunks
		var row: Array = []
		var cpos: int = pos + 16
		for c in nchunks:
			s.seek(cpos)
			var csize: int = s.get_u32()
			var ctype: int = s.get_u16()
			if ctype == CHUNK_LAYER:
				s.seek(cpos + 6 + 16)
				var n: int = s.get_u16()
				layers.append(bytes.slice(cpos + 6 + 18, cpos + 6 + 18 + n).get_string_from_utf8())
			elif ctype == CHUNK_TAGS:
				s.seek(cpos + 6)
				var ntags: int = s.get_u16()
				var tp: int = cpos + 6 + 10
				for t in ntags:
					s.seek(tp)
					var from: int = s.get_u16()
					var to: int = s.get_u16()
					s.seek(tp + 17)
					var n2: int = s.get_u16()
					tags.append({"name": bytes.slice(tp + 19, tp + 19 + n2).get_string_from_utf8(), "from": from, "to": to})
					tp += 19 + n2
			elif ctype == CHUNK_CEL:
				s.seek(cpos + 6)
				var li: int = s.get_u16()
				var cx: int = s.get_16()
				var cy: int = s.get_16()
				s.seek(cpos + 6 + 7)
				var ctp: int = s.get_u16()
				while row.size() <= li:
					row.append(null)
				if ctp == 1:
					s.seek(cpos + 6 + 16)
					var linked: int = s.get_u16()
					row[li] = (frames[linked][li] as Image).duplicate() if linked < frames.size() and li < (frames[linked] as Array).size() and frames[linked][li] != null else null
				elif ctp == 0 or ctp == 2:
					s.seek(cpos + 6 + 16)
					var cw: int = s.get_u16()
					var ch: int = s.get_u16()
					var data := bytes.slice(cpos + 6 + 20, cpos + csize)
					var raw: PackedByteArray = data if ctp == 0 else data.decompress(cw * ch * 4, FileAccess.COMPRESSION_DEFLATE)
					var cel := Image.create_from_data(cw, ch, false, Image.FORMAT_RGBA8, raw)
					var full := Image.create(w, h, false, Image.FORMAT_RGBA8)
					full.blit_rect(cel, Rect2i(0, 0, cw, ch), Vector2i(cx, cy))
					row[li] = full
			cpos += csize
		while row.size() < layers.size():
			row.append(null)
		frames.append(row)
		pos += fsize
	return {"width": w, "height": h, "layers": layers, "tags": tags, "frames": frames}
