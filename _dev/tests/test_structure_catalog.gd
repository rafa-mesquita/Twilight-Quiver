extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	check(StructureCatalog.ENTRIES.size() == 6, "catalogo tem 6 estruturas")
	check(StructureCatalog.id_for_scene("res://scenes/world/structures/arrow_tower.tscn") == "arrow_tower", "id_for_scene acha a torre")
	check(StructureCatalog.id_for_scene("res://scenes/allies/claudio_druida.tscn") == "", "claudio nao e estrutura do catalogo")
	check(int(StructureCatalog.by_id("thorn_barricade").get("base_price", 0)) == 6, "preco base da barricada = 6")
	var owned: Array = [
		{"scene_path": "res://scenes/world/structures/arrow_tower.tscn"},
		{"scene_path": "res://scenes/world/structures/arrow_tower.tscn"},
		{"scene_path": "res://scenes/allies/claudio_druida.tscn"},
	]
	var ids: Array[String] = StructureCatalog.owned_ids(owned)
	check(ids.size() == 1 and ids[0] == "arrow_tower", "owned_ids sem repeticao e ignora claudio")
	var pool: Array[Dictionary] = StructureCatalog.roll_available(owned)
	var pool_ids: Array = pool.map(func(e): return e["id"])
	check(pool.size() == 5 and not pool_ids.has("arrow_tower"), "roll_available tira o que ja tem")
	for e in StructureCatalog.ENTRIES:
		check(ResourceLoader.exists(String(e["scene"])), "cena existe: " + String(e["id"]))
	quit(1 if failures > 0 else 0)
