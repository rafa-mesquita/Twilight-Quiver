class_name HpVineBar
extends Control

# Barra de HP de vinha que sai do hexágono do contador de mobs (opção B, dez/2026).
# Desenha em coordenadas 1× do HudFrame (é escalada 3× junto com ele):
#   fundo (moldura de vinha) → sangue animado → frente (gavinha/nós por cima do
#   sangue) → garras no hexágono (só com o contador visível) → pingos.
# Camadas geradas por _dev/ferramentas-ui/desenhar_barra_hp.gd.
#  - dano: a frente do sangue cai na hora, o pedaço perdido vira coágulo escuro
#    (pisca claro) e escorre depois de um instante; pingam gotas pra baixo
#  - cura: o sangue avança devagar com a frente brilhando
#  - HP baixo (≤30%): batimento cardíaco no brilho + gotejando
#  - em repouso: glóbulos correndo, bolhinhas, reflexo passando, frente ondulando

const TEX_BACK: Texture2D = preload("res://assets/Hud/barra_hp/vinha fundo.png")
const TEX_FRONT: Texture2D = preload("res://assets/Hud/barra_hp/vinha frente.png")
const TEX_GRIPS: Texture2D = preload("res://assets/Hud/barra_hp/vinha garras.png")

# Retângulo do sangue (1×, mesmas constantes do gerador).
const X0: int = 45
const X1: int = 145
const Y0: int = 31
const Y1: int = 40
const WIDTH: int = X1 - X0 + 1

const B_HL := Color("d8584a")
const B_SHEEN := Color("b8302e")
const B_BODY := Color("9a1c20")
const B_SHADE := Color("701417")
const B_FRONT := Color("f07a5c")
const B_HEAL := Color("ffb48c")
const B_CELL := Color("c4443c")
const B_CELL_HI := Color("dc6a56")
const B_CLOT := Color("4a0f14")
const B_CLOT_TOP := Color("5e1a1e")
const B_HIT := Color("f4a890")

const CHIP_HOLD: float = 0.35  # coágulo parado antes de escorrer
const CHIP_SPEED: float = 0.6  # fração/s que o coágulo escorre
const HEAL_SPEED: float = 0.8  # fração/s que a cura avança
const LOW_HP: float = 0.3
const CELL_COUNT: int = 5

var ratio: float = 1.0  # HP alvo (0..1)
var frame_ref: CanvasItem  # HudFrame: garras só aparecem com ele visível

var _shown: float = 1.0
var _chip: float = 1.0
var _chip_hold: float = 0.0
var _hit_flash: float = 0.0
var _heal_glow: float = 0.0
var _has_value: bool = false
var _t: float = 0.0
var _cells: Array = []  # [fase_px, velocidade_px, linha]
var _bubbles: Array = []  # [x, y, velocidade]
var _bubble_cd: float = 0.4
var _drips: Array = []  # [x, y, vy, vida]
var _low_drip_cd: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(TEX_BACK.get_width(), TEX_BACK.get_height())
	for i in CELL_COUNT:
		_cells.append([randf() * WIDTH, randf_range(3.0, 7.0), i % 3])


func set_hp(current: float, maximum: float) -> void:
	var r: float = 0.0 if maximum <= 0.0 else clampf(current / maximum, 0.0, 1.0)
	if not _has_value:
		_has_value = true
		ratio = r
		_shown = r
		_chip = r
		return
	if r < ratio - 0.0001:
		_chip = maxf(_chip, _shown)
		_chip_hold = CHIP_HOLD
		_hit_flash = 1.0
		var lost: float = _shown - r
		_shown = r
		_spawn_drips(r, lost)
	elif r > ratio + 0.0001:
		_heal_glow = 1.0
	ratio = r


func _spawn_drips(from_ratio: float, lost: float) -> void:
	var n: int = clampi(1 + int(lost * 12.0), 1, 4)
	var xa: float = X0 + from_ratio * WIDTH
	var xb: float = xa + maxf(lost * WIDTH, 2.0)
	for i in n:
		_drips.append([randf_range(xa, xb), float(Y1 + 4), randf_range(0.0, 15.0), randf_range(0.45, 0.7)])


func _fill_x(r: float) -> int:
	return X0 + int(round(r * WIDTH))


func _heartbeat() -> float:
	var p: float = fmod(_t, 1.1)
	return exp(-pow(p / 0.07, 2.0)) + 0.6 * exp(-pow((p - 0.22) / 0.07, 2.0))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _shown < ratio:
		_shown = move_toward(_shown, ratio, delta * HEAL_SPEED)
	elif _shown > ratio:
		_shown = ratio
	_chip_hold -= delta
	if _chip_hold <= 0.0:
		_chip = move_toward(_chip, _shown, delta * CHIP_SPEED)
	_chip = maxf(_chip, _shown)
	_hit_flash = maxf(_hit_flash - delta * 6.0, 0.0)
	_heal_glow = maxf(_heal_glow - delta * 1.5, 0.0)
	var fx: int = _fill_x(_shown)
	_bubble_cd -= delta
	if _bubble_cd <= 0.0 and fx - X0 > 8:
		_bubble_cd = randf_range(0.35, 0.9)
		_bubbles.append([randi_range(X0 + 2, fx - 3), float(Y1 - 1), randf_range(5.0, 9.0)])
	for b in _bubbles:
		b[1] -= b[2] * delta
	_bubbles = _bubbles.filter(func(b): return b[1] > float(Y0 + 1) and b[0] < fx - 1)
	if ratio > 0.0 and ratio <= LOW_HP:
		_low_drip_cd -= delta
		if _low_drip_cd <= 0.0:
			_low_drip_cd = randf_range(0.9, 1.6)
			_drips.append([randf_range(X0 + 2, maxf(fx - 2, X0 + 3)), float(Y1 + 4), 0.0, 0.6])
	for d in _drips:
		d[2] += 160.0 * delta
		d[1] += d[2] * delta
		d[3] -= delta
	_drips = _drips.filter(func(d): return d[3] > 0.0)
	queue_redraw()


func _draw() -> void:
	draw_texture(TEX_BACK, Vector2.ZERO)
	var fx: int = _fill_x(_shown)
	var cx: int = _fill_x(_chip)
	# Coágulo: o pedaço que acabou de ser perdido.
	if cx > fx:
		var clot := B_CLOT.lerp(B_HIT, _hit_flash * 0.7)
		draw_rect(Rect2(fx, Y0, cx - fx, Y1 - Y0 + 1), clot)
		draw_rect(Rect2(fx, Y0, cx - fx, 1), B_CLOT_TOP.lerp(B_HIT, _hit_flash * 0.7))
	if fx > X0:
		var glow: float = _hit_flash * 0.3 + _heal_glow * 0.12
		if ratio <= LOW_HP and ratio > 0.0:
			glow += _heartbeat() * 0.18
		var w: float = fx - X0
		draw_rect(Rect2(X0, Y0, w, 1), B_HL.lerp(Color.WHITE, glow))
		draw_rect(Rect2(X0, Y0 + 1, w, 1), B_SHEEN.lerp(Color.WHITE, glow))
		draw_rect(Rect2(X0, Y0 + 2, w, Y1 - Y0 - 3), B_BODY.lerp(Color.WHITE, glow))
		draw_rect(Rect2(X0, Y1 - 1, w, 2), B_SHADE.lerp(Color.WHITE, glow))
		# Reflexo correndo pela linha de cima.
		var span: float = w + 24.0
		var sx: float = X0 - 12.0 + fmod(_t * 28.0, span)
		for i in 5:
			var px: int = int(sx) + i
			if px >= X0 and px < fx - 1:
				draw_rect(Rect2(px, Y0, 1, 1), B_FRONT if i in [1, 2, 3] else B_HL.lerp(B_FRONT, 0.5))
		# Glóbulos correndo devagar.
		if w > 6.0:
			for c in _cells:
				var cxp: int = X0 + int(fposmod(float(c[0]) + _t * float(c[1]), w - 3.0))
				var cyp: int = Y0 + 3 + int(c[2]) * 2 + int(round(sin(_t * 1.3 + float(c[0])) * 0.8))
				draw_rect(Rect2(cxp, cyp, 2, 2), B_CELL)
				draw_rect(Rect2(cxp, cyp, 1, 1), B_CELL_HI)
		for b in _bubbles:
			draw_rect(Rect2(int(b[0]), int(b[1]), 1, 1), B_HL)
		# Frente do sangue ondulando (brilha na cura).
		var front_col := B_FRONT.lerp(B_HEAL, _heal_glow)
		for y in range(Y0, Y1 + 1):
			var off: int = int(round(sin(_t * 4.0 + y * 0.8) * 0.7))
			var x: int = clampi(fx - 1 + off, X0, X1)
			draw_rect(Rect2(x, y, 1, 1), front_col)
	draw_texture(TEX_FRONT, Vector2.ZERO)
	if frame_ref == null or frame_ref.visible:
		draw_texture(TEX_GRIPS, Vector2.ZERO)
	for d in _drips:
		var a: float = clampf(float(d[3]) / 0.25, 0.0, 1.0)
		draw_rect(Rect2(int(d[0]), int(d[1]), 1, 2), Color(B_BODY, a))
		draw_rect(Rect2(int(d[0]), int(d[1]), 1, 1), Color(B_HL, a))
