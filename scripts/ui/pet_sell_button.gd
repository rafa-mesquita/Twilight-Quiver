class_name PetSellButton
extends Button

# Botão "Vender" embaixo do chip do pet na loja, em pixel art (opção A —
# plaquinha de madeira, escolhida pelo Rafa em 2026-12-03; prévia em
# _dev/ferramentas-ui/previa_botao_vender.gd). A moldura é desenhada pixel a
# pixel (cada pixel da arte = P px de tela) num filho atrás do texto, com luz de
# cima-esquerda e cantos cortados. Sem contorno escuro uniforme — a borda é o
# próprio chanfro. Apertado: chanfro invertido e o texto desce 1 pixel da arte.

const P: int = 2
const FILL := Color("8f563b")
const FILL_HOVER := Color("a3653f")
const HI := Color("b77a52")
const LO := Color("5c3426")
const TEXT := Color("f6e7c8")

## Só pra prévia: desenha como se o mouse estivesse em cima.
var force_hover: bool = false
var _face: Control


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	add_theme_font_override("font", load("res://font/Silver.ttf"))
	add_theme_font_size_override("font_size", 24)
	add_theme_color_override("font_color", TEXT)
	add_theme_color_override("font_hover_color", TEXT.lightened(0.25))
	add_theme_color_override("font_pressed_color", TEXT)
	add_theme_color_override("font_hover_pressed_color", TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var sb := StyleBoxEmpty.new()
		sb.content_margin_top = P if state.contains("pressed") else 0
		add_theme_stylebox_override(state, sb)
	_face = Control.new()
	_face.name = "Face"
	_face.show_behind_parent = true
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.draw.connect(_draw_face)
	add_child(_face)
	for s in [mouse_entered, mouse_exited, button_down, button_up]:
		s.connect(_face.queue_redraw)


func _px(x: int, y: int, c: Color) -> void:
	_face.draw_rect(Rect2(x * P, y * P, P, P), c)


func _draw_face() -> void:
	var w: int = int(size.x) / P
	var h: int = int(size.y) / P
	var down: bool = get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	var fill: Color = FILL_HOVER if (is_hovered() or force_hover) and not down else FILL
	var hi: Color = LO if down else HI
	var lo: Color = HI if down else LO
	for y in h:
		for x in w:
			if (x == 0 or x == w - 1) and (y == 0 or y == h - 1):
				continue  # cantos cortados
			var c: Color = fill
			if y == 0 or x == 0:
				c = hi
			elif y >= h - 2 or x == w - 1:
				c = lo
			_px(x, y, c)
