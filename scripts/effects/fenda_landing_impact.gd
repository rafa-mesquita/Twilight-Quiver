extends Node2D

const DURATION: float = 0.42
const IMPACT_SOUND: AudioStream = preload("res://audios/effects/impacto violeta.wav")
const IMPACT_VOLUME_DB: float = -12.0
const WAVE_GLOW := Color("#8e42e6")
const WAVE_EDGE := Color("#e5b1ff")
const SPARK := Color("#fae6ff")
const ARC_SEGMENTS: int = 48
const SPARK_COUNT: int = 10

var radius: float
var _elapsed: float = 0.0


func _ready() -> void:
	z_index = 60
	DayCycle.make_unshaded(self)
	var audio := AudioStreamPlayer2D.new()
	audio.stream = IMPACT_SOUND
	audio.bus = &"SFX"
	audio.volume_db = IMPACT_VOLUME_DB
	add_child(audio)
	audio.play()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var progress := _elapsed / DURATION
	var expansion := ease(minf(progress / 0.45, 1.0), 0.28)
	var opacity := 1.0 - smoothstep(0.15, 1.0, progress)
	var flash := 1.0 - smoothstep(0.0, 0.55, progress)
	var wave_radius := radius * lerpf(0.36, 1.0, expansion)

	# O contorno discreto marca o alcance total já no primeiro quadro.
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, ARC_SEGMENTS, Color(WAVE_GLOW, 0.42 * opacity), 1.0)
	draw_circle(Vector2.ZERO, wave_radius, Color(WAVE_GLOW, 0.18 * flash))
	draw_circle(Vector2.ZERO, lerpf(6.0, 14.0, expansion), Color(WAVE_EDGE, 0.36 * flash))
	draw_arc(Vector2.ZERO, wave_radius - 2.0, 0.0, TAU, ARC_SEGMENTS,
		Color(WAVE_GLOW, 0.65 * opacity), 4.0)
	draw_arc(Vector2.ZERO, wave_radius - 0.7, 0.0, TAU, ARC_SEGMENTS,
		Color(WAVE_EDGE, 0.9 * opacity), 1.4)

	for spark in SPARK_COUNT:
		var angle := TAU * (float(spark) + 0.15 * float(spark % 3)) / SPARK_COUNT
		var direction := Vector2.from_angle(angle)
		var distance := wave_radius * (0.73 + 0.08 * float(spark % 3))
		var tip := (direction * distance).round()
		var tail := (tip - direction * lerpf(7.0, 1.0, progress)).round()
		draw_line(tail, tip, Color(WAVE_GLOW, opacity), 2.5)
		draw_rect(Rect2(tip, Vector2.ONE * 2.0), Color(SPARK, opacity))
