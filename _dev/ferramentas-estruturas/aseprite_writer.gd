extends RefCounted

# Escreve .aseprite RGBA (spec: github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md).
# layers: nomes de trás pra frente. frames[f][l]: Image RGBA8 do tamanho do canvas
# (ou null = cel vazio). tags: [{name, from, to}].

const MAGIC_FILE: int = 0xA5E0
const MAGIC_FRAME: int = 0xF1FA
const CHUNK_LAYER: int = 0x2004
const CHUNK_CEL: int = 0x2005
const CHUNK_TAGS: int = 0x2018


static func write(path: String, w: int, h: int, layers: Array, frames: Array, tags: Array, frame_ms: int = 250) -> Error:
	var body := PackedByteArray()
	for fi in frames.size():
		var chunks: Array[PackedByteArray] = []
		if fi == 0:
			for li in layers.size():
				chunks.append(_layer_chunk(String(layers[li])))
			if not tags.is_empty():
				chunks.append(_tags_chunk(tags))
		for li in layers.size():
			var im: Image = frames[fi][li]
			if im != null:
				chunks.append(_cel_chunk(li, im))
		var data := PackedByteArray()
		for c in chunks:
			data.append_array(c)
		var fh := StreamPeerBuffer.new()
		fh.put_u32(16 + data.size())
		fh.put_u16(MAGIC_FRAME)
		fh.put_u16(mini(chunks.size(), 0xFFFF))
		fh.put_u16(frame_ms)
		fh.put_u8(0)
		fh.put_u8(0)
		fh.put_u32(chunks.size())
		body.append_array(fh.data_array)
		body.append_array(data)
	var hd := StreamPeerBuffer.new()
	hd.put_u32(128 + body.size())
	hd.put_u16(MAGIC_FILE)
	hd.put_u16(frames.size())
	hd.put_u16(w)
	hd.put_u16(h)
	hd.put_u16(32)  # RGBA
	hd.put_u32(1)  # flag: opacidade de camada válida
	hd.put_u16(frame_ms)
	hd.put_u32(0)
	hd.put_u32(0)
	hd.put_u8(0)  # índice transparente (só pra paleta)
	for i in 3:
		hd.put_u8(0)
	hd.put_u16(0)  # número de cores
	hd.put_u8(1)  # pixel width
	hd.put_u8(1)  # pixel height
	hd.put_16(0)
	hd.put_16(0)
	hd.put_u16(16)
	hd.put_u16(16)
	for i in 84:
		hd.put_u8(0)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(hd.data_array)
	file.store_buffer(body)
	file.close()
	return OK


static func _chunk(type: int, data: PackedByteArray) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u32(6 + data.size())
	s.put_u16(type)
	s.put_data(data)
	return s.data_array


static func _put_string(s: StreamPeerBuffer, text: String) -> void:
	var b := text.to_utf8_buffer()
	s.put_u16(b.size())
	s.put_data(b)


static func _layer_chunk(name: String) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u16(3)  # visível + editável
	s.put_u16(0)  # camada normal
	s.put_u16(0)  # nível de filho
	s.put_u16(0)
	s.put_u16(0)
	s.put_u16(0)  # blend normal
	s.put_u8(255)
	for i in 3:
		s.put_u8(0)
	_put_string(s, name)
	return _chunk(CHUNK_LAYER, s.data_array)


static func _cel_chunk(layer_index: int, im: Image) -> PackedByteArray:
	var img := im.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var s := StreamPeerBuffer.new()
	s.put_u16(layer_index)
	s.put_16(0)  # x
	s.put_16(0)  # y
	s.put_u8(255)
	s.put_u16(2)  # cel comprimido
	s.put_16(0)  # z-index
	for i in 5:
		s.put_u8(0)
	s.put_u16(img.get_width())
	s.put_u16(img.get_height())
	s.put_data(img.get_data().compress(FileAccess.COMPRESSION_DEFLATE))
	return _chunk(CHUNK_CEL, s.data_array)


static func _tags_chunk(tags: Array) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u16(tags.size())
	for i in 8:
		s.put_u8(0)
	for t in tags:
		s.put_u16(int(t["from"]))
		s.put_u16(int(t["to"]))
		s.put_u8(0)  # direção: forward
		s.put_u16(0)  # repeat
		for i in 6:
			s.put_u8(0)
		for i in 3:
			s.put_u8(0)  # cor (deprecated)
		s.put_u8(0)
		_put_string(s, String(t["name"]))
	return _chunk(CHUNK_TAGS, s.data_array)


# Leitura mínima pra validar o que foi escrito: {frames, width, height, layers,
# tags, cels{"frame:layer": Image}, zlib0, zlib1 (2 primeiros bytes do 1º cel)}.
static func read_back(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	var s := StreamPeerBuffer.new()
	s.data_array = bytes
	s.seek(6)
	var nframes: int = s.get_u16()
	var w: int = s.get_u16()
	var h: int = s.get_u16()
	var out := {"frames": nframes, "width": w, "height": h, "layers": [], "tags": [], "cels": {}}
	var pos: int = 128
	for f in nframes:
		s.seek(pos)
		var fsize: int = s.get_u32()
		s.seek(pos + 12)
		var nchunks: int = s.get_u32()
		var cpos: int = pos + 16
		for c in nchunks:
			s.seek(cpos)
			var csize: int = s.get_u32()
			var ctype: int = s.get_u16()
			if ctype == CHUNK_LAYER:
				s.seek(cpos + 6 + 16)
				var n: int = s.get_u16()
				out["layers"].append(bytes.slice(cpos + 6 + 18, cpos + 6 + 18 + n).get_string_from_utf8())
			elif ctype == CHUNK_TAGS:
				s.seek(cpos + 6)
				var ntags: int = s.get_u16()
				var tp: int = cpos + 6 + 10
				for t in ntags:
					s.seek(tp + 17)
					var n2: int = s.get_u16()
					out["tags"].append(bytes.slice(tp + 19, tp + 19 + n2).get_string_from_utf8())
					tp += 19 + n2
			elif ctype == CHUNK_CEL:
				s.seek(cpos + 6)
				var li: int = s.get_u16()
				s.seek(cpos + 6 + 16)
				var cw: int = s.get_u16()
				var ch: int = s.get_u16()
				var comp := bytes.slice(cpos + 6 + 20, cpos + csize)
				if not out.has("zlib0"):
					out["zlib0"] = comp[0]
					out["zlib1"] = comp[1]
				var raw := comp.decompress(cw * ch * 4, FileAccess.COMPRESSION_DEFLATE)
				out["cels"]["%d:%d" % [f, li]] = Image.create_from_data(cw, ch, false, Image.FORMAT_RGBA8, raw)
			cpos += csize
		pos += fsize
	return out
