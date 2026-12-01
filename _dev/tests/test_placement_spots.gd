extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var spots: Array[Vector2] = [Vector2(0, 0), Vector2(100, 0), Vector2(200, 0)]
	var none: Array[Vector2] = []
	check(StructureCatalog.filter_free_spots(spots, none, 40.0).size() == 3, "sem ocupados mantem todos")
	var occ: Array[Vector2] = [Vector2(10, 10), Vector2(300, 300)]
	var r := StructureCatalog.filter_free_spots(spots, occ, 40.0)
	check(r.size() == 2 and not r.has(Vector2(0, 0)), "ponto perto de ocupado sai")
	var all: Array[Vector2] = [Vector2(0, 0), Vector2(100, 0), Vector2(200, 0)]
	check(StructureCatalog.filter_free_spots(spots, all, 40.0).is_empty(), "tudo ocupado devolve vazio")
	var edge: Array[Vector2] = [Vector2(40, 0)]
	check(StructureCatalog.filter_free_spots([Vector2(0, 0)], edge, 40.0).size() == 1, "distancia exata de 40 conta como livre")
	quit(1 if failures > 0 else 0)
