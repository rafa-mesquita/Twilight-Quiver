extends SceneTree
# Gera assets/Hud/maps/duskhollow.png (imagem do card do mapa 1 na tela de
# escolha de mapa): roda o main.tscn sem HUD e sem player, camera 2x no centro
# do mapa, e recorta 572x358 (casa, pinheiros, caminho; sem bordas do mapa).
# O ciclo do dia (DayCycle) é travado numa wave pra foto sair com o tom, as
# sombras projetadas e os postes daquele "horário" (2026-12-03: wave 10).
# Precisa de janela (NAO headless):
#   "$G" --path . --audio-driver Dummy -s "$PWD/_dev/ferramentas-mapas/capture_duskhollow.gd" [-- <wave> [saida.png]]

const DEFAULT_WAVE: int = 10  # escolhido pelo Rafa (meio-termo entre pôr do sol e crepúsculo)
const OUT: String = "res://assets/Hud/maps/duskhollow.png"

var _frames: int = 0
var _inst: Node
var _wave: int = DEFAULT_WAVE
var _out: String = ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_wave = int(args[0])
	_out = args[1] if args.size() > 1 else ProjectSettings.globalize_path(OUT)
	var ps: PackedScene = load("res://scenes/main.tscn")
	_inst = ps.instantiate()
	var cam: Camera2D = _inst.get_node("Camera2D")
	cam.set_script(null)
	for c in _inst.get_children():
		if c is CanvasLayer:
			c.visible = false
	root.add_child(_inst)
	current_scene = _inst  # o wave_manager só cria o DayCycle com current_scene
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
	# A HUD pausa quando a janela perde o foco (alt+tab): fecha a pausa e
	# recomeça a contagem, senão a foto sai escura com "PAUSADO".
	var hud: Node = get_first_node_in_group("hud")
	if paused or (hud != null and bool(hud.get("_pause_visible"))):
		if hud != null and hud.has_method("_close_pause"):
			hud._close_pause()
		paused = false
		_frames = mini(_frames, 20)
	var dc := get_first_node_in_group(DayCycle.GROUP) as DayCycle
	if dc != null:
		dc.reset_to_wave(_wave)
	if _frames == 40:
		if dc == null:
			push_warning("DayCycle não encontrado: foto sem ciclo do dia")
		var img: Image = root.get_texture().get_image().get_region(Rect2i(470, 40, 572, 358))
		img.save_png(_out)
		print("saved wave=%d %s" % [_wave, img.get_size()])
		quit()
	return false
