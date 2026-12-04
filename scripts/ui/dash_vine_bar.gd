class_name DashVineBar
extends Control

# Barra de recarga do espaço (dash/Esquivando/Fenda/Adrenalina): vinha fina
# pendurada embaixo da barra de HP de vinha, mesma família visual. Coordenadas
# 1× do HudFrame a partir de y=ORIGIN_Y (escalada 3× junto com ele).
# Camadas geradas por _dev/ferramentas-ui/desenhar_barra_hp.gd (build_cd).
#  - recarregando: enchimento azul cresce com a frente clara ondulando
#  - pronto: pisca claro uma vez e fica com um reflexo passando

const TEX_BACK: Texture2D = preload("res://assets/Hud/barra_hp/recarga fundo.png")
const TEX_FRONT: Texture2D = preload("res://assets/Hud/barra_hp/recarga frente.png")

const ORIGIN_Y: int = 44  # linha do HudFrame onde a textura começa
# Retângulo do enchimento (local, 1×).
const X0: int = 45
const X1: int = 145
const Y0: int = 12
const Y1: int = 18
const WIDTH: int = X1 - X0 + 1

const C_HL := Color("a8d4ff")
const C_SHEEN := Color("6fb0ff")
const C_BODY := Color("4a86e0")
const C_SHADE := Color("2f5ab0")
const C_FRONT := Color("d8ecff")
const C_SHIMMER := Color("e8f4ff")

var ratio: float = 1.0
var ready_now: bool = true
var attaches_below: bool = false:
	set(value):
		attaches_below = value
		queue_redraw()

var _shown: float = 1.0
var _ready_flash: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(TEX_BACK.get_width(), TEX_BACK.get_height())


func set_progress(p_ratio: float, p_ready: bool) -> void:
	if p_ready and not ready_now:
		_ready_flash = 1.0
	ratio = clampf(p_ratio, 0.0, 1.0)
	ready_now = p_ready
	if ratio < _shown:
		_shown = ratio  # recomeçou a recarga: esvazia na hora


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_shown = lerpf(_shown, ratio, minf(delta * 14.0, 1.0))
	_ready_flash = maxf(_ready_flash - delta * 3.0, 0.0)
	queue_redraw()


func _draw() -> void:
	if attaches_below:
		# Espelha a vinha em torno do enchimento, com as gavinhas voltadas para o HP.
		draw_set_transform(Vector2(0, Y0 + Y1 + 1), 0.0, Vector2(1, -1))
	draw_texture(TEX_BACK, Vector2.ZERO)
	var fx: int = X0 + int(round(_shown * WIDTH))
	if fx > X0:
		var glow: float = _ready_flash * 0.45
		var w: float = fx - X0
		draw_rect(Rect2(X0, Y0, w, 1), C_HL.lerp(Color.WHITE, glow))
		draw_rect(Rect2(X0, Y0 + 1, w, 1), C_SHEEN.lerp(Color.WHITE, glow))
		draw_rect(Rect2(X0, Y0 + 2, w, Y1 - Y0 - 3), C_BODY.lerp(Color.WHITE, glow))
		draw_rect(Rect2(X0, Y1 - 1, w, 2), C_SHADE.lerp(Color.WHITE, glow))
		if ready_now:
			# Reflexo diagonal passando de tempos em tempos.
			var cycle: float = fmod(_t, 2.4)
			var sx: float = X0 - 8.0 + cycle * 70.0
			for y in range(Y0, Y1 + 1):
				var px: int = int(sx) - (y - Y0)
				for i in 3:
					if px + i >= X0 and px + i <= X1:
						draw_rect(Rect2(px + i, y, 1, 1), C_SHIMMER if i == 1 else C_HL)
		else:
			for y in range(Y0, Y1 + 1):
				var off: int = int(round(sin(_t * 6.0 + y) * 0.7))
				draw_rect(Rect2(clampi(fx - 1 + off, X0, X1), y, 1, 1), C_FRONT)
	draw_texture(TEX_FRONT, Vector2.ZERO)
