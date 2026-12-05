extends Node2D

signal damage_tick

const RADIUS: float = 14.0
const LIFETIME: float = 3.0
const TICK_INTERVAL: float = 1.0
const FADE_DURATION: float = 0.55
const TILE_SIZE: float = 32.0
const SCAR_WIDTH: float = 20.0
const HALO := Color("#a35cda22")
const GLOW := Color("#c180ff46")
const SCAR_TINT := Color(1.0, 0.9, 1.0, 0.68)

var texture: Texture2D
var length_px: float
var _elapsed: float = 0.0
var _next_tick: float = TICK_INTERVAL


func _ready() -> void:
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	DayCycle.make_unshaded(self)


func _process(delta: float) -> void:
	_elapsed = minf(_elapsed + delta, LIFETIME)
	while _elapsed >= _next_tick:
		_next_tick += TICK_INTERVAL
		damage_tick.emit()
	modulate.a = 1.0 - smoothstep(LIFETIME - FADE_DURATION, LIFETIME, _elapsed)
	if _elapsed >= LIFETIME:
		queue_free()


func _draw() -> void:
	var end := Vector2(0.0, length_px)
	draw_line(Vector2.ZERO, end, HALO, RADIUS * 2.0)
	draw_circle(Vector2.ZERO, RADIUS, HALO)
	draw_circle(end, RADIUS, HALO)
	draw_line(Vector2.ZERO, end, GLOW, 8.0)

	for tile in ceili(length_px / TILE_SIZE):
		var offset := float(tile) * TILE_SIZE
		var height := minf(length_px - offset, TILE_SIZE)
		draw_texture_rect_region(texture, Rect2(-SCAR_WIDTH * 0.5, offset, SCAR_WIDTH, height),
			Rect2(TILE_SIZE * 2.0, 0.0, TILE_SIZE, height), SCAR_TINT)
