class_name RaidBadge
extends Label

const _FONT: Font = preload("res://font/Silver.ttf")
const _FONT_SIZE: int = 15
const _PIXEL_SCALE: int = 3
const _PAPER := Color("d1ad85")
const _PAPER_SHADOW := Color("9f775e")
const _OUTLINE := Color("533c37")
const _INK := Color("483124")

var _plate := Node2D.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	z_index = 1
	add_theme_font_override("font", _FONT)
	add_theme_font_size_override("font_size", _FONT_SIZE * _PIXEL_SCALE)
	add_theme_color_override("font_color", _INK)
	_plate.show_behind_parent = true
	_plate.draw.connect(_draw_plate)
	add_child(_plate)
	resized.connect(_plate.queue_redraw)


func set_raid(number: int) -> void:
	var caption := tr("HUD_RAID_INTRO") % number
	if caption != text:
		text = caption
		_plate.queue_redraw()


func _draw_plate() -> void:
	if text.is_empty():
		return
	var font_size := _FONT_SIZE * _PIXEL_SCALE
	var text_width := ceili(_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / _PIXEL_SCALE)
	var width := maxi(36, text_width + 24)
	var origin := ((size - Vector2(width, 14) * _PIXEL_SCALE) * 0.5).floor()
	_plate.draw_set_transform(origin, 0.0, Vector2.ONE * _PIXEL_SCALE)
	_plate.draw_rect(Rect2(1, 0, width - 2, 14), _OUTLINE)
	_plate.draw_rect(Rect2(0, 2, width, 10), _OUTLINE)
	_plate.draw_rect(Rect2(2, 1, width - 4, 11), _PAPER_SHADOW)
	_plate.draw_rect(Rect2(2, 2, width - 4, 8), _PAPER)
	_plate.draw_rect(Rect2(3, 2, width - 6, 1), Color("ebcc9b"))
	_plate.draw_rect(Rect2(8, 10, width - 16, 2), _PAPER)
	for roll_x in [2, width - 7]:
		_plate.draw_rect(Rect2(roll_x, 1, 5, 12), Color("ad8567"))
		_plate.draw_rect(Rect2(roll_x + 1, 2, 3, 1), Color("edc28d"))
		_plate.draw_rect(Rect2(roll_x + 1, 3, 1, 7), _PAPER)
		_plate.draw_rect(Rect2(roll_x + 3, 4, 1, 7), _PAPER_SHADOW)
		_plate.draw_rect(Rect2(roll_x + 1, 11, 3, 1), Color("c49875"))
	_plate.draw_rect(Rect2(8, 5, 1, 2), _PAPER_SHADOW)
	_plate.draw_rect(Rect2(width - 9, 7, 1, 2), _PAPER_SHADOW)
