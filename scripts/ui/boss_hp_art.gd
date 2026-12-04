class_name BossHpArt
extends Control

# Barra de HP do boss repaginada (2026-12-03, Rafa escolheu "moldura C + efeito
# A" das prévias em _dev/ferramentas-ui/previa_barra_boss.gd):
#  - essência roxa com bolhas subindo, rastro lilás do dano (segura e escorre),
#    clarão no golpe, faíscas na ponta e pulso avermelhado com HP ≤ 25%
#  - por cima da moldura (camada "crest"): medalhão hexagonal com um olho que
#    olha em volta, pisca e fecha no golpe, e coroa de espinhos acima da barra
# Filha do ArtScale do BossHpBar (coords 1×, escala 3×), atrás das bordas; a
# camada da frente é um Control irmão desenhado via _draw_crest.

const BAR_W := 240
const FILL_Y0 := 4   # vão da moldura bossHotBar.png: linhas 4..19
const FILL_Y1 := 19
const CAP_W := 10

const C_LIGHT := Color("a5a4ca")
const C_MID := Color("3c3b5c")
const C_DARK := Color("171b35")
const P_LIGHT := Color("d59cf5")
const P_MAIN := Color("9a4fd0")
const P_DARK := Color("5e2a88")
const P_DEEP := Color("3e1a5e")
const P_BG := Color("1c1830")
const P_CHIP := Color("f3dcff")
const LOW_TINT := Color("ff5a8a")
const SPIKE_TIP := Color("e7c9ff")

# Estilo rosa (Duskrose, 2026-12-04): essência rosa pra diferenciar do Mage
# Monkey e pétala no medalhão no lugar do olho. Moldura/coroa iguais.
const STYLE_DEFAULT: StringName = &"default"
const STYLE_ROSE: StringName = &"rose"
const R_LIGHT := Color("ffc1df")
const R_MAIN := Color("e65c9c")
const R_DARK := Color("a8386c")
const R_DEEP := Color("6b1f45")
const R_BG := Color("2b1724")
const R_CHIP := Color("ffe2ef")
const R_LOW := Color("ff4a4a")
const R_VEIN := Color("c94683")

var style: StringName = STYLE_DEFAULT
var _pal_light: Color = P_LIGHT
var _pal_main: Color = P_MAIN
var _pal_dark: Color = P_DARK
var _pal_deep: Color = P_DEEP
var _pal_bg: Color = P_BG
var _pal_chip: Color = P_CHIP
var _pal_low: Color = LOW_TINT

const CHIP_HOLD: float = 0.45
const CHIP_DRAIN: float = 0.45  # fração da barra por segundo
const BIG_HIT: float = 0.06
const LOW_HP: float = 0.25

var crest: Control = null
var _cap_in: PackedInt32Array = PackedInt32Array()
var _t: float = 0.0
var _shown: float = 1.0
var _chip: float = 1.0
var _chip_hold: float = 0.0
var _flash: float = 0.0
var _blink: float = 0.0
var _snap: bool = true
var _sparks: Array = []  # [x, y, vy, vida]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(BAR_W, 24)
	_cap_in = cap_mask(load("res://assets/Hud/bossHotBar.png") as Texture2D)


## Por linha do vão (FILL_Y0..FILL_Y1): 1º x livre dentro da ponta da moldura.
static func cap_mask(tex: Texture2D) -> PackedInt32Array:
	var out := PackedInt32Array()
	var img: Image = tex.get_image() if tex != null else null
	if img != null and img.is_compressed():
		img.decompress()
	for y in range(FILL_Y0, FILL_Y1 + 1):
		var v: int = CAP_W
		if img != null:
			var seen := false
			for x in CAP_W:
				if img.get_pixel(x, y).a > 0.5:
					seen = true
				elif seen:
					v = x
					break
		out.append(v)
	return out


func set_style(s: StringName) -> void:
	style = s
	var rose: bool = s == STYLE_ROSE
	_pal_light = R_LIGHT if rose else P_LIGHT
	_pal_main = R_MAIN if rose else P_MAIN
	_pal_dark = R_DARK if rose else P_DARK
	_pal_deep = R_DEEP if rose else P_DEEP
	_pal_bg = R_BG if rose else P_BG
	_pal_chip = R_CHIP if rose else P_CHIP
	_pal_low = R_LOW if rose else LOW_TINT
	queue_redraw()
	if crest != null:
		crest.queue_redraw()


func palette() -> Dictionary:
	return {"light": _pal_light, "main": _pal_main, "dark": _pal_dark, "deep": _pal_deep,
		"bg": _pal_bg, "chip": _pal_chip, "low": _pal_low}


## O que vai no medalhão da esquerda: olho (padrão) ou pétala (Duskrose).
func crest_icon() -> String:
	return "petal" if style == STYLE_ROSE else "eye"


## Próximo set_ratio entra direto, sem animar (boss novo / barra reaparecendo).
func snap() -> void:
	_snap = true


func set_ratio(ratio: float) -> void:
	ratio = clampf(ratio, 0.0, 1.0)
	if _snap:
		_snap = false
		_shown = ratio
		_chip = ratio
		_chip_hold = 0.0
		_flash = 0.0
		return
	if ratio < _shown - 0.0001:
		var amount: float = _shown - ratio
		_shown = ratio
		_chip_hold = CHIP_HOLD
		_flash = 1.0 if amount > BIG_HIT else 0.6
		_blink = 0.35
		for i in 3:
			_sparks.append([BAR_W * ratio, randf_range(FILL_Y0, FILL_Y1), randf_range(-14.0, -6.0), 0.6])
	elif ratio > _shown:
		_shown = ratio
		_chip = maxf(_chip, ratio)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_flash = maxf(_flash - delta * 4.0, 0.0)
	_blink = maxf(_blink - delta, 0.0)
	if _chip_hold > 0.0:
		_chip_hold -= delta
	elif _chip > _shown:
		_chip = maxf(_chip - delta * CHIP_DRAIN, _shown)
	for s in _sparks:
		s[1] += s[2] * delta
		s[3] -= delta
	_sparks = _sparks.filter(func(s: Array) -> bool: return s[3] > 0.0)
	queue_redraw()
	if crest != null:
		crest.queue_redraw()


func _draw() -> void:
	var edge: int = int(round(BAR_W * _shown))
	var chip_edge: int = int(round(BAR_W * _chip))
	var low: bool = _shown <= LOW_HP and _shown > 0.0
	var pulse: float = (0.5 + 0.5 * sin(_t * 9.0)) if low else 0.0
	var rows: int = FILL_Y1 - FILL_Y0
	for x in BAR_W:
		var bub_x: float = fmod(float(x) * 7.31 + floorf(float(x) / 13.0) * 3.1, 13.0)
		var bub_y: float = float(FILL_Y1) - fmod(_t * (6.0 + fmod(float(x), 5.0)) + float(x) * 1.7, 13.0)
		for y in range(FILL_Y0, FILL_Y1 + 1):
			var ry: int = y - FILL_Y0
			var inset: int = _cap_in[ry] if ry < _cap_in.size() else 0
			if x < inset or BAR_W - 1 - x < inset:
				continue
			var c: Color
			if x < edge:
				if ry == 0:
					c = _pal_light
				elif ry >= rows - 1:
					c = _pal_dark
				else:
					c = _pal_main
				if ry > 9 and ry < rows - 1:
					c = c.lerp(_pal_dark, 0.35)
				if bub_x < 1.0 and absf(float(y) - bub_y) < 0.5:
					c = _pal_light
				if x >= edge - 1:
					c = c.lerp(Color.WHITE, 0.35)
				if low:
					c = c.lerp(_pal_low, pulse * 0.35)
			elif x < chip_edge:
				c = _pal_chip if ry < rows - 1 else _pal_chip.darkened(0.25)
			else:
				c = _pal_bg if ry > 0 else _pal_bg.lightened(0.08)
			if _flash > 0.0 and x < chip_edge:
				c = c.lerp(Color.WHITE, _flash * 0.5)
			draw_rect(Rect2(x, y, 1, 1), c)
	for s in _sparks:
		draw_rect(Rect2(floorf(s[0]), floorf(s[1]), 1, 1), Color(_pal_chip, clampf(s[3] / 0.5, 0.0, 1.0)))


func _px(ci: CanvasItem, x: int, y: int, c: Color) -> void:
	ci.draw_rect(Rect2(x, y, 1, 1), c)


# Pétala de rosa (11×13, x -5..5, dy -6..6): gota inclinada com a ponta presa
# embaixo à esquerda, borda de cima virada (C) e veio curvo (V).
# L claro · M meio · D escuro · C dobra clarinha · V veio · . vazio
const PETAL_ART: Array[String] = [
	"....LLLL...",
	"..LLCCCMLL.",
	".LCCMMMMMMD",
	".LCMMMMMMMD",
	"LMMMMVMMMMD",
	"LMMMMVMMMD.",
	".LMMMVMMMD.",
	".LMMVMMMD..",
	"..LMVMMD...",
	"..LMVMD....",
	"...LVD.....",
	"...LD......",
	"...D.......",
]


## Pétala da Duskrose no medalhão (no lugar do olho): balança devagar com a
## ponta presa, brilho do lado esquerdo, veio no meio; no golpe estremece e clareia.
func _draw_petal(ci: CanvasItem, cx: int, cy: int, low: bool) -> void:
	var sway: float = sin(_t * 1.2) * 1.3
	var shake: int = (1 if fmod(_t * 30.0, 2.0) < 1.0 else -1) if _blink > 0.0 else 0
	var hit: float = clampf(_blink * 2.0, 0.0, 0.6)
	var pulse: float = (0.5 + 0.5 * sin(_t * 9.0)) if low else 0.0
	for i in PETAL_ART.size():
		var dy: int = i - 6
		var row: String = PETAL_ART[i]
		var off: int = int(round(sway * float(6 - dy) / 12.0)) + shake
		for j in row.length():
			var ch: String = row[j]
			if ch == ".":
				continue
			var dx: int = j - 5
			var c: Color = _pal_main
			match ch:
				"L":
					c = _pal_light
				"D":
					c = _pal_dark
				"C":
					c = _pal_chip
				"V":
					c = R_VEIN
			if low:
				c = c.lerp(_pal_low, pulse * 0.45)
			if hit > 0.0:
				c = c.lerp(Color.WHITE, hit)
			_px(ci, cx + dx + off, cy + dy, c)
	var glow: float = 0.4 + 0.3 * sin(_t * 3.0)
	_px(ci, cx - 7, cy, Color(_pal_light, glow))
	_px(ci, cx + 7, cy, Color(_pal_light, glow))


## Camada da frente (em cima da moldura): medalhão com olho + coroa de espinhos.
func _draw_crest() -> void:
	if crest == null:
		return
	var ci: CanvasItem = crest
	var cx: int = 6
	var cy: int = 11
	for dy in range(-11, 12):
		var half: int = 10 - int(maxf(absf(dy) - 5.0, 0.0) * 0.9)
		for dx in range(-half, half + 1):
			var border: bool = absi(dx) >= half - 1 or absi(dy) >= 10
			var c: Color = C_DARK
			if border:
				c = C_LIGHT if (dy < 0 and dx < 0) or absi(dy) >= 11 else C_MID
			elif absi(dx) >= half - 2 or absi(dy) >= 9:
				c = C_MID
			_px(ci, cx + dx, cy + dy, c)
	var low: bool = _shown <= LOW_HP and _shown > 0.0
	var closed: bool = _blink > 0.0 or fmod(_t, 3.7) < 0.12
	if crest_icon() == "petal":
		_draw_petal(ci, cx, cy, low)
	elif closed:
		for dx in range(-5, 6):
			_px(ci, cx + dx, cy, _pal_light)
	else:
		var look: int = int(round(sin(_t * 0.9) * 2.0))
		for dy in range(-3, 4):
			var hw: int = 6 - absi(dy) * 2 + (1 if absi(dy) <= 1 else 0)
			for dx in range(-hw, hw + 1):
				_px(ci, cx + dx, cy + dy, _pal_deep)
		var iris: Color = _pal_main.lerp(_pal_low, 0.6) if low else _pal_main
		for dy in range(-2, 3):
			for dx in range(-1, 2):
				_px(ci, cx + dx + look, cy + dy, iris if absi(dy) < 2 else _pal_dark)
		_px(ci, cx + look, cy, Color("ffe6ff"))
		_px(ci, cx + look - 1, cy - 1, _pal_light)
		var glow: float = 0.4 + 0.3 * sin(_t * 3.0)
		_px(ci, cx - 7, cy, Color(_pal_light, glow))
		_px(ci, cx + 7, cy, Color(_pal_light, glow))
	# coroa de espinhos no meio, em cima da moldura
	var mx: int = BAR_W / 2
	var base_y: int = -2
	for x in range(mx - 16, mx + 17):
		_px(ci, x, base_y, C_MID)
		_px(ci, x, base_y + 1, C_DARK)
	for s in [[-16, 4], [-11, 6], [-6, 8], [0, 11], [6, 8], [11, 6], [16, 4]]:
		var off: int = s[0]
		var n: int = s[1]
		for i in n:
			var lean: int = 0
			if i > n - 3:
				lean = signi(off)
			var x: int = mx + off + lean
			var y: int = base_y - i
			_px(ci, x, y, C_LIGHT if i < n - 1 else SPIKE_TIP)
			if i < n - 2:
				_px(ci, x + 1, y, C_MID)
