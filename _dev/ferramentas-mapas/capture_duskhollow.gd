extends SceneTree
# Gera assets/Hud/maps/duskhollow.png (imagem do card do mapa 1 na tela de
# escolha de mapa): roda o main.tscn sem HUD e sem player, camera 2x no centro
# do mapa, e recorta 572x358 (casa, pinheiros, caminho; sem bordas do mapa).
# Precisa de janela (NAO headless):
#   "$G" --path . --audio-driver Dummy -s "$PWD/_dev/ferramentas-mapas/capture_duskhollow.gd"

var _frames: int = 0
var _inst: Node

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	_inst = ps.instantiate()
	var cam: Camera2D = _inst.get_node("Camera2D")
	cam.set_script(null)
	for c in _inst.get_children():
		if c is CanvasLayer:
			c.visible = false
	root.add_child(_inst)
	cam.zoom = Vector2(2, 2)
	cam.limit_left = -100000
	cam.limit_top = -100000
	cam.limit_right = 100000
	cam.limit_bottom = 100000
	cam.position = Vector2(250.5, 151)
	cam.make_current()

func _process(_d: float) -> bool:
	_frames += 1
	for c in _inst.get_children():
		if c is CanvasLayer:
			c.visible = false
	# Esconder o player pausa o jogo; joga ele pra fora da camera.
	var pl: Node = _inst.get_node_or_null("Entities/Player")
	if pl:
		pl.global_position = Vector2(9000, 9000)
	if _frames == 40:
		var img: Image = root.get_texture().get_image().get_region(Rect2i(470, 40, 572, 358))
		img.save_png(ProjectSettings.globalize_path("res://assets/Hud/maps/duskhollow.png"))
		print("saved ", img.get_size())
		quit()
	return false
