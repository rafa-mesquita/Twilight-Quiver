extends RefCounted

# Lê .aseprite RGBA salvo pelo próprio Aseprite (spec: github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md).
# Devolve {frames, width, height, layers: [nome...], tags: [{name, from, to}],
#          cels: {"f:l": Image RGBA8 do tamanho do CANVAS, já posicionada}}.
# Trata cel raw (0), vinculado (1) e zlib (2) e a posição x/y do cel.

const CHUNK_LAYER: int = 0x2004
const CHUNK_CEL: int = 0x2005
const CHUNK_TAGS: int = 0x2018


static func read(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	var s := StreamPeerBuffer.new()
	s.data_array = bytes
	s.seek(6)
	var nframes: int = s.get_u16()
	var w: int = s.get_u16()
	var h: int = s.get_u16()
	var depth: int = s.get_u16()
	var out := {"frames": nframes, "width": w, "height": h, "layers": [], "tags": [], "cels": {}}
	if depth != 32:
		push_error("aseprite_reader: só RGBA (32bpp) — arquivo tem %d" % depth)
		return out
	var links: Array = []  # [f, li, frame_alvo]
	var pos: int = 128
	for f in nframes:
		s.seek(pos)
		var fsize: int = s.get_u32()
		s.seek(pos + 6)
		var old_n: int = s.get_u16()
		s.seek(pos + 12)
		var nchunks: int = s.get_u32()
		if nchunks == 0:
			nchunks = old_n
		var cpos: int = pos + 16
		for c in nchunks:
			s.seek(cpos)
			var csize: int = s.get_u32()
			var ctype: int = s.get_u16()
			var d: int = cpos + 6
			if ctype == CHUNK_LAYER:
				s.seek(d + 16)
				var n: int = s.get_u16()
				out["layers"].append(bytes.slice(d + 18, d + 18 + n).get_string_from_utf8())
			elif ctype == CHUNK_TAGS:
				s.seek(d)
				var ntags: int = s.get_u16()
				var tp: int = d + 10
				for t in ntags:
					s.seek(tp)
					var from: int = s.get_u16()
					var to: int = s.get_u16()
					s.seek(tp + 17)
					var n2: int = s.get_u16()
					out["tags"].append({"name": bytes.slice(tp + 19, tp + 19 + n2).get_string_from_utf8(), "from": from, "to": to})
					tp += 19 + n2
			elif ctype == CHUNK_CEL:
				s.seek(d)
				var li: int = s.get_u16()
				var cx: int = s.get_16()
				var cy: int = s.get_16()
				s.seek(d + 7)
				var ctyp: int = s.get_u16()
				if ctyp == 1:
					s.seek(d + 16)
					links.append([f, li, s.get_u16()])
				elif ctyp == 0 or ctyp == 2:
					s.seek(d + 16)
					var cw: int = s.get_u16()
					var ch: int = s.get_u16()
					var data := bytes.slice(d + 20, cpos + csize)
					var raw: PackedByteArray = data if ctyp == 0 else data.decompress(cw * ch * 4, FileAccess.COMPRESSION_DEFLATE)
					var cel := Image.create_from_data(cw, ch, false, Image.FORMAT_RGBA8, raw)
					var canvas := Image.create(w, h, false, Image.FORMAT_RGBA8)
					canvas.blit_rect(cel, Rect2i(0, 0, cw, ch), Vector2i(cx, cy))
					out["cels"]["%d:%d" % [f, li]] = canvas
			cpos += csize
		pos += fsize
	for l in links:
		var key := "%d:%d" % [l[2], l[1]]
		if out["cels"].has(key):
			out["cels"]["%d:%d" % [l[0], l[1]]] = (out["cels"][key] as Image).duplicate()
	return out
