extends Panel

signal chosen(variant: String)

const TITLE_FONT := preload("res://font/ByteBounce.ttf")
const BODY_FONT := preload("res://font/Silver.ttf")
const FIRE := preload("res://assets/effects/fire-Sheet.png")
const FIRE_ARROW := preload("res://assets/effects/fire arrow-Sheet.png")
const ARCHER_LAYERS: Array[Texture2D] = [
	preload("res://assets/player/bow/Default_back.png"),
	preload("res://assets/player/skin/Default.png"),
	preload("res://assets/player/legs/Default.png"),
	preload("res://assets/player/quiver/Default.png"),
	preload("res://assets/player/shirt/Default.png"),
	preload("res://assets/player/cape/Default.png"),
	preload("res://assets/player/hair/Default.png"),
]
const TITLE_INK := Color("ffe3ac")
const BODY_INK := Color("dbc2b8")

var trail_dps: int = 3


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scrim := StyleBoxFlat.new()
	scrim.bg_color = Color("170e1d55")
	add_theme_stylebox_override("panel", scrim)

	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _frame(Color("2a1c2c"), Color("cc935c"), Color("673a44")))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -454
	panel.offset_top = -236
	panel.offset_right = 454
	panel.offset_bottom = 236

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 13)
	panel.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 32
	content.offset_top = 26
	content.offset_right = -32
	content.offset_bottom = -30

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 12)
	content.add_child(title_row)
	var flame := TextureRect.new()
	var flame_texture := AtlasTexture.new()
	flame_texture.atlas = FIRE
	flame_texture.region = Rect2(0, 0, 16, 16)
	flame.texture = flame_texture
	flame.custom_minimum_size = Vector2(48, 48)
	flame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_row.add_child(flame)
	title_row.add_child(_label(tr("SHOP_FIRE_TRAIL_TITLE"), TITLE_FONT, 60, TITLE_INK))
	content.add_child(_label(tr("SHOP_FIRE_TRAIL_SUBTITLE") % trail_dps, BODY_FONT, 34, BODY_INK))

	var rule := ColorRect.new()
	rule.color = Color("68404a")
	rule.custom_minimum_size.y = 3
	content.add_child(rule)
	var choices := HBoxContainer.new()
	choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 22)
	content.add_child(choices)
	var normal := _frame(Color("362432"), Color("875446"), Color("53303a"))
	var hover := _frame(Color("482b33"), Color("efae64"), Color("9c4e37"))
	var pressed := _frame(Color("292030"), Color("70443e"), Color("a56244"))
	choices.add_child(_option("player_first", "SHOP_FIRE_TRAIL_OPT_PLAYER", "SHOP_FIRE_TRAIL_DESC_PLAYER", normal, hover, pressed))
	choices.add_child(_option("arrow_first", "SHOP_FIRE_TRAIL_OPT_ARROW", "SHOP_FIRE_TRAIL_DESC_ARROW", normal, hover, pressed))


func _label(caption: String, font: Font, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _option(variant: String, title_key: String, desc_key: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox) -> Button:
	var card := Button.new()
	card.name = variant
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("normal", normal)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", pressed)
	card.pressed.connect(func() -> void: chosen.emit(variant))

	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 2)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 20
	content.offset_top = 14
	content.offset_right = -20
	content.offset_bottom = -16

	var demo := Control.new()
	demo.custom_minimum_size.y = 143
	demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo.draw.connect(_draw_trail.bind(demo, variant == "arrow_first"))
	content.add_child(demo)
	content.add_child(_label(tr(title_key), TITLE_FONT, 43, TITLE_INK))
	var desc := _label(tr(desc_key), BODY_FONT, 30, BODY_INK)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(desc)
	return card


func _draw_trail(demo: Control, on_arrow: bool) -> void:
	var middle := floorf(demo.size.x * 0.5)
	const GROUND := 121.0
	demo.draw_rect(Rect2(0, 0, demo.size.x, GROUND + 16), Color("211827"))
	demo.draw_rect(Rect2(16, GROUND, demo.size.x - 32, 3), Color("71443f"))
	demo.draw_rect(Rect2(16, GROUND + 3, demo.size.x - 32, 7), Color("4c3037"))
	for x in range(26, int(demo.size.x) - 32, 32):
		demo.draw_rect(Rect2(x, GROUND + 5, 18, 3), Color("603d40"))
	for i in 3:
		var left := middle - 116.0 + float(i) * 48.0
		var side := 32.0 if i == 0 else 48.0
		var tint := Color(1.0, 1.0, 1.0, 0.60 + float(i) * 0.20)
		demo.draw_texture_rect_region(FIRE, Rect2(left, GROUND - side, side, side), Rect2(i * 16, 0, 16, 16), tint)
	if on_arrow:
		for i in 3:
			demo.draw_rect(Rect2(middle - 87 + i * 40, 53, 22, 3), Color("965237"))
		demo.draw_texture_rect_region(FIRE_ARROW, Rect2(middle + 38, 43, 96, 30), Rect2(0, 0, 16, 5))
	else:
		var destination := Rect2(middle + 24, GROUND - 108, 128, 128)
		for texture in ARCHER_LAYERS:
			demo.draw_texture_rect_region(texture, destination, Rect2(0, 32, 32, 32))


func _frame(fill: Color, highlight: Color, shade: Color) -> StyleBoxTexture:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	_bevel_layer(image, Rect2i(0, 0, 16, 16), 3, Color("170e1b"))
	_bevel_layer(image, Rect2i(1, 1, 14, 14), 2, shade)
	_bevel_layer(image, Rect2i(1, 1, 13, 13), 2, highlight)
	_bevel_layer(image, Rect2i(3, 3, 10, 10), 1, shade.darkened(0.35))
	_bevel_layer(image, Rect2i(4, 4, 8, 8), 0, fill)
	image.resize(48, 48, Image.INTERPOLATE_NEAREST)
	var result := StyleBoxTexture.new()
	result.texture = ImageTexture.create_from_image(image)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		result.set_texture_margin(side, 21)
	return result


func _bevel_layer(image: Image, rect: Rect2i, cut: int, color: Color) -> void:
	for y in rect.size.y:
		var inset := maxi(cut - mini(y, rect.size.y - 1 - y), 0)
		var strip := Rect2i(rect.position + Vector2i(inset, y), Vector2i(rect.size.x - 2 * inset, 1))
		image.fill_rect(strip, color)
