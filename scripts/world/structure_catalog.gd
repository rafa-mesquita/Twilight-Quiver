class_name StructureCatalog
extends RefCounted

# Catálogo único das estruturas compráveis (loja, painel de dev). `name`/`desc`
# são keys de tradução. Preço por nível = PRICE_BY_LEVEL (igual pra todas).
const PRICE_BY_LEVEL: Array[int] = [7, 11, 25]
const ENTRIES: Array[Dictionary] = [
	{"id": "arrow_tower", "scene": "res://scenes/world/structures/arrow_tower.tscn", "name": "SHOP_TOWER_NAME", "desc": "SHOP_TOWER_DESC"},
	{"id": "lightning_obelisk", "scene": "res://scenes/world/structures/lightning_obelisk.tscn", "name": "SHOP_STRUCT_LIGHTNING_OBELISK_NAME", "desc": "SHOP_STRUCT_LIGHTNING_OBELISK_DESC"},
	{"id": "thorn_barricade", "scene": "res://scenes/world/structures/thorn_barricade.tscn", "name": "SHOP_STRUCT_THORN_BARRICADE_NAME", "desc": "SHOP_STRUCT_THORN_BARRICADE_DESC"},
	{"id": "war_banner", "scene": "res://scenes/world/structures/war_banner.tscn", "name": "SHOP_STRUCT_WAR_BANNER_NAME", "desc": "SHOP_STRUCT_WAR_BANNER_DESC"},
	{"id": "frost_tower", "scene": "res://scenes/world/structures/frost_tower.tscn", "name": "SHOP_STRUCT_FROST_TOWER_NAME", "desc": "SHOP_STRUCT_FROST_TOWER_DESC"},
	{"id": "healing_fountain", "scene": "res://scenes/world/structures/healing_fountain.tscn", "name": "SHOP_STRUCT_HEALING_FOUNTAIN_NAME", "desc": "SHOP_STRUCT_HEALING_FOUNTAIN_DESC"},
	{"id": "swamp_totem", "scene": "res://scenes/world/structures/swamp_totem.tscn", "name": "SHOP_STRUCT_SWAMP_TOTEM_NAME", "desc": "SHOP_STRUCT_SWAMP_TOTEM_DESC"},
]


static func by_id(id: String) -> Dictionary:
	for e in ENTRIES:
		if String(e["id"]) == id:
			return e
	return {}


static func id_for_scene(scene_path: String) -> String:
	for e in ENTRIES:
		if String(e["scene"]) == scene_path:
			return String(e["id"])
	return ""


# Ids do catálogo já possuídos (vivos ou escombro), a partir de
# wave_manager.owned_structures ([{scene_path, position, instance}]). Entradas que
# não são do catálogo (ex: claudio_druida) são ignoradas.
static func owned_ids(owned_structures: Array) -> Array[String]:
	var out: Array[String] = []
	for entry in owned_structures:
		var id: String = id_for_scene(String((entry as Dictionary).get("scene_path", "")))
		if id != "" and not out.has(id):
			out.append(id)
	return out


# Até 2 ofertas pra loja, a partir de {id: nível} (levels_by_id). Cada oferta:
# {"id", "level": nível-alvo, "upgrade": bool}. Novas (não possuídas) entram no
# nível 1; possuídas abaixo do teto viram melhoria (nível + 1). Enquanto houver
# estrutura não possuída, no máximo 1 vaga é melhoria. Nunca repete id.
static func roll_offers(levels: Dictionary) -> Array[Dictionary]:
	var news: Array[Dictionary] = []
	var upgrades: Array[Dictionary] = []
	for e in ENTRIES:
		var id: String = String(e["id"])
		if not levels.has(id):
			news.append({"id": id, "level": 1, "upgrade": false})
		elif int(levels[id]) < Structure.MAX_LEVEL:
			upgrades.append({"id": id, "level": int(levels[id]) + 1, "upgrade": true})
	news.shuffle()
	upgrades.shuffle()
	var out: Array[Dictionary] = []
	if not news.is_empty():
		out.append(news.pop_back())
		var rest: Array[Dictionary] = news + upgrades
		if not rest.is_empty():
			out.append(rest[randi() % rest.size()])
	else:
		for i in mini(2, upgrades.size()):
			out.append(upgrades[i])
	out.shuffle()  # a melhoria não fica sempre na 2ª vaga
	return out


# Presente grátis da wave 7: {"id", "upgrade"}. Sorteia entre as NÃO possuídas
# (upgrade=false); se todas possuídas, entre as abaixo do nível 3 (upgrade=true);
# {} se tudo no teto.
static func pick_free_gift(levels: Dictionary) -> Dictionary:
	var news: Array[String] = []
	var ups: Array[String] = []
	for e in ENTRIES:
		var id: String = String(e["id"])
		if not levels.has(id):
			news.append(id)
		elif int(levels[id]) < Structure.MAX_LEVEL:
			ups.append(id)
	if not news.is_empty():
		return {"id": news[randi() % news.size()], "upgrade": false}
	if not ups.is_empty():
		return {"id": ups[randi() % ups.size()], "upgrade": true}
	return {}


# Pontos livres: descarta qualquer ponto a menos de `min_dist` de um ponto
# ocupado (estruturas possuídas, inclusive as estocadas sem instância).
static func filter_free_spots(spots: Array[Vector2], occupied: Array[Vector2], min_dist: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for sp in spots:
		var free: bool = true
		for oc in occupied:
			if sp.distance_to(oc) < min_dist:
				free = false
				break
		if free:
			out.append(sp)
	return out


static func price_for_level(level: int) -> int:
	return PRICE_BY_LEVEL[clampi(level, 1, PRICE_BY_LEVEL.size()) - 1]


# {id: nível} das estruturas possuídas; entry sem "level" conta como 1.
static func levels_by_id(owned_structures: Array) -> Dictionary:
	var out: Dictionary = {}
	for entry in owned_structures:
		var id: String = id_for_scene(String((entry as Dictionary).get("scene_path", "")))
		if id != "":
			out[id] = int((entry as Dictionary).get("level", 1))
	return out


# Sobe o nível da entry (máx 3) e zera dead_for. {} se não possui ou já no teto.
# Não mexe na instância.
static func upgrade_entry(owned_structures: Array, id: String) -> Dictionary:
	for entry in owned_structures:
		if id_for_scene(String((entry as Dictionary).get("scene_path", ""))) != id:
			continue
		var lvl: int = int(entry.get("level", 1))
		if lvl >= Structure.MAX_LEVEL:
			return {}
		entry["level"] = lvl + 1
		entry["dead_for"] = 0.0
		return entry
	return {}
