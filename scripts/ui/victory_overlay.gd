extends Control

# Mensagem de vitória do mapa 1 — aparece no lugar da tela "horda concluída"
# quando o player vence a wave 21 (dual boss). Pergunta se quer continuar:
# - Continuar (botão grande) → chosen(true): a run segue (recompensas, loja, 22).
# - Terminar aqui (botão pequeno) → chosen(false): o HUD encerra a run salvando
#   tudo, igual ao "Voltar ao Menu" da pausa.
# Montada em código (sem .tscn) e instanciada pelo hud.gd::play_victory().

signal chosen(continue_playing: bool)

const _FONT: FontFile = preload("res://font/Silver.ttf")

var continue_button: Button
var end_button: Button


func _init() -> void:
	name = "VictoryOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	center.add_child(vbox)

	vbox.add_child(_label("HUD_VICTORY_TITLE", 120, Color(1, 0.88, 0.55)))
	vbox.add_child(_label("HUD_VICTORY_BODY", 48, Color(0.95, 0.85, 1)))
	vbox.add_child(_spacer(20))
	vbox.add_child(_label("HUD_VICTORY_QUESTION", 40, Color(0.75, 0.7, 0.85)))

	continue_button = _button("COMMON_CONTINUE", Vector2(560, 110), 64, true)
	continue_button.pressed.connect(func() -> void: chosen.emit(true))
	vbox.add_child(continue_button)
	vbox.add_child(_spacer(6))
	end_button = _button("HUD_VICTORY_END", Vector2(240, 48), 28, false)
	end_button.pressed.connect(func() -> void: chosen.emit(false))
	vbox.add_child(end_button)


func _ready() -> void:
	continue_button.grab_focus()


func _label(key: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = key  # auto-translate do Control resolve a key
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(1200, 0)
	l.add_theme_font_override("font", _FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _button(key: String, min_size: Vector2, font_size: int, big: bool) -> Button:
	var b := Button.new()
	b.text = key
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", _FONT)
	b.add_theme_font_size_override("font_size", font_size)
	var border_w: int = 6 if big else 3
	if big:
		b.add_theme_color_override("font_color", Color(1, 0.95, 1))
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		b.add_theme_stylebox_override("normal", _style(Color(0.22, 0.15, 0.32), Color(0.95, 0.75, 1), border_w))
		b.add_theme_stylebox_override("hover", _style(Color(0.3, 0.2, 0.44), Color(1, 0.88, 1), border_w))
		b.add_theme_stylebox_override("pressed", _style(Color(0.12, 0.08, 0.18), Color(1, 0.88, 1), border_w))
		b.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color(1, 0.92, 1), border_w))
	else:
		b.add_theme_color_override("font_color", Color(0.7, 0.64, 0.8))
		b.add_theme_color_override("font_hover_color", Color(0.9, 0.85, 1))
		b.add_theme_stylebox_override("normal", _style(Color(0.1, 0.08, 0.14), Color(0.35, 0.27, 0.45), border_w))
		b.add_theme_stylebox_override("hover", _style(Color(0.16, 0.12, 0.22), Color(0.6, 0.45, 0.75), border_w))
		b.add_theme_stylebox_override("pressed", _style(Color(0.06, 0.05, 0.09), Color(0.6, 0.45, 0.75), border_w))
		b.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color(0.75, 0.6, 0.9), border_w))
	return b


func _style(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(w)
	s.border_color = border
	s.corner_detail = 1
	return s
