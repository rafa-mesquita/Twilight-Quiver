extends Node
# Vídeo de uma skin qualquer (ferramenta de dev). ⚠ Salva o loadout do kit no
# user://settings.cfg REAL: faça backup antes e restaure depois. Grava, conforme
# os args depois do "--":
#   <Kit> select : tela Player (skin_select.tscn)
#   <Kit> game   : wave 5 com godmode, andando/atirando/dashando sozinho
#   (opcional) zoom : aproxima a câmera 2.2x
# Rodar: Godot_console --path . --write-movie out.avi --fixed-fps 30 --quit-after N
#        res://_dev/ferramentas-skin/video_skin.tscn -- Conde game zoom

var p: Node2D
var t := 0.0
var _dirs := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
var _dashes := [5.5, 10.5]
var mode := "game"
var kit := "Conde"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		kit = args[0]
	if args.size() > 1:
		mode = args[1]
	process_mode = Node.PROCESS_MODE_ALWAYS
	SkinLoadout.save_loadout(SkinLoadout.get_parts_by_skin_name(kit))
	if mode == "select":
		add_child(load("res://scenes/ui/skin_select.tscn").instantiate())
		return
	GameState.dev_godmode = true
	add_child(load("res://scenes/main.tscn").instantiate())
	await get_tree().create_timer(0.8).timeout
	p = get_tree().get_first_node_in_group("player") as Node2D
	p.has_dash = true
	get_tree().get_first_node_in_group("wave_manager").dev_start_wave(5)
	# "-- game zoom": aproxima a câmera 2.2x pra ver a skin de perto.
	if args.has("zoom"):
		var cam := get_viewport().get_camera_2d()
		if cam != null:
			cam.zoom *= 2.2


func _set_move(v: Vector2) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	if v.x > 0: Input.action_press("move_right")
	if v.x < 0: Input.action_press("move_left")
	if v.y > 0: Input.action_press("move_down")
	if v.y < 0: Input.action_press("move_up")


func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node2D and is_instance_valid(e):
			var d: float = (e as Node2D).global_position.distance_to(p.global_position)
			if d < bd:
				bd = d
				best = e
	return best


func _process(delta: float) -> void:
	if p == null or not is_instance_valid(p):
		return
	# Janela perdeu foco durante a gravação → HUD auto-pausa; fecha a pausa.
	if get_tree().paused:
		for n in get_tree().get_first_node_in_group("wave_manager").get_children():
			if n.has_method("_close_pause"):
				n._close_pause()
		return
	t += delta
	Input.action_release("dash")
	if not _dashes.is_empty() and t >= _dashes[0]:
		_dashes.pop_front()
		Input.action_press("dash")
	# Ciclo de 2.4s: 0.9s andando numa direção, 1.5s atirando no inimigo mais perto.
	var cyc := fmod(t, 2.4)
	var k := int(t / 2.4) % _dirs.size()
	if cyc < 0.9:
		_set_move(_dirs[k])
		return
	_set_move(Vector2.ZERO)
	if p.can_attack and not p.is_attacking:
		var e := _nearest_enemy()
		var target: Vector2 = e.global_position if e != null else p.global_position + Vector2(120, -30)
		p._start_attack()
		p.locked_facing_left = target.x < p.global_position.x
		var muzzle := p.global_position + Vector2(-p.muzzle_offset_x if p.locked_facing_left else p.muzzle_offset_x, p.muzzle.position.y)
		p.locked_aim_dir = (target - muzzle).normalized()
