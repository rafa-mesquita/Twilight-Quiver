extends SceneTree
# Prévia: arena da Duskrose (waves 14/21) com o crepúsculo da run — tom do mundo,
# sombras projetadas nos props da arena e postes acesos. Tira 2 fotos:
#   antes  = como era (arena neutra: sem tom, sem sombra)
#   depois = arena no crepúsculo (DayCycle.attach_arena)
# Precisa de janela (NAO headless):
#   "$G" --path . --audio-driver Dummy -s "$PWD/_dev/ferramentas-mapas/capture_arena_crepusculo.gd" -- <pasta_saida>

const WAVE: int = 14

var _frames: int = 0
var _inst: Node
var _out_dir: String = ""
var _arena_ready: bool = false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	var ps: PackedScene = load("res://scenes/main.tscn")
	_inst = ps.instantiate()
	var cam: Camera2D = _inst.get_node("Camera2D")
	cam.set_script(null)
	root.add_child(_inst)
	current_scene = _inst  # o wave_manager só cria o DayCycle com current_scene
	cam.zoom = Vector2(2, 2)
	cam.limit_left = -100000
	cam.limit_top = -100000
	cam.limit_right = 100000
	cam.limit_bottom = 100000
	cam.position = Vector2(250.5, 151)
	cam.make_current()


func _hide_ui() -> void:
	for c in _inst.get_children():
		if c is CanvasLayer:
			c.visible = false
	var pl: Node = _inst.get_node_or_null("Entities/Player")
	if pl:
		pl.global_position = Vector2(9000, 9000)
	var hud: Node = get_first_node_in_group("hud")
	if paused or (hud != null and bool(hud.get("_pause_visible"))):
		if hud != null and hud.has_method("_close_pause"):
			hud._close_pause()
		paused = false


func _process(_d: float) -> bool:
	_frames += 1
	_hide_ui()
	var dc := get_first_node_in_group(DayCycle.GROUP) as DayCycle
	var wm := get_first_node_in_group("wave_manager")
	if dc == null or wm == null:
		return false
	if not _arena_ready and _frames >= 10:
		var world := get_first_node_in_group("world")
		wm._set_main_map_hidden(true)
		wm._set_main_entities_props_hidden(true)
		wm._spawn_wave14_map(world)
		wm._set_wave14_props_hidden(true)
		_arena_ready = true
	if not _arena_ready:
		return false
	dc.reset_to_wave(WAVE)
	var antes: bool = _frames < 60
	if antes:
		# Simula o comportamento antigo: tom neutro, sombras escondidas, postes da cena.
		dc._cm.color = Color.WHITE
		for sh in dc._shadows:
			if is_instance_valid(sh):
				sh.visible = false
	else:
		for sh in dc._shadows:
			if is_instance_valid(sh):
				sh.visible = true
	if _frames == 50:
		_save("arena_antes.png")
	if _frames == 100:
		_save("arena_depois.png")
		return true
	return false


func _save(file_name: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out_dir.path_join(file_name)
	img.save_png(path)
	print("salvo: ", path)
