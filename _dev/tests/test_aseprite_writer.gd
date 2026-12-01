extends SceneTree

const AsepriteWriter = preload("res://_dev/ferramentas-estruturas/aseprite_writer.gd")
var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var a := Image.create(8, 6, false, Image.FORMAT_RGBA8)
	a.fill(Color(1, 0, 0, 1))
	var b := Image.create(8, 6, false, Image.FORMAT_RGBA8)
	b.set_pixel(3, 2, Color(0, 1, 0, 1))
	var path := OS.get_temp_dir().path_join("tq_test.aseprite")
	var err: Error = AsepriteWriter.write(path, 8, 6, ["Base", "Brilho"], [[a, b], [a, null]], [{"name": "idle", "from": 0, "to": 1}])
	check(err == OK, "write retorna OK")
	var back: Dictionary = AsepriteWriter.read_back(path)
	check(int(back.get("frames", 0)) == 2 and int(back.get("width", 0)) == 8 and int(back.get("height", 0)) == 6, "header: 2 frames 8x6")
	check((back.get("layers", []) as Array) == ["Base", "Brilho"], "nomes das camadas")
	check((back.get("tags", []) as Array) == ["idle"], "tag idle")
	var cels: Dictionary = back.get("cels", {})
	check(cels.has("0:0") and (cels["0:0"] as Image).get_data() == a.get_data(), "cel frame0/Base igual")
	check(cels.has("0:1") and (cels["0:1"] as Image).get_pixel(3, 2) == Color(0, 1, 0, 1), "cel frame0/Brilho igual")
	check(not cels.has("1:1"), "cel vazio nao e escrito")
	print("ZLIBHDR ", "%02X %02X" % [back.get("zlib0", 0), back.get("zlib1", 0)])
	quit(1 if failures > 0 else 0)
