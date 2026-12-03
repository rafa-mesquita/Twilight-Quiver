class_name DevCatalog
extends RefCounted

# Dados e logica pura do painel de dev (sem UI), pra ser testavel em headless.

const _Shop = preload("res://scripts/ui/wave_shop.gd")

# Ordem de exibicao. O grupo "structures" nasce vazio e e preenchido em groups().
const GROUPS: Array[Dictionary] = [
	{"id": "status", "label_key": "DEV_GROUP_STATUS", "exclusive_hint": false,
		"ids": ["damage", "hp", "armor", "attack_speed", "move_speed"]},
	{"id": "elemental", "label_key": "SHOP_UPG_CAT_ELEMENTAL", "exclusive_hint": true,
		"ids": ["fire_arrow", "curse_arrow", "chain_lightning", "ice_arrow", "stone_arrow", "tide_arrow"]},
	{"id": "arrow_mod", "label_key": "SHOP_UPG_CAT_ARROW_MOD", "exclusive_hint": true,
		"ids": ["perfuracao", "ricochet_arrow", "spectral_arrow"]},
	{"id": "volley", "label_key": "SHOP_UPG_CAT_ARROW_VOLLEY", "exclusive_hint": true,
		"ids": ["multi_arrow", "double_arrows", "arrow_rain"]},
	{"id": "mobility", "label_key": "SHOP_UPG_CAT_MOBILITY", "exclusive_hint": true,
		"ids": ["dash", "esquivando", "fenda", "adrenalina"]},
	{"id": "other", "label_key": "DEV_GROUP_OTHER", "exclusive_hint": false,
		"ids": ["graviton", "repulsor", "boomerang", "critical_chance", "tiger_claws", "gold_magnet", "life_steal"]},
	{"id": "allies", "label_key": "DEV_GROUP_ALLIES", "exclusive_hint": false,
		"ids": ["claudio_druida", "leno", "tilisko", "capivara_joe", "ting", "mini_mago", "arbusto"]},
	{"id": "structures", "label_key": "DEV_GROUP_STRUCTURES", "exclusive_hint": false, "ids": []},
]

const ENEMIES: Array[Dictionary] = [
	{"type": "monkey", "label_key": "DEV_ENEMY_MONKEY"},
	{"type": "mage", "label_key": "DEV_ENEMY_MAGE"},
	{"type": "summoner_mage", "label_key": "DEV_ENEMY_SUMMONER_MAGE"},
	{"type": "stone_cube", "label_key": "DEV_ENEMY_STONE_CUBE"},
	{"type": "fire_mage", "label_key": "DEV_ENEMY_FIRE_MAGE"},
	{"type": "ice_mage", "label_key": "DEV_ENEMY_ICE_MAGE"},
	{"type": "electric_mage", "label_key": "DEV_ENEMY_ELECTRIC_MAGE"},
	{"type": "dark_ball", "label_key": "DEV_ENEMY_DARK_BALL"},
	{"type": "insect", "label_key": "DEV_ENEMY_INSECT"},
]


# GROUPS com o grupo de estruturas preenchido a partir do StructureCatalog
# (fonte unica, assim estrutura nova aparece sozinha).
static func groups() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g in GROUPS:
		var copy: Dictionary = g.duplicate(true)
		if copy["id"] == "structures":
			var sids: Array[String] = []
			for e in StructureCatalog.ENTRIES:
				sids.append(String(e["id"]))
			copy["ids"] = sids
		out.append(copy)
	return out


# Tudo que nao e estrutura (status, upgrades, aliados), na ordem dos grupos.
static func upgrade_ids() -> Array[String]:
	var out: Array[String] = []
	for g in GROUPS:
		if g["id"] == "structures":
			continue
		for id in g["ids"]:
			out.append(String(id))
	return out


static func kind(id: String) -> String:
	if not StructureCatalog.by_id(id).is_empty():
		return "structure"
	for g in GROUPS:
		if id in g["ids"]:
			match String(g["id"]):
				"status": return "status"
				"allies": return "ally"
	return "upgrade"


# Status nao tem teto (0); estrutura usa o teto proprio; o resto vai ate 4.
static func max_level(id: String) -> int:
	match kind(id):
		"status": return 0
		"structure": return Structure.MAX_LEVEL
	return 4


static func title_key(id: String) -> String:
	if kind(id) == "structure":
		return String(StructureCatalog.by_id(id)["name"])
	return _Shop._augment_title_for(id)


static func desc_key(id: String, target_level: int) -> String:
	if kind(id) == "structure":
		return String(StructureCatalog.by_id(id)["desc"])
	# Claudio tem descricao propria fora das tabelas de upgrade da loja.
	if id == "claudio_druida":
		return "SHOP_CD_DESC_%d" % clampi(target_level, 1, 4)
	return _Shop._get_upgrade_desc(id, target_level)


static func exclusive_group(id: String) -> Array:
	for grp in _Shop.EXCLUSIVE_PAIRS:
		if id in grp:
			return grp
	return []


static func elemental_ids() -> Array:
	for g in GROUPS:
		if g["id"] == "elemental":
			return g["ids"]
	return []


static func ally_ids() -> Array:
	for g in GROUPS:
		if g["id"] == "allies":
			return g["ids"]
	return []


static func _owned_allies(levels: Dictionary) -> Array:
	var out: Array = []
	for a in ally_ids():
		if int(levels.get(a, 0)) > 0:
			out.append(a)
	return out


# {} se livre; senao o motivo do travamento. Quem ja tem o item nunca trava.
static func lock_reason(id: String, levels: Dictionary, pet_cap: int) -> Dictionary:
	if int(levels.get(id, 0)) > 0:
		return {}
	for other in exclusive_group(id):
		if other != id and int(levels.get(other, 0)) > 0:
			return {"type": "exclusive", "owner": String(other)}
	if kind(id) == "ally" and _owned_allies(levels).size() >= pet_cap:
		return {"type": "pet_cap", "cap": pet_cap}
	return {}


# Estado resultante de setar `id` no nivel `level`, pra o painel reaplicar do zero.
# Estruturas ficam de fora (sao instancias no mundo, nao niveis).
static func swap_snapshot(levels: Dictionary, id: String, level: int, enforce_rules: bool, pet_cap: int, pet_order: Array) -> Dictionary:
	var snap: Dictionary = {}
	for k in levels:
		if int(levels[k]) > 0 and kind(String(k)) != "structure":
			snap[k] = int(levels[k])
	if level > 0:
		snap[id] = level
	else:
		snap.erase(id)
	if enforce_rules:
		for other in exclusive_group(id):
			if other != id:
				snap.erase(other)
	if kind(id) == "ally" and _owned_allies(snap).size() > pet_cap:
		# Expulsa o aliado mais recente (fim de pet_order); sem historico, o ultimo da ordem do grupo.
		var order: Array = pet_order if not pet_order.is_empty() else ally_ids()
		for i in range(order.size() - 1, -1, -1):
			var cand = order[i]
			if cand != id and snap.has(cand):
				snap.erase(cand)
				break
	return snap


# Clicar na estrela do nivel atual rebaixa 1; em outra, vai direto pra ela.
static func click_target(current: int, clicked: int) -> int:
	return current - 1 if clicked == current else clicked


static func normalize(s: String) -> String:
	var t: String = s.to_lower()
	var map := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "ç": "c", "é": "e", "ê": "e", "è": "e",
		"í": "i", "ì": "i", "ó": "o", "ô": "o", "õ": "o", "ò": "o", "ú": "u", "ù": "u", "ü": "u"}
	for k in map:
		t = t.replace(k, map[k])
	return t


static func matches(display_name: String, query: String) -> bool:
	var q: String = normalize(query).strip_edges()
	if q == "":
		return true
	return normalize(display_name).contains(q)
