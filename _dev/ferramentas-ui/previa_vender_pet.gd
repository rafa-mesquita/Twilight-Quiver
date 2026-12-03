extends SceneTree

# Prévia: loja com 2 pets comprados, pra ver o botão "Vender" embaixo dos chips.
# Rodar com janela: "$G" --path . --resolution 1920x1080 -s "$PWD/_dev/ferramentas-ui/previa_vender_pet.gd" -- <saida.png>

class FakeWM extends Node:
	var wave_number: int = 4
	var wave_active: bool = false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var wm := FakeWM.new()
	wm.add_to_group("wave_manager")
	world.add_child(wm)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	var player: Node2D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(-2000, -2000)
	world.add_child(player)
	await process_frame
	player.set("gold", 60)
	player.set("leno_level", 2)
	player.set("tilisko_level", 1)
	var shop: Node = load("res://scenes/ui/wave_shop.tscn").instantiate()
	world.add_child(shop)
	for k in 30:
		await process_frame
	shop.call("_refresh_pets_box")
	for k in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "user://previa_vender_pet.png")
	quit()
