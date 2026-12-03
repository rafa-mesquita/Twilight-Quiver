extends SceneTree

# Prévia do indicador de borda (opção B) na HUD real: torre atacada à direita e
# 2 últimos inimigos fora da tela (cima-esquerda e baixo).
# Rodar com janela: "$G" --path . --resolution 1920x1080 -s "$PWD/_dev/ferramentas-ui/previa_indicador_hud.gd" -- <saida.png>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var bg := ColorRect.new()
	bg.color = Color("6b5560")
	bg.size = Vector2(4000, 3000)
	bg.position = Vector2(-2000, -1500)
	world.add_child(bg)
	var fwm := Node.new()
	fwm.add_to_group("wave_manager")
	world.add_child(fwm)
	var cam := Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await process_frame
	var view: Vector2 = root.get_visible_rect().size
	var tower := Node2D.new()
	world.add_child(tower)
	tower.global_position = Vector2(view.x * 1.5, view.y * 0.2)
	var e1 := Node2D.new()
	world.add_child(e1)
	e1.global_position = Vector2(-view.x * 1.2, -view.y * 0.9)
	var e2 := Node2D.new()
	world.add_child(e2)
	e2.global_position = Vector2(view.x * 0.1, view.y * 1.4)
	for k in 40:
		hud.notify_tower_attacked(tower)
		hud.update_last_enemies_indicator([e1, e2])
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "user://previa_indicador_hud.png")
	quit()
