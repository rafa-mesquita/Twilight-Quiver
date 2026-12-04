extends Node
# Vídeo da loja (wave shop) com o retrato de uma skin trocando o tom de pele: a
# skin fica (cabelo, camisa, capa/máscara) e só o corpo troca a cada SECS. Ferramenta
# de dev. ⚠ Salva o loadout no user://settings.cfg REAL: guarda os bytes no _ready e
# devolve no _exit_tree (faça backup externo também).
# Rodar: Godot_console --path . --write-movie out.avi --fixed-fps 30 --quit-after N
#        res://_dev/ferramentas-skin/video_loja_tons.tscn -- Conde

const SETTINGS := "user://settings.cfg"
const SECS := 2.5
# Kits cujo corpo vira o tom de pele mostrado (o 1º é o corpo da própria skin).
const BODY_KITS := ["Conde", "Default", "Gingerale", "Earthy", "Urban", "Hawk", "Red_Velvet", "Bluey", "Skeleton"]

var kit := "Conde"
var _bodies: Array = []   # [[nome, SkinPart], ...]
var _face: Node = null
var _label: Label
var _idx := -1
var _t := 0.0
var _saved: PackedByteArray
var _had_settings := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		kit = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	_had_settings = FileAccess.file_exists(SETTINGS)
	if _had_settings:
		_saved = FileAccess.get_file_as_bytes(SETTINGS)
	for k in BODY_KITS:
		var parts: Dictionary = SkinLoadout.get_parts_by_skin_name(k)
		var b: SkinPart = parts.get(&"body")
		if b != null:
			_bodies.append([b.display_name, b])
	SkinLoadout.save_loadout(SkinLoadout.get_parts_by_skin_name(kit))
	GameState.dev_godmode = true
	add_child(load("res://scenes/main.tscn").instantiate())
	await get_tree().create_timer(0.8).timeout
	DevActions.open_shop(get_tree())
	await get_tree().process_frame
	_face = _find_face(get_tree().root)
	var cl := CanvasLayer.new()
	cl.layer = 128
	add_child(cl)
	_label = Label.new()
	_label.position = Vector2(590, 1000)
	_label.add_theme_font_size_override("font_size", 40)
	_label.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
	_label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.15))
	_label.add_theme_constant_override("outline_size", 10)
	cl.add_child(_label)
	_next_body()


func _find_face(n: Node) -> Node:
	if n is ShopPlayerFace:
		return n
	for c in n.get_children():
		var f := _find_face(c)
		if f != null:
			return f
	return null


func _next_body() -> void:
	if _face == null or _bodies.is_empty():
		return
	_idx = (_idx + 1) % _bodies.size()
	var loadout: Dictionary = SkinLoadout.get_parts_by_skin_name(kit)
	loadout[&"body"] = _bodies[_idx][1]
	_face.apply_loadout(loadout)
	_label.text = "%s  ·  pele: %s" % [kit, _bodies[_idx][0]]


func _process(delta: float) -> void:
	if get_tree().paused:
		for n in get_tree().get_nodes_in_group("wave_manager"):
			for c in n.get_children():
				if c.has_method("_close_pause"):
					c._close_pause()
	if _face == null:
		return
	_t += delta
	if _t >= SECS:
		_t -= SECS
		_next_body()


func _exit_tree() -> void:
	if _had_settings:
		var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
		f.store_buffer(_saved)
		f.close()
