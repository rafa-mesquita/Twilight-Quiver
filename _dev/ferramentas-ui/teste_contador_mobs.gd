extends Node2D

# Prévia do contador de mobs (WaveMobCounter real): wave simulada com a
# contagem REAL (WaveProgress), invocador soltando insetos, uma pausa sem
# abates (sangue em repouso) e o esvaziar no fim. Grande (6×) + tamanho do
# jogo (3×). Gravar: --write-movie (ver _dev/ferramentas-ui).

const Counter = preload("res://scripts/ui/wave_mob_counter.gd")
const WP = preload("res://scripts/systems/wave_progress.gd")
const WAVE := 2
const QUOTA := 12
const ALIVE_TARGET := 5

var _wp = WP.new()
var _ui: CanvasLayer
var _counters: Array = []
var _status: Label
var _font: Font = preload("res://font/Silver.ttf")
var _t := 0.0
var _unspawned := QUOTA
var _spawned := 0
var _spawn_cd := 0.0
var _kill_cd := 1.0
var _summons_done := 0
var _summoner: Node = null
var _end_t := -1.0
var _status_t := 0.0


func _ready() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var bg := ColorRect.new()
	bg.color = Color("5b4a48")
	bg.size = Vector2(1920, 1080)
	_ui.add_child(bg)
	_mk(Vector2(560, 40), 6.0, "6× (zoom)")
	_mk(Vector2(1260, 260), 3.0, "3× (tamanho do jogo)")
	_status = _label("", 40, Color(1, 1, 1, 0.9))
	_status.position = Vector2(0, 1000)
	_status.size = Vector2(1920, 60)
	_push()


func _mk(pos: Vector2, sc: float, cap: String) -> void:
	var frame := TextureRect.new()
	var at := AtlasTexture.new()
	at.atlas = load("res://assets/Hud/hud.png")
	at.region = Rect2(0, 0, 45, 145)
	frame.texture = at
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.scale = Vector2(sc, sc)
	frame.position = pos
	_ui.add_child(frame)
	# Mesmo label do HudFrame (WaveNumberLabel).
	var num := Label.new()
	num.add_theme_font_override("font", _font)
	num.add_theme_font_size_override("font_size", 15)
	num.add_theme_color_override("font_color", Color(0.647, 0.643, 0.792))
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.position = Vector2(18.75, 25.25)
	num.size = Vector2(16.25, 20)
	num.z_index = 1
	frame.add_child(num)
	var c: Control = Counter.new()
	frame.add_child(c)
	c.setup(num)
	_counters.append(c)
	var l := _label(cap, 34, Color(1, 0.92, 0.75))
	l.position = Vector2(pos.x + 22.5 * sc - 250, pos.y + 160 * sc)
	l.size = Vector2(500, 50)


func _label(text: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(l)
	return l


func _enemy(group: String) -> Node:
	var n := Node.new()
	n.add_to_group("enemy")
	n.add_to_group(group)
	add_child(n)
	return n


func _say(s: String, dur: float = 1.6) -> void:
	_status.text = s
	_status_t = dur


func _process(delta: float) -> void:
	_t += delta
	_status_t -= delta
	if _status_t <= 0.0:
		_status.text = ""
	var alive: Array = get_tree().get_nodes_in_group("enemy")
	_spawn_cd -= delta
	if _unspawned > 0 and alive.size() < ALIVE_TARGET and _spawn_cd <= 0.0:
		_spawn_cd = 0.3
		_unspawned -= 1
		_spawned += 1
		if _spawned == 4:
			_summoner = _enemy("summoner_mage")
		else:
			_enemy("monkey")
	if _summoner != null and is_instance_valid(_summoner) and _summons_done == 0 and _t > 3.0:
		_summons_done = 1
		for i in 3:
			_enemy("insect")
		_say("invocador soltou 3 insetos")
	# Pausa sem abates (4.5s–7.5s): sangue em repouso.
	var resting: bool = _t > 4.5 and _t < 7.5
	if resting and _status_t <= 0.0:
		_say("sem abates: sangue em repouso", 0.3)
	_kill_cd -= delta
	if not resting and _kill_cd <= 0.0 and not alive.is_empty():
		_kill_cd = 0.4
		for e in alive:
			if e == _summoner and _summons_done < 1:
				continue
			e.free()
			break
	_push()
	if _end_t < 0.0 and _unspawned == 0 and get_tree().get_nodes_in_group("enemy").is_empty():
		_end_t = _t
		_say("wave limpa: esvazia", 2.4)
	if _end_t >= 0.0 and _t > _end_t + 2.6:
		get_tree().quit()


func _push() -> void:
	var p: Dictionary = _wp.observe(get_tree(), _unspawned)
	for c in _counters:
		c.set_progress(p.remaining, p.total, _unspawned == 0, WAVE)
