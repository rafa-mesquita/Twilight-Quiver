extends SceneTree

# Tela de escolha de mapa (scripts/ui/map_select.gd): formatação do recorde,
# dados dos mapas, assets e traduções.

const _CSV_PATH: String = "res://assets/i18n/translations.csv"
const _KEYS: Array[String] = [
	"MENU_MAP_SELECT_TITLE", "MENU_MAP_DUSKHOLLOW", "MENU_MAP_RUNEVAULT",
	"MENU_MAP_BEST_WAVE", "MENU_MAP_BEST_TIME21", "MENU_MAP_COMING_SOON",
	"MENU_MAP_COMING_SOON_DESC", "MENU_MAP_BOSS_MAGE_MONKEY", "MENU_MAP_BOSS_DUSKROSE",
	"MENU_MAP_BOSS_DEFEATED", "MENU_MAP_BOSS_UNDEFEATED",
]

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _load_csv() -> Dictionary:
	var out: Dictionary = {}
	var f := FileAccess.open(_CSV_PATH, FileAccess.READ)
	if f == null:
		return out
	f.get_csv_line()  # header
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if row.size() > 0 and row[0] != "":
			out[row[0]] = row
	return out

func _initialize() -> void:
	var ms: GDScript = load("res://scripts/ui/map_select.gd")
	check(ms != null, "map_select.gd carrega")
	if ms == null:
		print("FAILURES: ", failures)
		quit(1)
		return
	check(ms.format_time(0) == "—", "format_time(0) = —")
	check(ms.format_time(-1) == "—", "format_time(-1) = —")
	check(ms.format_time(754000) == "12:34", "format_time(754000) = 12:34")
	check(ms.format_time(59999) == "0:59", "format_time(59999) = 0:59")
	check(ms.MAPS.size() == 2, "2 mapas")
	var dusk: Dictionary = ms.get_map("duskhollow")
	check(bool(dusk.get("unlocked", false)), "duskhollow liberado")
	var boss_ids: Array = []
	for b in dusk.get("bosses", []):
		boss_ids.append(b.get("id", ""))
	check(boss_ids == ["mage_monkey", "duskrose"], "duskhollow: bosses mage_monkey e duskrose")
	var rune: Dictionary = ms.get_map("runevault")
	check(not rune.is_empty() and not bool(rune.get("unlocked", true)), "runevault travado")
	check(ms.get_map("nao_existe").is_empty(), "get_map de id inexistente = {}")
	var csv: Dictionary = _load_csv()
	var keys: Array[String] = _KEYS.duplicate()
	for m in ms.MAPS:
		check(ResourceLoader.exists(m.get("image", "")), "imagem existe: %s" % m.get("image", ""))
		keys.append(m.get("name_key", ""))
		for b in m.get("bosses", []):
			var sf: SpriteFrames = ms.boss_sprite_frames(b.get("scene", ""))
			check(sf != null, "SpriteFrames do boss lido da cena: %s" % b.get("id", ""))
			check(sf != null and sf.has_animation(&"idle") and sf.get_frame_count(&"idle") >= 2, "boss tem idle animado (>= 2 frames): %s" % b.get("id", ""))
			keys.append(b.get("name_key", ""))
	for k in keys:
		var row: PackedStringArray = csv.get(k, PackedStringArray())
		var ok: bool = row.size() >= 5
		for i in range(1, 5):
			if ok and row[i].strip_edges() == "":
				ok = false
		check(ok, "key com 4 traduções: %s" % k)
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
